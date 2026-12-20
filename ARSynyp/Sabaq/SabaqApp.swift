import SwiftUI
import WebKit

/// SABAQ Live серверінің мекенжайы (Info.plist → SabaqURL, Codemagic-те SABAQ_URL арқылы беріледі)
enum SabaqConfig {
    static var url: URL {
        let raw = (Bundle.main.object(forInfoDictionaryKey: "SabaqURL") as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
        return URL(string: raw.isEmpty ? "https://sabaq.live" : raw) ?? URL(string: "https://sabaq.live")!
    }
}

/// Негізгі экран: SABAQ Live (веб) + нативті AR (ARKit/LiDAR, қолмен басқару)
struct RootView: View {
    @EnvironmentObject var model: AppModel
    @State private var arOpen = false

    var body: some View {
        SabaqWebScreen(onAR: { subject in open(subject) })
            .ignoresSafeArea(edges: .bottom)
            .fullScreenCover(isPresented: $arOpen, onDismiss: { model.classroom.pause() }) {
                ContentView(autoStart: true)
                    .environmentObject(model)
                    .preferredColorScheme(.dark)
                    .statusBarHidden(true)
            }
    }

    private func open(_ subject: String?) {
        model.exitAR = { arOpen = false }
        model.classroom.request(subject: subject)
        if arOpen { return }
        arOpen = true
    }
}

struct SabaqWebScreen: View {
    let onAR: (String?) -> Void
    @StateObject private var web = SabaqWebState()

    var body: some View {
        ZStack {
            SabaqWebView(state: web, onAR: onAR)
            if web.loading && !web.loadedOnce {
                VStack(spacing: 14) {
                    Image("Splash").resizable().scaledToFit().frame(width: 96, height: 96).clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    ProgressView()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(red: 0xf3 / 255, green: 0xf6 / 255, blue: 0xfb / 255))
            }
            if let err = web.error {
                VStack(spacing: 12) {
                    Image(systemName: "wifi.exclamationmark").font(.system(size: 40)).foregroundStyle(.secondary)
                    Text("Байланыс жоқ").font(.headline)
                    Text(err).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    Button("Қайта көру") { web.reload() }.buttonStyle(.borderedProminent)
                    Button("AR Сынып (интернетсіз)") { onAR(nil) }.buttonStyle(.bordered)
                }
                .padding(28)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.systemBackground))
            }
        }
    }
}

@MainActor
final class SabaqWebState: ObservableObject {
    @Published var loading = true
    @Published var loadedOnce = false
    @Published var error: String? = nil
    weak var webView: WKWebView?
    func reload() {
        error = nil
        if let w = webView { if w.url == nil { w.load(URLRequest(url: SabaqConfig.url)) } else { w.reload() } }
    }
}

struct SabaqWebView: UIViewRepresentable {
    @ObservedObject var state: SabaqWebState
    let onAR: (String?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(state: state, onAR: onAR) }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .default()          // кіру (cookie) сақталады
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        let ucc = WKUserContentController()
        ucc.add(context.coordinator, name: "sabaqAR")
        // Веб жаққа нативті қосымшада екенін білдіру
        ucc.addUserScript(WKUserScript(source: "window.SABAQ_NATIVE='ios';document.documentElement.classList.add('sabaq-native');", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        cfg.userContentController = ucc
        cfg.applicationNameForUserAgent = "SABAQLive-iOS/1.0"

        let w = WKWebView(frame: .zero, configuration: cfg)
        w.navigationDelegate = context.coordinator
        w.uiDelegate = context.coordinator
        w.allowsBackForwardNavigationGestures = true
        w.scrollView.contentInsetAdjustmentBehavior = .automatic
        if #available(iOS 16.4, *) { w.isInspectable = true }
        let rc = UIRefreshControl()
        rc.addTarget(context.coordinator, action: #selector(Coordinator.pull(_:)), for: .valueChanged)
        w.scrollView.refreshControl = rc
        state.webView = w
        w.load(URLRequest(url: SabaqConfig.url))
        return w
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
        let state: SabaqWebState
        let onAR: (String?) -> Void
        init(state: SabaqWebState, onAR: @escaping (String?) -> Void) { self.state = state; self.onAR = onAR }

        @objc func pull(_ rc: UIRefreshControl) { state.webView?.reload(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { rc.endRefreshing() } }

        func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "sabaqAR" else { return }
            let subject = (message.body as? [String: Any])?["subject"] as? String
            Task { @MainActor in self.onAR(subject) }
        }

        // /ar/?subject=… сілтемесі — нативті AR-да ашылады
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = action.request.url else { return decisionHandler(.allow) }
            if url.host == SabaqConfig.url.host, (url.path == "/ar" || url.path.hasPrefix("/ar/")) {
                let subject = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "subject" })?.value
                decisionHandler(.cancel)
                Task { @MainActor in self.onAR(subject) }
                return
            }
            // Сыртқы сілтемелер (WhatsApp, т.б.) — жүйелік қосымшада
            if let scheme = url.scheme, !["http", "https", "about", "blob", "data"].contains(scheme) {
                UIApplication.shared.open(url); return decisionHandler(.cancel)
            }
            if action.targetFrame == nil, url.host != SabaqConfig.url.host {
                UIApplication.shared.open(url); return decisionHandler(.cancel)
            }
            decisionHandler(.allow)
        }

        // target=_blank → сол терезеде
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = action.request.url {
                if url.host == SabaqConfig.url.host { webView.load(action.request) } else { UIApplication.shared.open(url) }
            }
            return nil
        }

        // window.confirm / alert — нативті диалог
        func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
            present(UIAlertController(title: nil, message: message, preferredStyle: .alert), actions: [("OK", .default, { completionHandler() })])
        }
        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            present(UIAlertController(title: nil, message: message, preferredStyle: .alert), actions: [("Бас тарту", .cancel, { completionHandler(false) }), ("Иә", .default, { completionHandler(true) })])
        }
        private func present(_ a: UIAlertController, actions: [(String, UIAlertAction.Style, () -> Void)]) {
            for (t, s, f) in actions { a.addAction(UIAlertAction(title: t, style: s) { _ in f() }) }
            guard let root = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first?.rootViewController else { actions.last?.2(); return }
            var top = root; while let p = top.presentedViewController { top = p }
            top.present(a, animated: true)
        }

        // Камера/микрофон (веб AR-ға емес, бірақ кейін видео үшін) — сайтқа рұқсат
        func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) {
            decisionHandler(origin.host == SabaqConfig.url.host ? .grant : .prompt)
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) { Task { @MainActor in state.loading = true } }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { Task { @MainActor in state.loading = false; state.loadedOnce = true; state.error = nil } }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { fail(error) }
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { fail(error) }
        private func fail(_ error: Error) {
            let e = error as NSError
            if e.code == NSURLErrorCancelled { return }
            Task { @MainActor in state.loading = false; if !state.loadedOnce { state.error = e.localizedDescription } }
        }
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { webView.reload() }
    }
}
