import Foundation
import Security
import WebKit

private final class PendingDocumentResponses: @unchecked Sendable {
    private enum State {
        case pending
        case ready(String)
    }

    private let lock = NSLock()
    private var state = State.pending
    private var waitingTasks: [any WKURLSchemeTask] = []

    func readyHTMLOrRegister(_ task: any WKURLSchemeTask) -> String? {
        lock.lock()
        defer { lock.unlock() }

        switch state {
        case .pending:
            waitingTasks.append(task)
            return nil
        case .ready(let html):
            return html
        }
    }

    func finish(html: String) -> [any WKURLSchemeTask] {
        lock.lock()
        state = .ready(html)
        let tasks = waitingTasks
        waitingTasks.removeAll()
        lock.unlock()
        return tasks
    }

    func remove(_ task: any WKURLSchemeTask) {
        lock.lock()
        waitingTasks.removeAll { waitingTask in
            ObjectIdentifier(waitingTask) == ObjectIdentifier(task)
        }
        lock.unlock()
    }
}

final class PageSchemeHandler: NSObject, WKURLSchemeHandler, @unchecked Sendable {
    nonisolated static let scheme = "remark"
    static func documentPageURL(for documentURL: URL) -> URL {
        var components = URLComponents()
        components.scheme = scheme
        components.host = "viewer"
        components.path = documentURL.path
        guard let url = components.url else {
            preconditionFailure("문서 경로로 페이지 URL을 만들 수 없습니다.")
        }
        return url
    }

    nonisolated private static let imageExtensions: Set<String> = [
        "avif", "bmp", "gif", "heic", "ico", "jpeg", "jpg", "png", "svg", "tif", "tiff", "webp"
    ]

    private let documentURL: URL
    private let documentDirectory: URL
    private let pendingDocumentResponses = PendingDocumentResponses()

    init(documentURL: URL) {
        self.documentURL = documentURL
        self.documentDirectory = documentURL.deletingLastPathComponent()
    }

    nonisolated static func makeCompleteHTML(bodyHTML: String, bundle: Bundle = .main) throws -> String {
        let template = try resourceString(named: "viewer", extension: "html", bundle: bundle)
        let css = try ["viewer-base", "viewer-blocks", "viewer-extra", "viewer-nav"]
            .map { try resourceString(named: $0, extension: "css", bundle: bundle) }
            .joined(separator: "\n")
        let javascript = try ["viewer-diff-core", "viewer-diff", "viewer-update", "viewer-toc", "viewer-search", "viewer"]
            .map { try resourceString(named: $0, extension: "js", bundle: bundle) }
            .joined(separator: "\n")
        let nonce = makeNonce()

        return template
            .replacingOccurrences(of: "{{NONCE}}", with: nonce)
            .replacingOccurrences(of: "{{CSS}}", with: css)
            .replacingOccurrences(of: "{{JS}}", with: javascript)
            .replacingOccurrences(of: "{{BODY_HTML}}", with: bodyHTML)
    }

    nonisolated static func makeErrorHTML(message: String, bundle: Bundle = .main) -> String {
        let escapedMessage = escapeHTML(message)
        let body = "<h1>문서를 열 수 없습니다</h1><pre>\(escapedMessage)</pre>"
        if let page = try? makeCompleteHTML(bodyHTML: body, bundle: bundle) {
            return page
        }

        let nonce = makeNonce()
        return """
        <!doctype html>
        <html lang="ko">
        <head>
        <meta charset="utf-8">
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'nonce-\(nonce)'; style-src 'nonce-\(nonce)'; img-src remark: data:; base-uri 'none'; form-action 'none'">
        <style nonce="\(nonce)">html{background:#fcfcfb;color:#22262b}body{font:16px -apple-system,sans-serif;margin:2em}</style>
        </head>
        <body><h1>문서를 열 수 없습니다</h1><pre>\(escapedMessage)</pre>
        <script nonce="\(nonce)">window.webkit.messageHandlers.viewerReady.postMessage({highlightSupport:false});</script>
        </body>
        </html>
        """
    }

