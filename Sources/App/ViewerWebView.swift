import AppKit
import WebKit

final class ViewerWebView: WKWebView {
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

