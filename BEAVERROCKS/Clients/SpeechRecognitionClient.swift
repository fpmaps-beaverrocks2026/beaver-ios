import ComposableArchitecture
import Foundation

/// 음성 인식기가 보내는 중간 결과와 최종 결과.
nonisolated struct SpeechTranscript: Equatable, Sendable {
    let text: String
    let isFinal: Bool
}

/// 음성 인식과 마이크 권한을 확인하고 한국어 음성을 글자로 바꾼다.
nonisolated struct SpeechRecognitionClient: Sendable, DependencyKey {
    var authorize: @MainActor @Sendable () async -> Bool
    var start: @MainActor @Sendable (_ id: UUID) throws -> AsyncThrowingStream<SpeechTranscript, Error>
    var stop: @MainActor @Sendable (_ id: UUID) -> Void

    static let previewValue = Self(authorize: { true }, start: { _ in .finished() }, stop: { _ in })
    static let testValue = Self(authorize: { false }, start: { _ in .finished() }, stop: { _ in })
}

extension DependencyValues {
    var speechRecognition: SpeechRecognitionClient {
        get { self[SpeechRecognitionClient.self] }
        set { self[SpeechRecognitionClient.self] = newValue }
    }
}
