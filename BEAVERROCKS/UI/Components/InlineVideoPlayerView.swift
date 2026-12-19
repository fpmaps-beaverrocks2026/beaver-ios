import SwiftUI
import WebKit

/// YouTube 소개 영상을 화면 안에서 바로 재생한다 (앱을 떠나지 않는다).
struct InlineVideoPlayerView: UIViewRepresentable {
    /// 퍼가기(embed) 주소.
    let url: URL
    let onPlaybackStarted: () -> Void

    final class Coordinator {
        var playbackObservation: Task<Void, Never>?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        // 전체 화면으로 튀지 않고 카드 안에서 재생하고, 누르자마자 소리와 함께 시작한다.
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.isScrollEnabled = false
        webView.load(Self.request(for: url))
        let onPlaybackStarted = onPlaybackStarted
        context.coordinator.playbackObservation = Task { [weak webView] in
            while let webView, !Task.isCancelled {
                let state = await webView.requestMediaPlaybackState()
                guard !Task.isCancelled else { return }
                if state == .playing {
                    onPlaybackStarted()
                    return
                }
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    /// YouTube는 퍼가기 재생에 앱을 알리는 Referer가 없으면 「오류 153」을 띄운다.
    /// 앱 번들 ID로 만든 주소를 Referer로 보낸다.
    private static func request(for url: URL) -> URLRequest {
        var request = URLRequest(url: url)
        let bundleID = (Bundle.main.bundleIdentifier ?? "app").lowercased()
        request.setValue("https://\(bundleID)", forHTTPHeaderField: "Referer")
        return request
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        coordinator.playbackObservation?.cancel()
        // 화면을 떠나면 소리가 남지 않게 멈춘다.
        webView.loadHTMLString("", baseURL: nil)
    }
}
