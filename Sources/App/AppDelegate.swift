import AppKit
import Sparkle
import UniformTypeIdentifiers

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var windowControllers: [ViewerWindowController] = []
    private lazy var updaterController = SPUStandardUpdaterController(
        startingUpdater: false,
        updaterDelegate: nil,
        userDriverDelegate: nil
    )
    private var didStartUpdater = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        applyDebugAppearance()
        installMainMenu()

        let markdownPaths = Self.markdownPathArguments()
        for argument in markdownPaths {
            openMarkdownFile(at: URL(fileURLWithPath: argument))
        }
        if markdownPaths.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(500)) { [weak self] in
                guard let self, self.windowControllers.isEmpty else {
                    return
                }
                self.startUpdaterIfNeeded()
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(1)) {
            DefaultAppSupport.askOnceIfNeeded()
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

    func openMarkdownFile(at url: URL, fragment: String? = nil) {
        let normalizedURL = Self.normalizedFileURL(url)
        if let existingController = windowControllers.first(where: { $0.documentURL == normalizedURL }) {
            existingController.window?.makeKeyAndOrderFront(nil)
            if let fragment {
                existingController.scrollToHeadingFragment(fragment)
            }
            return
        }

        let controller = makeController(for: normalizedURL, initialFragment: fragment)
        windowControllers.append(controller)
        controller.showWindow(nil)
        NSApp.activate()
    }

    private func makeController(for url: URL, initialFragment: String? = nil) -> ViewerWindowController {
        let controller = ViewerWindowController(documentURL: url, initialFragment: initialFragment) { [weak self] markdownURL, fragment in
            self?.openMarkdownFile(at: markdownURL, fragment: fragment)
        }
        controller.onClose = { [weak self, weak controller] in
            guard let self, let controller else {
                return
            }
            self.windowControllers.removeAll { $0 === controller }
        }
        controller.onFirstPaint = { [weak self] in
            self?.startUpdaterIfNeeded()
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
            withTitle: "Remark에 관하여",
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        let updateItem = NSMenuItem(
            title: "업데이트 확인…",
            action: #selector(checkForUpdates(_:)),
            keyEquivalent: ""
        )
        updateItem.target = self
        applicationMenu.addItem(updateItem)
        let defaultAppItem = NSMenuItem(
            title: "Remark를 .md 기본 앱으로 설정",
            action: #selector(setAsDefaultMarkdownApp(_:)),
            keyEquivalent: ""
        )
        defaultAppItem.target = self
        applicationMenu.addItem(defaultAppItem)
        applicationMenu.addItem(NSMenuItem.separator())
        applicationMenu.addItem(
            withTitle: "Remark 종료",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )

        func addActionItem(
            to menu: NSMenu,
            title: String,
            action: Selector,
            keyEquivalent: String,
            modifiers: NSEvent.ModifierFlags = [.command]
        ) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: keyEquivalent)
            item.keyEquivalentModifierMask = modifiers
            item.target = self
            menu.addItem(item)
        }

        let fileMenu = addSubmenu(title: "파일")
        addActionItem(to: fileMenu, title: "열기…", action: #selector(openDocument(_:)), keyEquivalent: "o")
        fileMenu.addItem(NSMenuItem.separator())
        fileMenu.addItem(
            withTitle: "윈도우 닫기",
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w"
        )

        let editMenu = addSubmenu(title: "편집")
        addActionItem(to: editMenu, title: "검색…", action: #selector(findInDocument(_:)), keyEquivalent: "f")
        addActionItem(to: editMenu, title: "다음 일치", action: #selector(findNext(_:)), keyEquivalent: "g")
        let previousFind = NSMenuItem(title: "이전 일치", action: #selector(findPrevious(_:)), keyEquivalent: "g")
        previousFind.keyEquivalentModifierMask = [.command, .shift]
        previousFind.target = self
        editMenu.addItem(previousFind)

        let viewMenu = addSubmenu(title: "보기")
        addActionItem(
            to: viewMenu,
            title: "목차 토글",
            action: #selector(toggleTableOfContents(_:)),
            keyEquivalent: "s",
            modifiers: [.command, .control]
        )
        viewMenu.addItem(NSMenuItem.separator())
        let downArrow = String(UnicodeScalar(0xF701)!)
        let upArrow = String(UnicodeScalar(0xF700)!)
        addActionItem(
            to: viewMenu,
            title: "다음 변경",
            action: #selector(nextChange(_:)),
            keyEquivalent: downArrow,
            modifiers: [.command, .option]
        )
        addActionItem(
            to: viewMenu,
            title: "이전 변경",
            action: #selector(previousChange(_:)),
            keyEquivalent: upArrow,
            modifiers: [.command, .option]
        )
        addActionItem(to: viewMenu, title: "변경 확인", action: #selector(confirmChanges(_:)), keyEquivalent: "\r")
        viewMenu.addItem(NSMenuItem.separator())
        addActionItem(to: viewMenu, title: "확대", action: #selector(zoomIn(_:)), keyEquivalent: "+")
        addActionItem(to: viewMenu, title: "축소", action: #selector(zoomOut(_:)), keyEquivalent: "-")
        addActionItem(to: viewMenu, title: "기본 크기", action: #selector(resetZoom(_:)), keyEquivalent: "0")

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

    private func activeViewerController() -> ViewerWindowController? {
        windowControllers.first { $0.window?.isKeyWindow == true } ?? windowControllers.first
    }

    private func startUpdaterIfNeeded() {
        guard !didStartUpdater else {
            return
        }
        didStartUpdater = true
        updaterController.startUpdater()
        if ProcessInfo.processInfo.environment["REMARK_UPDATE_CHECK_ON_LAUNCH"] != nil {
            updaterController.updater.checkForUpdatesInBackground()
        }
    }

    @objc private func setAsDefaultMarkdownApp(_ sender: Any?) {
        DefaultAppSupport.setAsDefault(showSuccess: true)
    }

    @objc private func checkForUpdates(_ sender: Any?) {
        startUpdaterIfNeeded()
        updaterController.checkForUpdates(sender)
    }

    @objc private func findInDocument(_ sender: Any?) {
        activeViewerController()?.openSearch()
    }

    @objc private func findNext(_ sender: Any?) {
        activeViewerController()?.moveSearchMatch(forward: true)
    }

    @objc private func findPrevious(_ sender: Any?) {
        activeViewerController()?.moveSearchMatch(forward: false)
    }

    @objc private func toggleTableOfContents(_ sender: Any?) {
        activeViewerController()?.toggleTableOfContents()
    }

    @objc private func nextChange(_ sender: Any?) {
        activeViewerController()?.moveChange(forward: true)
    }

    @objc private func previousChange(_ sender: Any?) {
        activeViewerController()?.moveChange(forward: false)
    }

    @objc private func confirmChanges(_ sender: Any?) {
        activeViewerController()?.confirmChanges()
    }

    @objc private func zoomIn(_ sender: Any?) {
        activeViewerController()?.zoomIn()
    }

    @objc private func zoomOut(_ sender: Any?) {
        activeViewerController()?.zoomOut()
    }

    @objc private func resetZoom(_ sender: Any?) {
        activeViewerController()?.resetZoom()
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
