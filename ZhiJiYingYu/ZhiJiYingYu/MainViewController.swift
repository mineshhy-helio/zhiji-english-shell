import UIKit
import WebKit

/// 智记英语 iOS 壳：WKWebView 加载 https://zhijiyy.com/。
/// 架构与智学伴 App 一致（纯原生壳、前端零改动），但 UA、域名、Bundle ID、
/// 主题色、签名全部是智记英语独立一套，不复用智学伴的任何标识。
class MainViewController: UIViewController, WKNavigationDelegate, WKUIDelegate {

    static let appURL = "https://zhijiyy.com/"
    /// 智记英语专属标识；新窗口/外链由本壳 createWebViewWith 与 decidePolicyFor 接管
    /// ZJ_IOS_DICT_20261221：带上传后的构建号（CFBundleVersion），网页据此判断这个安装包已登记麦克风，
    /// 才会启用真实录音；商店旧版 1.0(104) 的 UA 没有这截，网页会改走键盘「听写」且不碰麦克风。
    static let uaSuffix: String = {
        let build = (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "0"
        return " ZhiJiEnglishApp/1 (iOS; WKWebView; build \(build))"
    }()

    private var webView: WKWebView!
    private var progressView: UIProgressView!
    private var progressObs: NSKeyValueObservation?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .white

        let config = WKWebViewConfiguration()
        // 允许 inline 播放（课件视频），允许 JS 打开新窗由本壳接管
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.bounces = false
        webView.scrollView.alwaysBounceHorizontal = false
        webView.scrollView.alwaysBounceVertical = false
        webView.scrollView.showsHorizontalScrollIndicator = false
        webView.scrollView.showsVerticalScrollIndicator = false
        // 缩放兜底：即使网页 viewport 未生效，WKWebView 也不允许捏合放大
        webView.scrollView.minimumZoomScale = 1.0
        webView.scrollView.maximumZoomScale = 1.0
        webView.scrollView.keyboardDismissMode = .interactive
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        // UA 追加智记英语 App 标识；App 内新窗口与外链由原生层接管
        webView.customUserAgent = defaultUA() + Self.uaSuffix

        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            webView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])

        // 顶部加载进度条
        progressView = UIProgressView(progressViewStyle: .bar)
        progressView.progressTintColor = UIColor(red: 1.0, green: 0.42, blue: 0.36, alpha: 1)
        progressView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(progressView)
        NSLayoutConstraint.activate([
            progressView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            progressView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            progressView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            progressView.heightAnchor.constraint(equalToConstant: 2)
        ])
        progressObs = webView.observe(\.estimatedProgress, options: .new) { [weak self] _, _ in
            guard let self = self else { return }
            self.progressView.progress = Float(self.webView.estimatedProgress)
            self.progressView.isHidden = self.webView.estimatedProgress >= 1.0
        }

        loadFresh()
    }

    /// 与 Android freshUrl() 对齐：加时间戳绕开缓存，服务端改前端后立即可见
    private func loadFresh() {
        let sep = Self.appURL.contains("?") ? "&" : "?"
        let url = Self.appURL + sep + "_t=" + String(Int(Date().timeIntervalSince1970))
        webView.load(URLRequest(url: URL(string: url)!))
    }

    private func defaultUA() -> String {
        // 取一个标准 Safari UA 作为基底，再追加标识
        let ver = UIDevice.current.systemVersion
        let model = UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
        return "Mozilla/5.0 (\(model); CPU \(model) OS \(ver.replacingOccurrences(of: ".", with: "_")) like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/\(ver) Mobile/15E148 Safari/604.1"
    }

    // MARK: - 外链拦截：站内继续在壳内打开，站外跳系统浏览器
    private func isInternal(_ url: URL) -> Bool {
        guard let host = url.host else { return false }
        // 只认智记英语根域；智学伴的 xue. / xuezhitong. 子域不属于本 App
        return host == "zhijiyy.com" || host == "www.zhijiyy.com"
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow); return
        }
        if url.scheme == "http" || url.scheme == "https" {
            if isInternal(url) {
                decisionHandler(.allow)
            } else {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
                decisionHandler(.cancel)
            }
        } else if url.scheme == "tel" || url.scheme == "mailto" {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            decisionHandler(.cancel)
        } else {
            decisionHandler(.allow)
        }
    }

    /// target=_blank / window.open 的弹窗：站内直接在当前 WebView 打开
    /// 注意 WKUIDelegate 的 Swift 参数标签是 createWebViewWith（不是
    /// createWebViewWithConfiguration），写错会编译成"近似匹配"而永不回调。
    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url, isInternal(url) {
            webView.load(URLRequest(url: url))
        } else if let url = navigationAction.request.url {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
        return nil
    }

    // MARK: - 麦克风 / 摄像头：网页申请录音（语音输入、跟读评测）或拍摄时，交给 iOS 系统弹窗
    /// 不实现这个方法时，iOS 15 及以上会直接拒绝网页的麦克风/摄像头请求，网页上表现为「浏览器不支持录音」。
    /// 这里一律放行到系统层面：第一次使用时 iOS 会用 Info.plist 里的用途说明询问用户，之后按「设置」里的开关执行。
    @available(iOS 15.0, *)
    func webView(_ webView: WKWebView,
                 requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo,
                 type: WKMediaCaptureType,
                 decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(.grant)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        progressView.isHidden = true
        // 根域前端 zxbInApp() 依据 UA 判断是否在 App 内（用于控制全屏浮层打开
        // 外链/视频/实验）。Android 用真实 GeckoView 内核天然命中；iOS 是
        // WKWebView，故在页面脚本加载完成后由原生壳声明一次，保证两端一致，
        // 且线上前端一行都不用改。
        webView.evaluateJavaScript(
            "(function(){" +
            "var m=document.querySelector('meta[name=viewport]');" +
            "if(m){var c=m.getAttribute('content')||'';" +
            "if(!/maximum-scale/.test(c)){m.setAttribute('content',c+', maximum-scale=1, user-scalable=no');}}" +
            "if (typeof window.zxbInApp === 'function') { window.zxbInApp = function(){ return true; }; }" +
            "})()"
        ) { _, _ in }
    }

    // JS 弹窗（alert/confirm）转成原生，避免 WKWebView 默认不显示
    func webView(_ webView: WKWebView,
                 runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping () -> Void) {
        let ac = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "好", style: .default) { _ in completionHandler() })
        present(ac, animated: true)
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (Bool) -> Void) {
        let ac = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(false) })
        ac.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler(true) })
        present(ac, animated: true)
    }

    override var prefersStatusBarHidden: Bool { return false }
    /// iPhone 锁竖屏（旋转会让 H5 重排，看起来像界面被放大/变形）；iPad 保持全方向
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        return UIDevice.current.userInterfaceIdiom == .pad ? .all : .portrait
    }
}
