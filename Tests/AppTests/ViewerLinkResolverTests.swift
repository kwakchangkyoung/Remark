import XCTest
@testable import App

final class ViewerLinkResolverTests: XCTestCase {
    private let documentURL = URL(fileURLWithPath: "/private/tmp/remark-link-test/cases/목차.md")
    private let basePath = "/private/tmp/remark-link-test/cases"

    private func remarkURL(path: String, fragment: String? = nil) -> URL {
        var components = URLComponents()
        components.scheme = "remark"
        components.host = "viewer"
        components.path = path
        components.fragment = fragment
        guard let url = components.url else {
            preconditionFailure("테스트 URL을 만들 수 없습니다.")
        }
        return url
    }

    private func localURL(_ relativePath: String) -> URL {
        ViewerLinkResolver.normalizedFileURL(URL(fileURLWithPath: "\(basePath)/\(relativePath)"))
    }

    private func resolve(
        _ url: URL,
        files: Set<String> = [],
        directories: Set<String> = []
    ) -> ViewerLinkAction {
        ViewerLinkResolver.resolve(url: url, documentURL: documentURL) { candidate in
            let path = candidate.path
            return ViewerLinkFileState(
                exists: files.contains(path) || directories.contains(path),
                isDirectory: directories.contains(path)
            )
        }
    }

    private func existing(_ relativePath: String) -> String {
        localURL(relativePath).path
    }

    func testSameFolderMarkdown() {
        let url = remarkURL(path: "\(basePath)/시스템_아키텍처.md")
        let action = resolve(url, files: [existing("시스템_아키텍처.md")])
        XCTAssertEqual(action, .openMarkdown(localURL("시스템_아키텍처.md"), fragment: nil))
    }

    func testSubdirectoryMarkdown() {
        let url = remarkURL(path: "\(basePath)/01_DB_ERD/README.md")
        let action = resolve(url, files: [existing("01_DB_ERD/README.md")])
        XCTAssertEqual(action, .openMarkdown(localURL("01_DB_ERD/README.md"), fragment: nil))
    }

    func testDotAndParentPathsAreStandardized() {
        let dotURL = remarkURL(path: "\(basePath)/./05_유지보수/유지보수_가이드.md")
        XCTAssertEqual(
            resolve(dotURL, files: [existing("05_유지보수/유지보수_가이드.md")]),
            .openMarkdown(localURL("05_유지보수/유지보수_가이드.md"), fragment: nil)
        )

        let parentURL = remarkURL(path: "/private/tmp/remark-link-test/다른.md")
        let parentTarget = ViewerLinkResolver.normalizedFileURL(URL(fileURLWithPath: "/private/tmp/remark-link-test/다른.md"))
        XCTAssertEqual(resolve(parentURL, files: [parentTarget.path]), .openMarkdown(parentTarget, fragment: nil))
    }

    func testPercentEncodedSpaceAndUppercaseExtension() {
        guard let encodedURL = URL(string: "remark://viewer\(basePath)/%EA%B0%9C%EB%B0%9C%20%ED%99%98%EA%B2%BD.md") else {
            XCTFail("퍼센트 인코딩 URL을 만들 수 없습니다.")
            return
        }
        XCTAssertEqual(
            resolve(encodedURL, files: [existing("개발 환경.md")]),
            .openMarkdown(localURL("개발 환경.md"), fragment: nil)
        )

        let uppercaseURL = remarkURL(path: "\(basePath)/README.MD")
        XCTAssertEqual(
            resolve(uppercaseURL, files: [existing("README.MD")]),
            .openMarkdown(localURL("README.MD"), fragment: nil)
        )
    }

    func testMarkdownFragmentIsSeparated() {
        let url = remarkURL(path: "\(basePath)/시스템_아키텍처.md", fragment: "네트워크-구성")
        let action = resolve(url, files: [existing("시스템_아키텍처.md")])
        XCTAssertEqual(action, .openMarkdown(localURL("시스템_아키텍처.md"), fragment: "네트워크-구성"))
    }

    func testSameDocumentFragmentScrollsWithoutOpening() {
        let url = remarkURL(path: documentURL.path, fragment: "문서-형식")
        XCTAssertEqual(resolve(url), .scrollToFragment("문서-형식"))
    }

    func testFolderOpensAsLocalFileWithOrWithoutTrailingSlash() {
        let directory = existing("01_DB_ERD")
        for path in ["\(basePath)/01_DB_ERD/", "\(basePath)/01_DB_ERD"] {
            let action = resolve(remarkURL(path: path), directories: [directory])
            XCTAssertEqual(action, .openLocalFile(localURL("01_DB_ERD")))
        }
    }

    func testNonMarkdownLocalFilesOpenExternally() {
        for relativePath in ["01_DB_ERD/erd.mwb", "docs/guide.pdf", "img.png"] {
            let action = resolve(
                remarkURL(path: "\(basePath)/\(relativePath)"),
                files: [existing(relativePath)]
            )
            XCTAssertEqual(action, .openLocalFile(localURL(relativePath)))
        }
    }

    func testMissingFileIsReported() {
        let action = resolve(remarkURL(path: "\(basePath)/없는파일.md"))
        XCTAssertEqual(action, .missingFile(localURL("없는파일.md")))
    }

    func testKoreanNFDPathIsCanonicalizedToNFC() {
        let nfdPath = "\(basePath)/" + "정규화_대상.md".decomposedStringWithCanonicalMapping
        let action = resolve(remarkURL(path: nfdPath), files: [existing("정규화_대상.md")])
        XCTAssertEqual(action, .openMarkdown(localURL("정규화_대상.md"), fragment: nil))
    }

    func testExternalSchemesAndDangerousSchemes() {
        guard let mailto = URL(string: "mailto:remark@example.com"),
              let https = URL(string: "https://example.com"),
              let javascript = URL(string: "javascript:alert(1)") else {
            XCTFail("스킴 테스트 URL을 만들 수 없습니다.")
            return
        }
        XCTAssertEqual(resolve(mailto), .openExternal(mailto))
        XCTAssertEqual(resolve(https), .openExternal(https))
        XCTAssertEqual(resolve(javascript), .blocked)
    }
}
