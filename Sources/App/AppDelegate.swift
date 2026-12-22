import AppKit
import UniformTypeIdentifiers

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var windowControllers: [ViewerWindowController] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        applyDebugAppearance()
        installMainMenu()

        for argument in Self.markdownPathArguments() {
            openMarkdownFile(at: URL(fileURLWithPath: argument))
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.isFileURL && isMarkdownFile(url) {
            openMarkdownFile(at: url)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }

    func openMarkdownFile(at url: URL) {
        let normalizedURL = Self.normalizedFileURL(url)
        if let existingController = windowControllers.first(where: { $0.documentURL == normalizedURL }) {
            existingController.window?.makeKeyAndOrderFront(nil)
            return
        }

        let controller = makeController(for: normalizedURL)
        windowControllers.append(controller)
        controller.showWindow(nil)
        NSApp.activate()
    }

    private func makeController(for url: URL) -> ViewerWindowController {
        let controller = ViewerWindowController(documentURL: url) { [weak self] markdownURL in
            self?.openMarkdownFile(at: markdownURL)
        }
        controller.onClose = { [weak self, weak controller] in
            guard let self, let controller else {
                return
            }
            self.windowControllers.removeAll { $0 === controller }
        }
        return controller
    }

    private func installMainMenu() {
        let mainMenu = NSMenu()

        func addSubmenu(title: String) -> NSMenu {
            let item = NSMenuItem()
            mainMenu.addItem(item)
            let menu = NSMenu(title: title)
            item.submenu = menu
            return menu
        }

        let applicationMenu = addSubmenu(title: "Remark")
        applicationMenu.addItem(
            withTitle: "Remark 정보",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        applicationMenu.addItem(NSMenuItem.separator())
        applicationMenu.addItem(
            withTitle: "Remark 종료",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )

        let fileMenu = addSubmenu(title: "파일")
        let openItem = NSMenuItem(title: "열기…", action: #selector(openDocument(_:)), keyEquivalent: "o")
        openItem.target = self
        fileMenu.addItem(openItem)
        fileMenu.addItem(NSMenuItem.separator())
        fileMenu.addItem(
            withTitle: "윈도우 닫기",
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w"
        )

        let windowMenu = addSubmenu(title: "윈도우")
        windowMenu.addItem(
            withTitle: "윈도우 축소",
            action: #selector(NSWindow.performMiniaturize(_:)),
            keyEquivalent: "m"
        )
        windowMenu.addItem(
            withTitle: "확대/축소",
            action: #selector(NSWindow.performZoom(_:)),
            keyEquivalent: ""
        )
        NSApp.windowsMenu = windowMenu
        NSApp.mainMenu = mainMenu
    }

    @objc private func openDocument(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        if let markdownType = UTType(filenameExtension: "md") {
            panel.allowedContentTypes = [markdownType]
        }

        panel.begin { [weak self] response in
            guard response == .OK else {
                return
            }
            for url in panel.urls {
                self?.openMarkdownFile(at: url)
            }
        }
    }

    func applyDebugAppearance() {
        var style: String?
        let arguments = Array(CommandLine.arguments.dropFirst())
        if let flagIndex = arguments.firstIndex(of: "-AppleInterfaceStyle"), flagIndex + 1 < arguments.count {
            style = arguments[flagIndex + 1]
        }

        switch style?.lowercased() {
        case "dark":
            NSApp.appearance = NSAppearance(named: .darkAqua)
        case "light", "aqua":
            NSApp.appearance = NSAppearance(named: .aqua)
        default:
            break
        }
    }

    nonisolated static func markdownPathArguments() -> [String] {
        var paths: [String] = []
        var skipNextValue = false

        for argument in CommandLine.arguments.dropFirst() {
            if skipNextValue {
                skipNextValue = false
                continue
            }
            if argument == "-AppleInterfaceStyle" {
                skipNextValue = true
                continue
            }
            if !argument.hasPrefix("-") {
                paths.append(argument)
            }
        }
        return paths
    }

    private func isMarkdownFile(_ url: URL) -> Bool {
        ["md", "markdown"].contains(url.pathExtension.lowercased())
    }

    private static func normalizedFileURL(_ url: URL) -> URL {
        let resolvedURL = url.standardizedFileURL.resolvingSymlinksInPath()
        let normalizedPath = resolvedURL.path.precomposedStringWithCanonicalMapping
        return URL(fileURLWithPath: normalizedPath)
    }
}
