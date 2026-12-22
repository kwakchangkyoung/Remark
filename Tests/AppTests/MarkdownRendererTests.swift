import XCTest
@testable import App

final class MarkdownRendererTests: XCTestCase {
    func testTable() {
        let html = MarkdownRenderer.renderHTML(from: "| 항목 | 값 |\n|---|---:|\n| 표 | 2 |")
        XCTAssertTrue(html.contains("<table"))
        XCTAssertTrue(html.contains("<th"))
        XCTAssertTrue(html.contains(">항목</th>"))
        XCTAssertTrue(html.contains(">표</td>"))
    }

    func testTaskList() {
        let html = MarkdownRenderer.renderHTML(from: "- [x] 완료\n- [ ] 남음")
        XCTAssertTrue(html.contains("type=\"checkbox\""))
        XCTAssertTrue(html.contains("checked"))
        XCTAssertTrue(html.contains("disabled"))
    }

    func testStrikethrough() {
        let html = MarkdownRenderer.renderHTML(from: "~~지운 글자~~")
        XCTAssertTrue(html.contains("<del>지운 글자</del>"))
    }

    func testAutolink() {
        let html = MarkdownRenderer.renderHTML(from: "https://example.com 문서")
        XCTAssertTrue(html.contains("<a href=\"https://example.com\">https://example.com</a>"))
    }

    func testFootnote() {
        let html = MarkdownRenderer.renderHTML(from: "각주가 있는 문장[^1].\n\n[^1]: 각주 내용")
        XCTAssertTrue(html.contains("footnote-ref"))
        XCTAssertTrue(html.contains("각주 내용"))
    }

    func testTagFilterNeutralizesScript() {
        let html = MarkdownRenderer.renderHTML(from: "<script>alert('x')</script>")
        XCTAssertFalse(html.contains("<script>"))
        XCTAssertTrue(html.contains("&lt;script>"))
    }

    func testSourcePositionIsIncluded() {
        let html = MarkdownRenderer.renderHTML(from: "# 제목\n\n본문")
        XCTAssertTrue(html.contains("data-sourcepos"))
    }
}
