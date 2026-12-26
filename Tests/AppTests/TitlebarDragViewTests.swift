import AppKit
import WebKit
import XCTest
@testable import App

@MainActor
final class TitlebarDragViewTests: XCTestCase {
    func testTitlebarAreaHitsDragViewAndBodyHitsWebView() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 400),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titlebarAppearsTransparent = true
        let webView = WKWebView(frame: .zero)
        window.contentView = webView
        TitlebarDragView.install(over: webView, in: window)
        webView.layoutSubtreeIfNeeded()

        let titlebarHeight = webView.bounds.height - window.contentLayoutRect.height
        XCTAssertGreaterThan(titlebarHeight, 0)

        let titlebarY = webView.isFlipped ? titlebarHeight / 2 : webView.bounds.height - titlebarHeight / 2
        let titlebarPoint = NSPoint(x: 300, y: titlebarY)
        XCTAssertTrue(webView.hitTest(webView.convert(titlebarPoint, to: webView.superview)) is TitlebarDragView)

        let bodyPoint = NSPoint(x: 300, y: webView.bounds.height / 2)
        let bodyHit = webView.hitTest(webView.convert(bodyPoint, to: webView.superview))
        XCTAssertFalse(bodyHit is TitlebarDragView)
        XCTAssertNotNil(bodyHit)
    }
}
