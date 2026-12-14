import AVFAudio
import Foundation
import Speech

extension SpeechRecognitionClient {
    nonisolated static let liveValue = Self(
        authorize: { await SpeechRecognitionSession.authorize() },
        start: { try SpeechRecognitionSession.shared.start(id: $0) },
        stop: { SpeechRecognitionSession.shared.stop(id: $0) }
    )
}

/// 오디오 세션과 입력 탭은 한 번에 하나만 연다. 권한 요청과 세션 전환은 MainActor에서 처리한다.
@MainActor
private final class SpeechRecognitionSession {
    static let shared = SpeechRecognitionSession()

    private enum StartError: Error {
        case recognizerUnavailable, noAudioInput
    }

    private struct Recording {
        let id: UUID
        let engine: AVAudioEngine
        let request: SFSpeechAudioBufferRecognitionRequest
        let recognizer: SFSpeechRecognizer
        let task: SFSpeechRecognitionTask
        let continuation: AsyncThrowingStream<SpeechTranscript, Error>.Continuation
    }

    private var recording: Recording?

    static func authorize() async -> Bool {
        var speech = SFSpeechRecognizer.authorizationStatus()
        let microphone = AVAudioApplication.shared.recordPermission
        guard speech == .authorized || speech == .notDetermined,
              microphone == .granted || microphone == .undetermined else { return false }

        if speech == .notDetermined {
            speech = await requestSpeechAuthorization()
        }
        guard speech == .authorized, !Task.isCancelled else { return false }
        if microphone == .undetermined {
            return await AVAudioApplication.requestRecordPermission()
        }
        return true
    }

    nonisolated private static func requestSpeechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
    }

    func start(id: UUID) throws -> AsyncThrowingStream<SpeechTranscript, Error> {
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "ko-KR")),
              recognizer.isAvailable else { throw StartError.recognizerUnavailable }
        if let recording { stop(id: recording.id) }

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement)
        try session.setActive(true)

        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            deactivateAudioSession()
            throw StartError.noAudioInput
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.requiresOnDeviceRecognition = recognizer.supportsOnDeviceRecognition
        let (stream, continuation) = AsyncThrowingStream<SpeechTranscript, Error>.makeStream()
        Self.installTap(on: input, format: format, request: request)
        let task = Self.recognize(with: recognizer, request: request, continuation: continuation)
        recording = Recording(id: id, engine: engine, request: request, recognizer: recognizer,
                              task: task, continuation: continuation)
        engine.prepare()
        do {
            try engine.start()
        } catch {
            stop(id: id)
            throw error
        }
        return stream
    }

    func stop(id: UUID) {
        guard let recording, recording.id == id else { return }
        self.recording = nil
        recording.engine.stop()
        recording.engine.inputNode.removeTap(onBus: 0)
        recording.request.endAudio()
        recording.task.cancel()
        recording.continuation.finish()
        deactivateAudioSession()
    }

    private func deactivateAudioSession() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    /// 오디오 스레드의 버퍼는 MainActor를 거치지 않고 인식 요청에 전달한다.
    nonisolated private static func installTap(on input: AVAudioInputNode, format: AVAudioFormat,
                                               request: SFSpeechAudioBufferRecognitionRequest) {
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
    }

    nonisolated private static func recognize(
        with recognizer: SFSpeechRecognizer,
        request: SFSpeechAudioBufferRecognitionRequest,
        continuation: AsyncThrowingStream<SpeechTranscript, Error>.Continuation
    ) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            if let result {
                continuation.yield(SpeechTranscript(text: result.bestTranscription.formattedString,
                                                    isFinal: result.isFinal))
                if result.isFinal {
                    continuation.finish()
                    return
                }
            }
            if let error { continuation.finish(throwing: error) }
        }
    }
}
