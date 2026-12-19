import AVFoundation
import CoreGraphics

/// 후면 카메라 프레임을 AsyncStream으로 내보낸다.
/// 처리가 밀리면 오래된 프레임은 버리고 항상 최신 1장만 남긴다.
nonisolated final class CameraService: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    /// 앱 전체가 쓰는 카메라 하나. 스캔 Client와 미리보기(`CameraPreview`)가 같은 세션을 쓴다.
    static let shared = CameraService()

    /// 세로 화면 기준 프레임 크기 (1920×1080 프레임을 90° 돌린 것).
    static let portraitFrameSize = CGSize(width: 1080, height: 1920)

    /// 카메라 세션. 미리보기와 프레임 출력이 함께 쓴다.
    let session = AVCaptureSession()
    /// 세션 설정 · 시작 · 정지는 느리고 메인 스레드를 막으므로 이 큐에서 한다.
    private let sessionQueue = DispatchQueue(label: "camera.session")
    /// 프레임 콜백과 스트림 연결/종료를 한 큐에서 순서대로 처리한다.
    private let frameQueue = DispatchQueue(label: "camera.frames", qos: .userInitiated)
    /// 지금 열려 있는 프레임 스트림의 입구. 멈추면 nil.
    private var continuation: AsyncStream<CameraFrame>.Continuation?
    /// 설정을 마친 카메라 장치 (줌 · 플래시 조절에 쓴다).
    private var device: AVCaptureDevice?
    /// 세션 설정은 처음 한 번만 한다.
    private var configured = false
    /// 화면의 "1×"에 해당하는 실제 줌 값. 초광각이 기본 렌즈인 가상 카메라에서는 2 정도다.
    private var baseZoom: CGFloat = 1
    /// 사용자가 고른 화면 배율 (1×, 2×, 3×). 세션을 다시 켤 때도 유지한다.
    private var requestedZoom: CGFloat = 1

    /// 이 기기에 카메라가 있는지 (시뮬레이터는 false).
    /// 장치 조회는 수십 ms가 걸릴 수 있어 한 번만 하고, 앱을 켤 때 `prewarm()`이 메인 스레드 밖에서 미리 채운다.
    static let hasCamera: Bool = AVCaptureDevice.default(for: .video) != nil

    /// 세션에 붙일 미리보기 레이어들. 메인 스레드에서만 만진다.
    @MainActor private var pendingPreviews: [AVCaptureVideoPreviewLayer] = []

    /// 권한이 이미 있으면 세션 설정(렌즈 고르기 · 출력 붙이기)을 미리 해 둔다.
    /// 스캔 화면을 처음 열 때 설정 시간만큼 기다리지 않게 앱을 켤 때 부른다.
    func prewarm() {
        guard Self.hasCamera, AVCaptureDevice.authorizationStatus(for: .video) == .authorized else { return }
        sessionQueue.async { self.configureIfNeeded() }
    }

    /// 미리보기 레이어를 세션에 붙인다 (메인 스레드).
    ///
    /// 세션을 설정하거나 켜는 동안 레이어에 세션을 넣으면 메인 스레드가 세션 잠금을 기다리며 멈춘다.
    /// 그래서 세션 큐의 앞선 작업(설정 · 시작)이 끝난 뒤에 붙인다.
    @MainActor
    func attachPreview(_ layer: AVCaptureVideoPreviewLayer) {
        guard layer.session == nil else { return }
        pendingPreviews.append(layer)
        // 이미 돌고 있으면 바로 붙이고, 아니면 `start()`가 세션을 켠 뒤 붙인다.
        sessionQueue.async {
            guard self.session.isRunning else { return }
            DispatchQueue.main.async { self.flushPendingPreviews() }
        }
    }

    @MainActor
    private func flushPendingPreviews() {
        let layers = pendingPreviews
        pendingPreviews.removeAll()
        for layer in layers where layer.session == nil {
            layer.session = session
        }
    }

    /// 카메라 권한을 확인하고, 아직 묻지 않았으면 요청한다.
    static func requestAccess() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: true
        case .notDetermined: await AVCaptureDevice.requestAccess(for: .video)
        default: false
        }
    }

    /// 새 프레임 스트림을 만든다. 처리가 밀리면 최신 1장만 남긴다.
    func makeFrameStream() -> AsyncStream<CameraFrame> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            frameQueue.async { self.continuation = continuation }
        }
    }

    /// 세션을 (처음이면 설정한 뒤) 시작한다.
    func start() {
        sessionQueue.async {
            self.configureIfNeeded()
            if !self.session.isRunning { self.session.startRunning() }
            self.applyZoom(animated: false)
            DispatchQueue.main.async { self.flushPendingPreviews() }
        }
    }

    /// 프레임 스트림을 닫고 세션을 멈춘다.
    func stop() {
        // 스트림 종료는 frameQueue에 바로 넣는다. 곧바로 다시 start()하면 새 스트림 설정도 같은 큐에
        // 순서대로 들어가므로, 이전 stop()이 새 스트림을 끊어 버리는 일이 없다.
        frameQueue.async {
            self.continuation?.finish()
            self.continuation = nil
        }
        sessionQueue.async {
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    /// 화면 기준 배율 (1×, 2×, 3×).
    func setZoom(_ factor: CGFloat) {
        sessionQueue.async {
            self.requestedZoom = factor
            self.applyZoom(animated: true)
        }
    }

    /// 저장된 화면 배율을 실제 렌즈 배율(`requestedZoom * baseZoom`)로 적용한다.
    private func applyZoom(animated: Bool) {
        guard let device = self.device, (try? device.lockForConfiguration()) != nil else { return }
        let target = min(max(requestedZoom * baseZoom, device.minAvailableVideoZoomFactor),
                         min(device.maxAvailableVideoZoomFactor, 15))
        if animated {
            device.ramp(toVideoZoomFactor: target, withRate: 12)
        } else {
            device.cancelVideoZoomRamp()
            device.videoZoomFactor = target
        }
        device.unlockForConfiguration()
    }

    /// 플래시(손전등)를 켜거나 끈다. 손전등이 없는 기기에서는 아무것도 하지 않는다.
    func setTorch(_ on: Bool) {
        sessionQueue.async {
            guard let device = self.device, device.hasTorch, (try? device.lockForConfiguration()) != nil else { return }
            device.torchMode = on ? .on : .off
            device.unlockForConfiguration()
        }
    }

    /// 후면 카메라를 골라 1080p 프레임 출력을 붙이고, 간판 읽기에 맞게 초점 · 노출을 맞춘다.
    /// 가능하면 트리플 → 듀얼 와이드 → 광각 순으로 고른다 (가까운 간판도 초점이 맞게 렌즈가 자동 전환된다).
    private func configureIfNeeded() {
        guard !configured else { return }
        configured = true

        let device = AVCaptureDevice.default(.builtInTripleCamera, for: .video, position: .back)
            ?? AVCaptureDevice.default(.builtInDualWideCamera, for: .video, position: .back)
            ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        guard let device, let input = try? AVCaptureDeviceInput(device: device) else { return }

        session.beginConfiguration()
        session.sessionPreset = .hd1920x1080
        if session.canAddInput(input) { session.addInput(input) }
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange]
        output.setSampleBufferDelegate(self, queue: frameQueue)
        if session.canAddOutput(output) { session.addOutput(output) }
        session.commitConfiguration()

        if [.builtInTripleCamera, .builtInDualWideCamera].contains(device.deviceType),
           let wide = device.virtualDeviceSwitchOverVideoZoomFactors.first {
            baseZoom = CGFloat(truncating: wide)
        }
        if (try? device.lockForConfiguration()) != nil {
            device.videoZoomFactor = baseZoom
            // 간판은 화면 가운데에 둔다. 가운데에 초점·노출을 맞추고, 영상용 부드러운 초점 이동은 끈다
            // (천천히 초점이 옮겨 가는 동안의 흐린 프레임이 줄어든다).
            let center = CGPoint(x: 0.5, y: 0.5)
            if device.isFocusPointOfInterestSupported { device.focusPointOfInterest = center }
            if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
            if device.isSmoothAutoFocusSupported { device.isSmoothAutoFocusEnabled = false }
            if device.isExposurePointOfInterestSupported { device.exposurePointOfInterest = center }
            if device.isExposureModeSupported(.continuousAutoExposure) { device.exposureMode = .continuousAutoExposure }
            if device.isLowLightBoostSupported { device.automaticallyEnablesLowLightBoostWhenAvailable = true }
            // 노출 시간을 1/60초 이하로 제한해 손떨림 번짐을 줄인다 (어두우면 ISO가 대신 올라간다).
            let cap = CMTime(value: 1, timescale: 60)
            let format = device.activeFormat
            if CMTimeCompare(cap, format.minExposureDuration) >= 0, CMTimeCompare(cap, format.maxExposureDuration) <= 0 {
                device.activeMaxExposureDuration = cap
            }
            device.unlockForConfiguration()
        }
        self.device = device
    }

    /// 프레임이 들어올 때마다 스트림으로 넘긴다 (`frameQueue`에서 불린다).
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        continuation?.yield(CameraFrame(buffer: buffer))
    }
}
