import AppKit
import OSLog
import WebKit

private enum PerformanceLog {
    private static let log = OSLog(subsystem: "app.remark.Remark", category: "performance")

    static func emit(_ message: String) {
        FileHandle.standardOutput.write(Data((message + "\n").utf8))
        os_log("%{public}@", log: log, type: .info, message)
    }
}

private enum ProcessStartClock {
    static let processStartDate: Date = kernelProcessStartDate() ?? Date()

    static func millisecondsSinceProcessStart() -> Int {
        let milliseconds = Date().timeIntervalSince(processStartDate) * 1000
        return Int(max(0, milliseconds).rounded())
    }

    private static func kernelProcessStartDate() -> Date? {
        var mib = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.size
        let result = sysctl(&mib, UInt32(mib.count), &info, &size, nil, 0)
        guard result == 0 else {
            return nil
        }

        let startTime = info.kp_proc.p_starttime
        let seconds = TimeInterval(startTime.tv_sec) + TimeInterval(startTime.tv_usec) / 1_000_000
        return Date(timeIntervalSince1970: seconds)
    }
}

private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var delegate: (any WKScriptMessageHandler)?

    init(delegate: any WKScriptMessageHandler) {
        self.delegate = delegate
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        delegate?.userContentController(userContentController, didReceive: message)
    }
}

private final class ViewerWebView: WKWebView {
    var onDropMarkdown: ((URL) -> Void)?

    override init(frame frameRect: CGRect, configuration: WKWebViewConfiguration) {
        super.init(frame: frameRect, configuration: configuration)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) {
        fatalError("Interface Builder는 사용하지 않습니다.")
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        droppedMarkdownURL(from: sender) == nil ? [] : .copy
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        droppedMarkdownURL(from: sender) == nil ? [] : .copy
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        guard let url = droppedMarkdownURL(from: sender) else {
            return false
        }
        onDropMarkdown?(url)
        return true
    }

    private func droppedMarkdownURL(from sender: any NSDraggingInfo) -> URL? {
        guard let objects = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: nil) else {
            return nil
        }

        for case let item as NSURL in objects {
            guard item.isFileURL, let path = item.path else {
                continue
            }
            let url = URL(fileURLWithPath: path)
            if ["md", "markdown"].contains(url.pathExtension.lowercased()) {
                return url
            }
        }
        return nil
    }
}

@MainActor
final class ViewerWindowController: NSWindowController, NSWindowDelegate, WKNavigationDelegate, WKScriptMessageHandler {
    private static let readyMessageName = "viewerReady"
    private static var hasLoggedFirstPaint = false

    let documentURL: URL
    var onClose: (() -> Void)?

    private let openMarkdown: (URL) -> Void
    private let webView: ViewerWebView
    private let pageSchemeHandler: PageSchemeHandler
    private var renderTask: Task<Void, Never>?

    required init?(coder: NSCoder) {
        fatalError("Interface Builder는 사용하지 않습니다.")
    }

