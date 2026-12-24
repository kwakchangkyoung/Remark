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

    func testApplicationBundleIsRevealedNotOpened() {
        let appPath = existing("evil.app")
        let action = resolve(
            remarkURL(path: "\(basePath)/evil.app"),
            directories: [appPath]
        )
        XCTAssertEqual(action, .revealInFinder(localURL("evil.app")))
    }

    func testFileSchemeApplicationLinkIsRevealed() {
        let appURL = URL(fileURLWithPath: "/System/Applications/Calculator.app")
        let action = ViewerLinkResolver.resolve(url: appURL, documentURL: documentURL) { candidate in
            ViewerLinkFileState(exists: true, isDirectory: true, isExecutable: false)
        }
        XCTAssertEqual(action, .revealInFinder(appURL))
    }

    func testExecutableBitFileIsRevealed() {
        let action = ViewerLinkResolver.resolve(
            url: remarkURL(path: "\(basePath)/run"),
            documentURL: documentURL
        ) { candidate in
            ViewerLinkFileState(exists: true, isDirectory: false, isExecutable: true)
        }
        XCTAssertEqual(action, .revealInFinder(localURL("run")))
    }

    func testScriptAndInstallerExtensionsAreRevealed() {
        for name in ["run.command", "run.sh", "run.tool", "installer.pkg", "disk.dmg", "app.jar", "auto.workflow", "script.scpt", "script.scptd", "link.webloc"] {
            let action = ViewerLinkResolver.resolve(
                url: remarkURL(path: "\(basePath)/\(name)"),
                documentURL: documentURL
            ) { candidate in
                ViewerLinkFileState(exists: true, isDirectory: false, isExecutable: false)
            }
            XCTAssertEqual(action, .revealInFinder(localURL(name)), "\(name)은 Finder 선택이어야 합니다")
        }
    }

    func testPlainFilesStillOpenInDefaultApp() {
        for name in ["docs/guide.pdf", "img.png", "01_DB_ERD/erd.mwb", "memo.txt"] {
            let action = ViewerLinkResolver.resolve(
                url: remarkURL(path: "\(basePath)/\(name)"),
                documentURL: documentURL
            ) { candidate in
                ViewerLinkFileState(exists: true, isDirectory: false, isExecutable: false)
            }
            XCTAssertEqual(action, .openLocalFile(localURL(name)), "\(name)은 기본 앱으로 열려야 합니다")
        }
    }

    func testPlainDirectoryStillOpensInFinder() {
        let action = ViewerLinkResolver.resolve(
            url: remarkURL(path: "\(basePath)/01_DB_ERD"),
            documentURL: documentURL
        ) { candidate in
            ViewerLinkFileState(exists: true, isDirectory: true, isExecutable: false)
        }
        XCTAssertEqual(action, .openLocalFile(localURL("01_DB_ERD")))
    }

    func testMarkdownWithExecutableBitOpensInViewer() {
        let action = ViewerLinkResolver.resolve(
            url: remarkURL(path: "\(basePath)/README.MD"),
            documentURL: documentURL
        ) { candidate in
            ViewerLinkFileState(exists: true, isDirectory: false, isExecutable: true)
        }
        XCTAssertEqual(action, .openMarkdown(localURL("README.MD"), fragment: nil))
    }

    func testSymlinkToApplicationIsRevealed() throws {
        let target = URL(fileURLWithPath: "/System/Applications/Calculator.app")
        guard FileManager.default.fileExists(atPath: target.path) else {
            throw XCTSkip("Calculator.app이 없는 시스템입니다")
        }
        let tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("remark-linktest-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDirectory) }
        let symlinkURL = tempDirectory.appendingPathComponent("calc-link")
        try FileManager.default.createSymbolicLink(at: symlinkURL, withDestinationURL: target)

        var components = URLComponents()
        components.scheme = "remark"
        components.host = "viewer"
        components.path = symlinkURL.path
        let action = ViewerLinkResolver.resolve(url: try XCTUnwrap(components.url), documentURL: documentURL) { candidate in
            ViewerLinkResolver.fileState(for: candidate)
        }
        XCTAssertEqual(action, .revealInFinder(ViewerLinkResolver.normalizedFileURL(target)))
    }

    func testRealFilesystemStateDistinguishesFoldersAndExecutables() throws {
        let tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("remark-fs-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDirectory) }

        let plainFolder = tempDirectory.appendingPathComponent("plain-folder")
        let appBundle = tempDirectory.appendingPathComponent("Foo.app")
        try FileManager.default.createDirectory(at: plainFolder, withIntermediateDirectories: false)
        try FileManager.default.createDirectory(at: appBundle, withIntermediateDirectories: false)

        let executableFile = tempDirectory.appendingPathComponent("run.sh")
        try "#!/bin/sh\nexit 0\n".write(to: executableFile, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: executableFile.path)

        let note = tempDirectory.appendingPathComponent("note.md")
        try "# note\n".write(to: note, atomically: true, encoding: .utf8)

        XCTAssertTrue(ViewerLinkResolver.fileState(for: plainFolder).isExecutable, "폴더도 실행 비트를 가진다는 전제 확인")

        func action(for url: URL) -> ViewerLinkAction {
            var components = URLComponents()
            components.scheme = "remark"
            components.host = "viewer"
            components.path = url.path
            return ViewerLinkResolver.resolve(url: components.url!, documentURL: documentURL) { candidate in
                ViewerLinkResolver.fileState(for: candidate)
            }
        }

        func normalized(_ url: URL) -> URL {
            ViewerLinkResolver.normalizedFileURL(url)
        }
        XCTAssertEqual(action(for: plainFolder), .openLocalFile(normalized(plainFolder)), "일반 폴더는 Finder로 열어야 합니다")
        XCTAssertEqual(action(for: executableFile), .revealInFinder(normalized(executableFile)), "실행 스크립트는 Finder 선택이어야 합니다")
        XCTAssertEqual(action(for: appBundle), .revealInFinder(normalized(appBundle)), "앱 번들은 Finder 선택이어야 합니다")
        XCTAssertEqual(action(for: note), .openMarkdown(normalized(note), fragment: nil), "md는 Remark로 열어야 합니다")
    }
}
