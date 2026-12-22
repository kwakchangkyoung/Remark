import CMarkBridge
import Foundation

enum MarkdownRenderer {
    static func renderHTML(from markdown: String) -> String {
        let parts = renderParts(from: markdown)
        return (parts.frontMatterHTML ?? "") + parts.bodyHTML
    }

    static func renderParts(from markdown: String) -> (bodyHTML: String, frontMatterHTML: String?) {
        let parts = splitFrontMatter(markdown)
        return (renderGFMHTML(parts.markdown), parts.frontMatterHTML)
    }

    private static func renderGFMHTML(_ markdown: String) -> String {
        var bytes = [UInt8](markdown.utf8)
        let inputLength = bytes.count
        if bytes.isEmpty {
            bytes.append(0)
        }

        return bytes.withUnsafeBytes { rawBuffer in
            guard let baseAddress = rawBuffer.baseAddress else {
                return ""
            }

            let htmlPointer = baseAddress.withMemoryRebound(to: CChar.self, capacity: rawBuffer.count) { input in
                remark_render_gfm_html(input, inputLength)
            }
            guard let htmlPointer else {
                return ""
            }
            defer {
                remark_free_html(htmlPointer)
            }
            return String(cString: htmlPointer)
        }
    }

    private static func splitFrontMatter(_ markdown: String) -> (markdown: String, frontMatterHTML: String?) {
        let lines = markdown.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard lines.first.map(stripCarriageReturn) == "---" else {
            return (markdown, nil)
        }

        var closingIndex: Int?
        for index in 1..<lines.count {
            let marker = stripCarriageReturn(lines[index])
            if marker == "---" || marker == "..." {
                closingIndex = index
                break
            }
        }
        guard let closingIndex else {
            return (markdown, nil)
        }

        let bodyLines = Array(lines[(closingIndex + 1)...])
        let blankLineCount = closingIndex + 1
        let adjustedMarkdown = String(repeating: "\n", count: blankLineCount) + bodyLines.joined(separator: "\n")
        let frontMatterLines = Array(lines[1..<closingIndex])
        return (adjustedMarkdown, makeFrontMatterHTML(lines: frontMatterLines))
    }

    private static func stripCarriageReturn(_ line: String) -> String {
        line.hasSuffix("\r") ? String(line.dropLast()) : line
    }

    private static func makeFrontMatterHTML(lines: [String]) -> String? {
        guard !lines.isEmpty else {
            return nil
        }

        var rows = ""
        for line in lines {
            if let colonIndex = line.firstIndex(of: ":"), colonIndex != line.startIndex {
                let key = String(line[..<colonIndex]).trimmingCharacters(in: .whitespaces)
                let value = String(line[line.index(after: colonIndex)...]).trimmingCharacters(in: .whitespaces)
                if !key.isEmpty {
                    rows += "<tr><th scope=\"row\">\(escapeHTML(key))</th><td>\(escapeHTML(value))</td></tr>\n"
                } else {
                    rows += rawFrontMatterRow(line)
                }
            } else {
                rows += rawFrontMatterRow(line)
            }
        }

        return """
        <aside class="front-matter" aria-label="문서 정보">
        <details open>
        <summary>문서 정보</summary>
        <table>
        <tbody>
        \(rows)</tbody>
        </table>
        </details>
        </aside>
        """
    }

    private static func rawFrontMatterRow(_ line: String) -> String {
        "<tr><td colspan=\"2\" class=\"front-matter-raw\">\(escapeHTML(line))</td></tr>\n"
    }

    private static func escapeHTML(_ string: String) -> String {
        string
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }
}