    init(documentURL: URL, openMarkdown: @escaping (URL) -> Void) {
        self.documentURL = documentURL
        self.openMarkdown = openMarkdown

        let schemeHandler = PageSchemeHandler(documentURL: documentURL)
        self.pageSchemeHandler = schemeHandler
        let renderTask = Task.detached(priority: .userInitiated) { [schemeHandler, documentURL] in
            let pageHTML = Self.makePageHTML(documentURL: documentURL)
            schemeHandler.finishDocument(html: pageHTML)
        }

        let userContentController = WKUserContentController()
        let configuration = WKWebViewConfiguration()
        configuration.userContentController = userContentController
        configuration.setURLSchemeHandler(schemeHandler, forURLScheme: PageSchemeHandler.scheme)

        let webView = ViewerWebView(frame: .zero, configuration: configuration)
        self.webView = webView

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 860, height: 900),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: true
        )

        super.init(window: window)

        self.renderTask = renderTask
        window.delegate = self
        window.contentView = webView
        webView.alphaValue = 0
        webView.navigationDelegate = self
        webView.onDropMarkdown = { [weak self] url in
            self?.openMarkdown(url)
        }
        userContentController.add(WeakScriptMessageHandler(delegate: self), name: Self.readyMessageName)

        webView.load(URLRequest(url: PageSchemeHandler.documentPageURL(for: documentURL)))

        window.center()
        window.minSize = NSSize(width: 520, height: 420)
        window.title = documentURL.lastPathComponent
        window.titlebarAppearsTransparent = true
        window.tabbingIdentifier = "markdown-document"
        window.tabbingMode = .preferred
        window.backgroundColor = Self.windowBackgroundColor()
        window.isReleasedWhenClosed = false
    }

    func windowWillClose(_ notification: Notification) {
        renderTask?.cancel()
        onClose?()
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = navigationAction.request.url else {
            return .cancel
        }

        if url.scheme == PageSchemeHandler.scheme {
            if isDocumentNavigation(url) {
                return .allow
            }
            if let markdownURL = markdownFileURL(from: url) {
                openMarkdown(markdownURL)
            }
            return .cancel
        }

        if url.scheme == "http" || url.scheme == "https" {
            NSWorkspace.shared.open(url)
            return .cancel
        }

        return .cancel
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
        PerformanceLog.emit("[remark] navigation-error \(error.localizedDescription)")
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
        PerformanceLog.emit("[remark] navigation-error \(error.localizedDescription)")
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == Self.readyMessageName, message.frameInfo.isMainFrame else {
            return
        }

        webView.alphaValue = 1
        if window?.representedURL == nil {
            let representedURL = documentURL
            DispatchQueue.main.async { [weak self] in
                self?.window?.representedURL = representedURL
            }
        }
        guard !Self.hasLoggedFirstPaint else {
            return
        }
        Self.hasLoggedFirstPaint = true

        let milliseconds = ProcessStartClock.millisecondsSinceProcessStart()
        PerformanceLog.emit("[remark] first-paint \(milliseconds)ms (process start → ready)")

        var highlightSupport = false
        if let body = message.body as? [String: Any], let value = body["highlightSupport"] as? Bool {
            highlightSupport = value
        }
        PerformanceLog.emit("[remark] highlight-api supported=\(highlightSupport ? "yes" : "no")")
    }

    private nonisolated static func makePageHTML(documentURL: URL) -> String {
        do {
            let data = try Data(contentsOf: documentURL)
            guard let markdown = String(data: data, encoding: .utf8) else {
                throw DocumentLoadError.invalidUTF8
            }

            let started = DispatchTime.now()
            let bodyHTML = MarkdownRenderer.renderHTML(from: markdown)
            let elapsedNanoseconds = DispatchTime.now().uptimeNanoseconds - started.uptimeNanoseconds
            let elapsedMilliseconds = Int(elapsedNanoseconds / 1_000_000)
            PerformanceLog.emit("[remark] render \(elapsedMilliseconds)ms (markdown → html)")

            return try PageSchemeHandler.makeCompleteHTML(bodyHTML: bodyHTML)
        } catch {
            return PageSchemeHandler.makeErrorHTML(message: "\(documentURL.path): \(error.localizedDescription)")
        }
    }

    private static func windowBackgroundColor() -> NSColor {
        NSColor(name: nil) { appearance in
            if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
                return NSColor(calibratedRed: 0x17 / 255, green: 0x19 / 255, blue: 0x1c / 255, alpha: 1)
            }
            return NSColor(calibratedRed: 0xfc / 255, green: 0xfc / 255, blue: 0xfb / 255, alpha: 1)
        }
    }

    private func isDocumentNavigation(_ url: URL) -> Bool {
        url.host == "viewer" && url.path == documentURL.path
    }

    private func markdownFileURL(from url: URL) -> URL? {
        guard url.host == "viewer", ["md", "markdown"].contains(url.pathExtension.lowercased()) else {
            return nil
        }

        return URL(fileURLWithPath: url.path).standardizedFileURL
    }
}

private enum DocumentLoadError: LocalizedError {
    case invalidUTF8

    var errorDescription: String? {
        "UTF-8로 읽을 수 없습니다."
    }
}
