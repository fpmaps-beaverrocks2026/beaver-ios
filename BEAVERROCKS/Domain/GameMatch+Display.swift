import Foundation

/// 인식 근거를 사람이 읽는 문구로 바꾼다 (앱 화면 전용, 인식 코어는 건드리지 않는다).
extension GameMatch {
    /// 일치도 (0~100).
    nonisolated var percent: Int { Int((score * 100).rounded()) }
}
