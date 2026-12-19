// booth-signs.html 의 간판을 게임별 이미지로 렌더링한다 (정확도 평가용).
//
// 사용법:
//   swiftc -O Tools/render_signs.swift -o /tmp/render_signs
//   /tmp/render_signs <booth-signs.html 경로> <출력 폴더>
//
// 출력: <no>-A-red.jpg, <no>-A-green.jpg, <no>-B-orange.jpg, <no>-B-blue.jpg

import AppKit
import WebKit

/// 화면 밖 창의 WebView에 간판 HTML을 띄우고, 간판 요소를 하나씩 이미지로 찍는다.
@MainActor
final class SignRenderer: NSObject, WKNavigationDelegate {
    /// 화면 밖에 둔 테두리 없는 창 (WebView가 실제로 그려지게).
    private let window: NSWindow
    /// 간판 HTML을 띄우는 WebView.
    private let web: WKWebView
    /// 페이지 로딩이 끝나기를 기다리는 `load`의 이어 받기.
    private var loadContinuation: CheckedContinuation<Void, Error>?

    override init() {
        let frame = CGRect(x: 0, y: 0, width: 1700, height: 900)
        web = WKWebView(frame: frame, configuration: WKWebViewConfiguration())
        window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.setFrameOrigin(NSPoint(x: -10_000, y: -10_000))
        window.contentView = web
        window.orderBack(nil)
        super.init()
        web.navigationDelegate = self
    }

    /// HTML 파일을 열고 로딩이 끝날 때까지 기다린다.
    func load(_ html: URL) async throws {
        try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
            loadContinuation = c
            web.loadFileURL(html, allowingReadAccessTo: html.deletingLastPathComponent())
        }
    }

    nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        MainActor.assumeIsolated { finish(nil) }
    }

    nonisolated func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        MainActor.assumeIsolated { finish(error) }
    }

    nonisolated func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        MainActor.assumeIsolated { finish(error) }
    }

    /// 로딩 결과(성공 · 실패)를 기다리던 `load`에 넘긴다.
    private func finish(_ error: Error?) {
        if let error { loadContinuation?.resume(throwing: error) } else { loadContinuation?.resume() }
        loadContinuation = nil
    }

    /// 페이지에서 JavaScript를 실행하고 결과를 돌려준다.
    @discardableResult
    func js(_ source: String) async throws -> Any? {
        try await web.callAsyncJavaScript(source, contentWorld: .page)
    }

    /// 툴바를 숨기고 폰트 · 이미지 로딩을 기다린 뒤, 간판마다 게임 번호 · 색상 이름으로 저장한다.
    func render(into outDir: URL) async throws {
        try await js("""
            document.querySelector('.toolbar').style.display = 'none';
            document.documentElement.style.setProperty('--zoom', '1');
            await document.fonts.ready;
            await Promise.all([...document.images].map(i => i.complete ? 0 : new Promise(r => { i.onload = i.onerror = r; })));
            fit(document.getElementById('list'));
            """)

        let variants: [(type: String, color: String, select: String)] = [
            ("A", "red", "neon"), ("A", "green", "neon"),
            ("B", "orange", "banner"), ("B", "blue", "banner"),
        ]
        let count = try await js("return document.querySelectorAll('.holder.A').length;") as? Int ?? 0
        for variant in variants {
            try await js("""
                document.getElementById('\(variant.select)').value = '\(variant.color)';
                applyColors();
                fit(document.getElementById('list'));
                """)
            for index in 0..<count {
                let info = try await js("""
                    const h = document.querySelectorAll('.holder.\(variant.type)')[\(index)];
                    h.scrollIntoView({ block: 'start' });
                    const r = h.getBoundingClientRect();
                    return [Number(h.dataset.no), r.x, r.y, r.width, r.height];
                    """) as? [Double] ?? []
                guard info.count == 5 else { continue }
                try await Task.sleep(for: .milliseconds(60))
                let config = WKSnapshotConfiguration()
                config.rect = CGRect(x: info[1], y: info[2], width: info[3], height: info[4])
                config.snapshotWidth = NSNumber(value: info[3]) // 1pt = 1px
                config.afterScreenUpdates = true
                let image = try await web.takeSnapshot(configuration: config)
                let name = String(format: "%03d-%@-%@.jpg", Int(info[0]), variant.type, variant.color)
                try writeJPEG(image, to: outDir.appending(path: name))
            }
            print("\(variant.type)-\(variant.color): \(count)개")
        }
    }

    private func writeJPEG(_ image: NSImage, to url: URL) throws {
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let data = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85])
        else { throw CocoaError(.fileWriteUnknown) }
        try data.write(to: url)
    }
}

/// 명령줄 인자를 읽어 렌더링을 실행하고 끝나면 종료한다.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        guard args.count == 3 else {
            print("usage: render_signs <booth-signs.html> <out-dir>")
            exit(2)
        }
        let html = URL(filePath: args[1])
        let out = URL(filePath: args[2])
        Task {
            do {
                try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
                let renderer = SignRenderer()
                try await renderer.load(html)
                try await renderer.render(into: out)
                exit(0)
            } catch {
                print("error: \(error)")
                exit(1)
            }
        }
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.prohibited)
    app.run()
}
