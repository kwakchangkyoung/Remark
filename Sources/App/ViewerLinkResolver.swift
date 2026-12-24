import Foundation

struct ViewerLinkFileState: Equatable {
    var exists: Bool
    var isDirectory: Bool
}

enum ViewerLinkAction: Equatable {
    case scrollToFragment(String)
    case openMarkdown(URL, fragment: String?)
    case openLocalFile(URL)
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
        return ViewerLinkFileState(exists: exists, isDirectory: isDirectory.boolValue)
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
        if !state.isDirectory, isMarkdownURL(candidate) {
            return .openMarkdown(candidate, fragment: fragment)
        }
        return .openLocalFile(candidate)
    }

    private static func normalizedFragment(_ fragment: String?) -> String? {
        guard let fragment else {
            return nil
        }
        let normalized = fragment.precomposedStringWithCanonicalMapping
        return normalized.isEmpty ? nil : normalized
    }
}
