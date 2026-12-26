import AppKit
import WebKit

@MainActor
final class ViewerWindowController: NSWindowController, NSWindowDelegate, WKNavigationDelegate, WKScriptMessageHandler {
    private static let readyMessageName = "viewerReady"
    private static let updateMessageName = "viewerUpdated"
    private static let debugMessageName = "viewerDebug"
    private static var hasLoggedFirstPaint = false

    let documentURL: URL
    var onClose: (() -> Void)?
    var onFirstPaint: (() -> Void)?

    private let openMarkdown: (URL, String?) -> Void
    private var pendingFragment: String?
    let webView: ViewerWebView
    private let pageSchemeHandler: PageSchemeHandler
    private var renderTask: Task<Void, Never>?
    private var updateTask: Task<Void, Never>?
    private var fileWatcher: FileWatcher?
    private let documentDataCache = DocumentDataCache()
    private var updateStartedAt: Date?

    required init?(coder: NSCoder) {
        fatalError("Interface Builder는 사용하지 않습니다.")
    }

    init(documentURL: URL, initialFragment: String? = nil, openMarkdown: @escaping (URL, String?) -> Void) {
        self.documentURL = documentURL
        self.pendingFragment = initialFragment
        self.openMarkdown = openMarkdown

        let schemeHandler = PageSchemeHandler(documentURL: documentURL)
        self.pageSchemeHandler = schemeHandler
        let documentDataCache = documentDataCache
        let renderTask = Task.detached(priority: .userInitiated) { [schemeHandler, documentURL] in
            let pageHTML: String
            if let rendered = DocumentRenderer.makeRenderedDocument(documentURL: documentURL) {
                documentDataCache.seed(rendered.data)
                pageHTML = rendered.completeHTML
            } else {
                pageHTML = PageSchemeHandler.makeErrorHTML(message: "\(documentURL.path): 문서를 읽을 수 없습니다.")
            }
            schemeHandler.finishDocument(html: pageHTML)
        }

        let userContentController = WKUserContentController()
        let configuration = WKWebViewConfiguration()
        configuration.userContentController = userContentController
        configuration.setURLSchemeHandler(schemeHandler, forURLScheme: PageSchemeHandler.scheme)

        let webView = ViewerWebView(frame: .zero, configuration: configuration)
        let storedZoom = UserDefaults.standard.double(forKey: "remark.pageZoom")
        if storedZoom > 0 {
            webView.pageZoom = storedZoom
        }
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
        TitlebarDragView.install(over: webView, in: window)
        webView.alphaValue = 0
        webView.navigationDelegate = self
        webView.onDropMarkdown = { [weak self] url in
            self?.openMarkdown(url, nil)
        }
        userContentController.add(WeakScriptMessageHandler(delegate: self), name: Self.readyMessageName)
        userContentController.add(WeakScriptMessageHandler(delegate: self), name: Self.updateMessageName)
        userContentController.add(WeakScriptMessageHandler(delegate: self), name: Self.debugMessageName)
        let diffDebugEnabled = ProcessInfo.processInfo.environment["REMARK_DIFF_DEBUG"] != nil
        let tocVisible = UserDefaults.standard.bool(forKey: "remark.tableOfContentsVisible")
        userContentController.addUserScript(WKUserScript(
            source: "window.__REMARK_DIFF_DEBUG = \(diffDebugEnabled); window.__REMARK_TOC_VISIBLE = \(tocVisible);",
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        ))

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
        updateTask?.cancel()
        fileWatcher?.cancel()
        onClose?()
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = navigationAction.request.url else {
            return .cancel
        }

        if navigationAction.navigationType != .linkActivated {
            return isDocumentNavigation(url) ? .allow : .cancel
        }

        let action = ViewerLinkResolver.resolve(url: url, documentURL: documentURL) { candidate in
            ViewerLinkResolver.fileState(for: candidate)
        }
        switch action {
        case .scrollToFragment(let fragment):
            emitLinkAction("fragment path=\(documentURL.path) fragment=\(fragment)")
            scrollToHeadingFragment(fragment)
        case .openMarkdown(let markdownURL, let fragment):
            emitLinkAction("markdown path=\(markdownURL.path) fragment=\(fragment ?? "")")
            openMarkdown(markdownURL, fragment)
        case .openLocalFile(let fileURL):
            emitLinkAction("local path=\(fileURL.path)")
            NSWorkspace.shared.open(fileURL)
        case .revealInFinder(let fileURL):
            emitLinkAction("reveal path=\(fileURL.path)")
            NSWorkspace.shared.activateFileViewerSelecting([fileURL])
        case .missingFile(let fileURL):
            emitLinkAction("missing path=\(fileURL.path)")
            presentMissingFileAlert(for: fileURL)
        case .openExternal(let externalURL):
            emitLinkAction("external url=\(externalURL.absoluteString)")
            NSWorkspace.shared.open(externalURL)
        case .blocked:
            emitLinkAction("blocked url=\(url.absoluteString)")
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
        guard message.frameInfo.isMainFrame else {
            return
        }
        if message.name == Self.updateMessageName {
            handleUpdateMessage(message)
            return
        }
        if message.name == Self.debugMessageName {
            if ProcessInfo.processInfo.environment["REMARK_DIFF_DEBUG"] != nil {
                PerformanceLog.emit("[remark] js-debug \(message.body)")
            }
            return
        }
        guard message.name == Self.readyMessageName else {
            return
        }

        webView.alphaValue = 1
        if window?.representedURL == nil {
            let representedURL = documentURL
            DispatchQueue.main.async { [weak self] in
                self?.window?.representedURL = representedURL
            }
        }
        startWatchingFile()
        installLiveTestScrollIfNeeded()
        if let fragment = pendingFragment {
            pendingFragment = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(120)) { [weak self] in
                self?.scrollToHeadingFragment(fragment)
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
        onFirstPaint?()
    }

    private func startWatchingFile() {
        guard fileWatcher == nil else {
            return
        }
        let watcher = FileWatcher(url: documentURL) { [weak self] _, firstEventDate in
            Task { @MainActor [weak self] in
                self?.handleFileEvent(at: firstEventDate)
            }
        }
        fileWatcher = watcher
        watcher.start()
    }

    private func handleFileEvent(at firstEventDate: Date) {
        updateTask?.cancel()
        let cache = documentDataCache
        let documentURL = documentURL
        updateTask = Task.detached(priority: .userInitiated) { [weak self] in
            guard let rendered = await DocumentRenderer.makeUpdatedDocument(documentURL: documentURL),
                  cache.replaceIfChanged(rendered.data),
                  let self else {
                return
            }
            await self.applyRenderedUpdate(rendered, firstEventDate: firstEventDate)
        }
    }

    private func applyRenderedUpdate(_ rendered: RenderedDocument, firstEventDate: Date) {
        updateStartedAt = firstEventDate
        webView.callAsyncJavaScript(
            "return window.remarkViewer.update(bodyHTML, frontMatterHTML);",
            arguments: ["bodyHTML": rendered.bodyHTML, "frontMatterHTML": rendered.frontMatterHTML ?? ""],
            in: nil,
            in: .page
        ) { result in
            if case .failure(let error) = result {
                let userInfo = (error as NSError).userInfo
                    .map { key, value in "\(key)=\(value)" }
                    .sorted()
                    .joined(separator: " | ")
                PerformanceLog.emit("[remark] update-js-error \(error.localizedDescription) \(userInfo)")
            }
        }
    }

    private func handleUpdateMessage(_ message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let updateStartedAt else {
            return
        }
        let elapsed = Int((Date().timeIntervalSince(updateStartedAt) * 1000).rounded())
        let reused = body["reused"] as? Int ?? 0
        let inserted = body["inserted"] as? Int ?? 0
        let removed = body["removed"] as? Int ?? 0
        let anchorDelta = body["anchorDelta"] as? Double ?? 0
        let added = body["added"] as? Int ?? 0
        let modified = body["modified"] as? Int ?? 0
        let diffRemoved = body["diffRemoved"] as? Int ?? 0
        let places = body["places"] as? Int ?? 0
        let diff = body["diff"] as? Double ?? 0
        PerformanceLog.emit("[remark] update \(elapsed)ms (file event → dom applied) reused=\(reused) inserted=\(inserted) removed=\(removed) anchorDelta=\(anchorDelta)px changes added=\(added) modified=\(modified) removed=\(diffRemoved) places=\(places) diff=\(diff)ms")
        self.updateStartedAt = nil
        if ProcessInfo.processInfo.environment["REMARK_DIFF_DEBUG"] != nil,
           ProcessInfo.processInfo.environment["REMARK_DIFF_AUTOCONFIRM"] != nil {
            webView.callAsyncJavaScript(
                "window.remarkViewerUpdate.confirmChanges(); return true;",
                arguments: [:],
                in: nil,
                in: .page
            ) { _ in
            }
        }
    }

    private func installLiveTestScrollIfNeeded() {
        guard ProcessInfo.processInfo.environment["REMARK_LIVE_SCROLL"] != nil else {
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(300)) { [weak self] in
            self?.webView.callAsyncJavaScript(
                "window.scrollTo(0, document.body.scrollHeight * 0.55); return true;",
                arguments: [:],
                in: nil,
                in: .page
            ) { _ in
            }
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

    private func emitLinkAction(_ message: String) {
        if ProcessInfo.processInfo.environment["REMARK_DIFF_DEBUG"] != nil {
            PerformanceLog.emit("[remark] link-action \(message)")
        }
    }

    private func presentMissingFileAlert(for fileURL: URL) {
        guard let window else {
            return
        }
        let alert = NSAlert()
        alert.messageText = "파일을 찾을 수 없습니다"
        alert.informativeText = fileURL.path
        alert.alertStyle = .warning
        alert.addButton(withTitle: "확인")
        alert.beginSheetModal(for: window)
    }
}
