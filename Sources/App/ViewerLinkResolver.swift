import Foundation
import UniformTypeIdentifiers

struct ViewerLinkFileState: Equatable {
    var exists: Bool
    var isDirectory: Bool
    var isExecutable: Bool = false
}

enum ViewerLinkAction: Equatable {
    case scrollToFragment(String)
    case openMarkdown(URL, fragment: String?)
    case openLocalFile(URL)
    case revealInFinder(URL)
    case missingFile(URL)
    case openExternal(URL)
    case blocked
}

enum ViewerLinkResolver {
    static func resolve(
        url: URL,
        documentURL: URL,
        fileState: (URL) -> ViewerLinkFileState
    ) -> ViewerLinkAction {
        guard let scheme = url.scheme?.lowercased() else {
            return .blocked
        }

        if scheme == "http" || scheme == "https" || scheme == "mailto" {
            return .openExternal(url)
        }
        if scheme == "file" {
            return resolveLocalURL(url: url, documentURL: documentURL, fileState: fileState)
        }
        guard scheme == PageSchemeHandler.scheme, url.host == "viewer" else {
            return .blocked
        }
        return resolveLocalURL(url: url, documentURL: documentURL, fileState: fileState)
    }

    static func fileState(for url: URL) -> ViewerLinkFileState {
        var isDirectory = ObjCBool(false)
        let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
        let isExecutable = FileManager.default.isExecutableFile(atPath: url.path)
        return ViewerLinkFileState(exists: exists, isDirectory: isDirectory.boolValue, isExecutable: isExecutable)
    }

    static func normalizedFileURL(_ url: URL) -> URL {
        let resolvedURL = url.standardizedFileURL.resolvingSymlinksInPath()
        return URL(fileURLWithPath: resolvedURL.path.precomposedStringWithCanonicalMapping)
    }

    static func isMarkdownURL(_ url: URL) -> Bool {
        ["md", "markdown"].contains(url.pathExtension.lowercased())
    }

    private static func resolveLocalURL(
        url: URL,
        documentURL: URL,
        fileState: (URL) -> ViewerLinkFileState
    ) -> ViewerLinkAction {
        let fragment = normalizedFragment(url.fragment(percentEncoded: false))
        let candidate = normalizedFileURL(URL(fileURLWithPath: url.path))
        if candidate == normalizedFileURL(documentURL), let fragment {
            return .scrollToFragment(fragment)
        }

        let state = fileState(candidate)
        guard state.exists else {
            return .missingFile(candidate)
        }
        // 마크다운은 Remark 안에서만 보여 주므로 실행 비트가 있어도 안전하다.
        if !state.isDirectory, isMarkdownURL(candidate) {
            return .openMarkdown(candidate, fragment: fragment)
        }
        if isPotentiallyExecutable(
            pathExtension: candidate.pathExtension,
            isExecutable: state.isExecutable,
            isDirectory: state.isDirectory
        ) {
            return .revealInFinder(candidate)
        }
        return .openLocalFile(candidate)
    }

    // 뷰어 링크로 프로그램이 실행되면 안 되므로 실행 가능한 파일은 보수적으로 판별한다.
    static func isPotentiallyExecutable(pathExtension: String, isExecutable: Bool, isDirectory: Bool) -> Bool {
        let lowercased = pathExtension.lowercased()
        let dangerousExtensions: Set<String> = [
            "command", "tool", "sh", "zsh", "bash", "py", "rb", "pl", "terminal",
            "workflow", "pkg", "mpkg", "dmg", "jar", "scpt", "scptd", "applescript",
            "action", "prefpane", "kext", "webloc", "inetloc", "fileloc",
        ]
        if dangerousExtensions.contains(lowercased) {
            return true
        }
        if let type = UTType(filenameExtension: lowercased) {
            let dangerousTypes: [UTType] = [.application, .applicationBundle, .executable, .script, .package]
            if dangerousTypes.contains(where: { type.conforms(to: $0) }) {
                return true
            }
        }
        // macOS의 폴더는 모두 실행 비트를 가지므로 실행 권한은 일반 파일만 위험 신호로 본다.
        return isExecutable && !isDirectory
    }

    private static func normalizedFragment(_ fragment: String?) -> String? {
        guard let fragment else {
            return nil
        }
        let normalized = fragment.precomposedStringWithCanonicalMapping
        return normalized.isEmpty ? nil : normalized
    }
}
