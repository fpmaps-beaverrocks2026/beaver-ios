import AVFoundation
import SwiftUI

/// AVCaptureVideoPreviewLayer를 SwiftUI에 붙인다. 세로 화면 고정, 꽉 채움(aspect fill).
struct CameraPreview: UIViewRepresentable {
    /// 미리보기로 그릴 카메라 세션 (`CameraService.session`).
    let session: AVCaptureSession

    /// 레이어 자체가 미리보기 레이어인 UIView. 크기가 바뀌면 레이어도 함께 따라간다.
    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }

        /// 카메라 센서는 가로 방향이므로 세로 화면에 맞게 90° 돌려 그린다.
        override func layoutSubviews() {
            super.layoutSubviews()
            if let connection = previewLayer.connection, connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
        }
    }

    /// 세션을 연결하고, 뷰파인더를 꽉 채우도록(넘치는 부분은 잘림) 설정한다.
    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    /// 세션은 바뀌지 않으므로 갱신할 것이 없다.
    func updateUIView(_ uiView: PreviewView, context: Context) {}
}
