import CMarkBridge

enum MarkdownRenderer {
    static func renderHTML(from markdown: String) -> String {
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
}
