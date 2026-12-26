import AppKit

// 본문 WKWebView가 투명 제목 막대 아래까지 깔려 마우스를 가져가므로,
// 제목 막대 영역에 이 뷰를 덮어 창 끌기와 더블클릭 동작을 되살린다.
final class TitlebarDragView: NSView {
    override var mouseDownCanMoveWindow: Bool { true }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        if event.clickCount == 2 {
            switch UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") {
            case "Minimize":
                window.performMiniaturize(nil)
            case "None":
                break
            default:
                window.performZoom(nil)
            }
            return
        }
        window.performDrag(with: event)
    }

    static func install(over contentView: NSView, in window: NSWindow) {
        guard let layoutGuide = window.contentLayoutGuide as? NSLayoutGuide else { return }
        let dragView = TitlebarDragView()
        dragView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(dragView)
        NSLayoutConstraint.activate([
            dragView.topAnchor.constraint(equalTo: contentView.topAnchor),
            dragView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            dragView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            dragView.bottomAnchor.constraint(equalTo: layoutGuide.topAnchor),
        ])
    }
}
