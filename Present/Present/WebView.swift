import SwiftUI
import WebKit

struct WebView: NSViewRepresentable {
    let url: String
    var pageZoom: Double = 1.0
    var onSnapshot: ((NSImage) -> Void)?

    private var isImageURL: Bool {
        let lower = url.lowercased().split(separator: "?").first.map(String.init) ?? url.lowercased()
        return lower.hasSuffix(".png") || lower.hasSuffix(".gif") || lower.hasSuffix(".jpg")
            || lower.hasSuffix(".jpeg") || lower.hasSuffix(".webp") || lower.hasSuffix(".svg")
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.allowsBackForwardNavigationGestures = false
        webView.navigationDelegate = context.coordinator
        context.coordinator.webView = webView
        context.coordinator.onSnapshot = onSnapshot
        context.coordinator.startListening()
        applyContent(in: webView, coordinator: context.coordinator)
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        context.coordinator.webView = webView
        context.coordinator.onSnapshot = onSnapshot
        applyContent(in: webView, coordinator: context.coordinator)
    }

    private func applyContent(in webView: WKWebView, coordinator: Coordinator) {
        if isImageURL {
            webView.pageZoom = 1.0
            let resolvedURL = resolveURL(url)
            if coordinator.lastLoadedURL != resolvedURL {
                coordinator.lastLoadedURL = resolvedURL
                let html = """
                <!DOCTYPE html>
                <html><head><meta name="viewport" content="width=device-width">
                <style>*{margin:0;padding:0;overflow:hidden}body{background:#000;display:flex;align-items:center;justify-content:center;width:100vw;height:100vh}img{max-width:100vw;max-height:100vh;object-fit:contain}</style>
                </head><body><img src="\(resolvedURL)"></body></html>
                """
                webView.loadHTMLString(html, baseURL: nil)
            }
        } else {
            coordinator.lastLoadedURL = nil
            webView.pageZoom = pageZoom
            loadURL(in: webView)
        }
    }

    private func resolveURL(_ raw: String) -> String {
        if let parsed = URL(string: raw), parsed.scheme != nil {
            return raw
        }
        return "https://\(raw)"
    }

    private func loadURL(in webView: WKWebView) {
        guard let parsed = URL(string: url), parsed.scheme != nil else {
            if let parsed = URL(string: "https://\(url)") {
                webView.load(URLRequest(url: parsed))
            }
            return
        }
        if webView.url != parsed {
            webView.load(URLRequest(url: parsed))
        }
    }

    class Coordinator: NSObject, WKNavigationDelegate {
        weak var webView: WKWebView?
        var lastLoadedURL: String?
        var onSnapshot: ((NSImage) -> Void)?
        private var observer: NSObjectProtocol?

        func startListening() {
            guard observer == nil else { return }
            observer = NotificationCenter.default.addObserver(
                forName: .remoteScroll, object: nil, queue: .main
            ) { [weak self] notification in
                guard let dy = notification.userInfo?["dy"] as? Double,
                    let webView = self?.webView else { return }
                webView.evaluateJavaScript("window.scrollBy(0, \(dy));", completionHandler: nil)
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            // Take snapshot for thumbnail after page loads
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                guard let onSnapshot = self?.onSnapshot else { return }
                let config = WKSnapshotConfiguration()
                config.snapshotWidth = 200
                webView.takeSnapshot(with: config) { image, _ in
                    if let image = image {
                        onSnapshot(image)
                    }
                }
            }
        }

        deinit {
            if let observer {
                NotificationCenter.default.removeObserver(observer)
            }
        }
    }
}