    nonisolated func finishDocument(html: String) {
        let tasks = pendingDocumentResponses.finish(html: html)
        for task in tasks {
            guard let url = task.request.url else {
                fail(task, code: NSURLErrorBadURL)
                continue
            }
            respond(to: task, url: url, data: Data(html.utf8), mimeType: "text/html", encoding: "utf-8")
        }
    }

    nonisolated func webView(_ webView: WKWebView, start urlSchemeTask: any WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url else {
            fail(urlSchemeTask, code: NSURLErrorBadURL)
            return
        }

        if isDocumentRequest(url) {
            if let completeHTML = pendingDocumentResponses.readyHTMLOrRegister(urlSchemeTask) {
                respond(to: urlSchemeTask, url: url, data: Data(completeHTML.utf8), mimeType: "text/html", encoding: "utf-8")
            }
            return
        }

        guard let imageURL = localImageURL(for: url), let data = try? Data(contentsOf: imageURL) else {
            fail(urlSchemeTask, code: NSURLErrorFileDoesNotExist)
            return
        }
        respond(to: urlSchemeTask, url: url, data: data, mimeType: mimeType(for: imageURL), encoding: nil)
    }

    nonisolated func webView(_ webView: WKWebView, stop urlSchemeTask: any WKURLSchemeTask) {
        pendingDocumentResponses.remove(urlSchemeTask)
    }

    nonisolated private static func resourceString(named name: String, extension ext: String, bundle: Bundle) throws -> String {
        guard let url = bundle.url(forResource: name, withExtension: ext) else {
            throw PageResourceError.missingResource("\(name).\(ext)")
        }
        let data = try Data(contentsOf: url)
        guard let string = String(data: data, encoding: .utf8) else {
            throw PageResourceError.invalidUTF8("\(name).\(ext)")
        }
        return string
    }

    nonisolated private static func makeNonce() -> String {
        var bytes = [UInt8](repeating: 0, count: 16)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        if status == errSecSuccess {
            return Data(bytes).base64EncodedString()
        }
        return UUID().uuidString.replacingOccurrences(of: "-", with: "")
    }

    nonisolated private static func escapeHTML(_ string: String) -> String {
        string
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    nonisolated private func isDocumentRequest(_ url: URL) -> Bool {
        url.scheme == Self.scheme && url.host == "viewer" && url.path == documentURL.path
    }

    nonisolated private func localImageURL(for url: URL) -> URL? {
        guard url.scheme == Self.scheme, url.host == "viewer" else {
            return nil
        }
        let pathExtension = url.pathExtension.lowercased()
        guard Self.imageExtensions.contains(pathExtension) else {
            return nil
        }

        let candidate = URL(fileURLWithPath: url.path).standardizedFileURL
        let rootPath = Self.canonicalPath(documentDirectory)
        let candidatePath = Self.canonicalPath(candidate)
        let rootPrefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
        guard candidatePath.hasPrefix(rootPrefix) else {
            return nil
        }
        return candidate
    }

    nonisolated private static func canonicalPath(_ url: URL) -> String {
        url.resolvingSymlinksInPath().path.precomposedStringWithCanonicalMapping
    }

    nonisolated private func mimeType(for url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "avif": return "image/avif"
        case "bmp": return "image/bmp"
        case "gif": return "image/gif"
        case "heic": return "image/heic"
        case "ico": return "image/x-icon"
        case "jpeg", "jpg": return "image/jpeg"
        case "png": return "image/png"
        case "svg": return "image/svg+xml"
        case "tif", "tiff": return "image/tiff"
        case "webp": return "image/webp"
        default: return "application/octet-stream"
        }
    }

    nonisolated private func respond(
        to task: any WKURLSchemeTask,
        url: URL,
        data: Data,
        mimeType: String,
        encoding: String?
    ) {
        let response = URLResponse(
            url: url,
            mimeType: mimeType,
            expectedContentLength: data.count,
            textEncodingName: encoding
        )
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    nonisolated private func fail(_ task: any WKURLSchemeTask, code: Int) {
        task.didFailWithError(NSError(domain: NSURLErrorDomain, code: code))
    }
}

private enum PageResourceError: Error {
    case missingResource(String)
    case invalidUTF8(String)
}
