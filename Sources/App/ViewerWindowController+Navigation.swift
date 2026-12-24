import AppKit
import WebKit

@MainActor
extension ViewerWindowController {
    func toggleTableOfContents() {
        webView.callAsyncJavaScript(
            "return window.remarkToc ? window.remarkToc.toggle() : {};",
            arguments: [:],
            in: nil,
            in: .page
        ) { result in
            switch result {
            case .success(let value):
                guard let state = value as? [String: Any],
                      let wide = state["wide"] as? Bool,
                      let storedVisible = state["storedVisible"] as? Bool,
                      wide else {
                    return
                }
                UserDefaults.standard.set(storedVisible, forKey: "remark.tableOfContentsVisible")
            case .failure(let error):
                PerformanceLog.emit("[remark] navigation-js-error \(error.localizedDescription)")
            }
        }
    }

    func scrollToHeadingFragment(_ fragment: String) {
        webView.callAsyncJavaScript(
            "return window.remarkViewerScrollToFragment ? window.remarkViewerScrollToFragment(fragment) : false;",
            arguments: ["fragment": fragment],
            in: nil,
            in: .page
        ) { result in
            switch result {
            case .success(let value):
                if ProcessInfo.processInfo.environment["REMARK_DIFF_DEBUG"] != nil {
                    PerformanceLog.emit("[remark] nav-action fragment=\(fragment) found=\(value as? Bool ?? false)")
                }
            case .failure(let error):
                PerformanceLog.emit("[remark] navigation-js-error \(error.localizedDescription)")
            }
        }
    }

    func openSearch() {
        runNavigationScript("if (window.remarkSearch) window.remarkSearch.open();")
    }

    func moveSearchMatch(forward: Bool) {
        let method = forward ? "next" : "previous"
        runNavigationScript("if (window.remarkSearch) window.remarkSearch.\(method)();")
    }

    func moveChange(forward: Bool) {
        runNavigationScript("if (window.remarkDiff) window.remarkDiff.scrollToChange(\(forward ? 1 : -1));")
    }

    func confirmChanges() {
        runNavigationScript("if (window.remarkViewerUpdate) window.remarkViewerUpdate.confirmChanges();")
    }

    func zoomIn() {
        setPageZoom(webView.pageZoom + 0.1)
    }

    func zoomOut() {
        setPageZoom(webView.pageZoom - 0.1)
    }

    func resetZoom() {
        setPageZoom(1)
    }

    private func setPageZoom(_ zoom: Double) {
        let clamped = min(2, max(0.5, (zoom * 100).rounded() / 100))
        webView.callAsyncJavaScript(
            "return window.scrollY / Math.max(1, document.documentElement.scrollHeight - window.innerHeight);",
            arguments: [:],
            in: nil,
            in: .page
        ) { [weak self] result in
            guard let self else { return }
            let ratio = (try? result.get() as? Double) ?? 0
            self.webView.pageZoom = clamped
            UserDefaults.standard.set(clamped, forKey: "remark.pageZoom")
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(100)) { [weak self] in
                self?.webView.callAsyncJavaScript(
                    "window.scrollTo({ top: ratio * Math.max(1, document.documentElement.scrollHeight - window.innerHeight), behavior: 'instant' }); return true;",
                    arguments: ["ratio": ratio],
                    in: nil,
                    in: .page
                ) { _ in
                }
            }
            if ProcessInfo.processInfo.environment["REMARK_DIFF_DEBUG"] != nil {
                PerformanceLog.emit("[remark] nav-action zoom=\(clamped)")
            }
        }
    }

    private func runNavigationScript(_ source: String) {
        webView.callAsyncJavaScript(
            "\(source) return true;",
            arguments: [:],
            in: nil,
            in: .page
        ) { result in
            if case .failure(let error) = result {
                PerformanceLog.emit("[remark] navigation-js-error \(error.localizedDescription)")
            }
        }
    }
}
