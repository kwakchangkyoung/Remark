import Foundation

enum DocumentRenderer {
    nonisolated static func makeUpdatedDocument(documentURL: URL) async -> RenderedDocument? {
        for _ in 0..<10 {
            if let rendered = makeRenderedDocument(documentURL: documentURL), !rendered.data.isEmpty {
                return rendered
            }
            try? await Task.sleep(for: .milliseconds(35))
        }
        return makeRenderedDocument(documentURL: documentURL)
    }

    nonisolated static func makeRenderedDocument(documentURL: URL) -> RenderedDocument? {
        do {
            let data = try Data(contentsOf: documentURL)
            guard let markdown = String(data: data, encoding: .utf8) else {
                return nil
            }
            let started = DispatchTime.now()
            let parts = MarkdownRenderer.renderParts(from: markdown)
            let elapsedNanoseconds = DispatchTime.now().uptimeNanoseconds - started.uptimeNanoseconds
            PerformanceLog.emit("[remark] render \(Int(elapsedNanoseconds / 1_000_000))ms (markdown → html)")
            let completeHTML = try PageSchemeHandler.makeCompleteHTML(
                bodyHTML: (parts.frontMatterHTML ?? "") + parts.bodyHTML
            )
            return RenderedDocument(
                data: data,
                bodyHTML: parts.bodyHTML,
                frontMatterHTML: parts.frontMatterHTML,
                completeHTML: completeHTML
            )
        } catch {
            return nil
        }
    }

}
