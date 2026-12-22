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


    func testFrontMatterIsSeparatedBeforeBody() {
        let html = MarkdownRenderer.renderHTML(from: "---\ntitle: 예제\n---\n# 제목")
        XCTAssertTrue(html.contains("class=\"front-matter\""))
        XCTAssertTrue(html.contains("<th scope=\"row\">title</th>"))
        XCTAssertTrue(html.contains("<td>예제</td>"))
        XCTAssertTrue(html.contains("<h1"))
        XCTAssertFalse(html.contains("<hr"))

        guard let frontMatterRange = html.range(of: "class=\"front-matter\""),
              let headingRange = html.range(of: "<h1") else {
            XCTFail("front matter와 제목이 모두 있어야 합니다.")
            return
        }
        XCTAssertLessThan(frontMatterRange.lowerBound, headingRange.lowerBound)
    }

    func testFrontMatterKeepsOriginalSourceLines() {
        let html = MarkdownRenderer.renderHTML(from: "---\ntitle: 예제\n---\n# 제목")
        XCTAssertTrue(html.contains("data-sourcepos=\"4:"))
    }

    func testFrontMatterValuesAreEscaped() {
        let html = MarkdownRenderer.renderHTML(from: "---\ntitle: <script>alert(\"x\")</script>\n---\n본문")
        XCTAssertTrue(html.contains("&lt;script&gt;alert(&quot;x&quot;)&lt;/script&gt;"))
        XCTAssertFalse(html.contains("<script>alert"))
    }

    func testFrontMatterCanEndWithDots() {
        let html = MarkdownRenderer.renderHTML(from: "---\ntitle: 예제\n...\n# 제목")
        XCTAssertTrue(html.contains("class=\"front-matter\""))
        XCTAssertTrue(html.contains("<h1"))
    }
}
