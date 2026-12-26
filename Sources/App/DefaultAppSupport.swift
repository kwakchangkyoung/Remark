import AppKit
import UniformTypeIdentifiers

// .md 파일의 기본 앱을 Remark로 지정한다. macOS 규칙대로 사용자가 동의했을 때만 바꾼다.
@MainActor
enum DefaultAppSupport {
    private static let askedKey = "remark.didAskDefaultMarkdownApp"
    private static let markdownType = UTType("net.daringfireball.markdown") ?? UTType(filenameExtension: "md")!

    static var isDefaultMarkdownApp: Bool {
        guard let handler = NSWorkspace.shared.urlForApplication(toOpen: markdownType) else {
            return false
        }
        return Bundle(url: handler)?.bundleIdentifier == Bundle.main.bundleIdentifier
    }

    // 처음 실행할 때 한 번만 묻는다. 개발·테스트 빌드에서는 묻지 않도록 /Applications에 설치된 경우로 한정한다.
    static func askOnceIfNeeded() {
        let defaults = UserDefaults.standard
        guard Bundle.main.bundleURL.path.hasPrefix("/Applications/"),
              !defaults.bool(forKey: askedKey),
              !isDefaultMarkdownApp else {
            return
        }
        defaults.set(true, forKey: askedKey)

        let alert = NSAlert()
        alert.messageText = "Remark를 .md 파일의 기본 앱으로 사용할까요?"
        alert.informativeText = "Finder에서 .md 파일을 더블클릭하면 Remark로 열립니다. 나중에 Remark 메뉴에서도 설정할 수 있습니다."
        alert.addButton(withTitle: "기본 앱으로 사용")
        alert.addButton(withTitle: "나중에")
        if alert.runModal() == .alertFirstButtonReturn {
            setAsDefault(showSuccess: false)
        }
    }

    static func setAsDefault(showSuccess: Bool) {
        if isDefaultMarkdownApp {
            if showSuccess {
                showMessage("Remark가 이미 .md 파일의 기본 앱입니다.")
            }
            return
        }
        NSWorkspace.shared.setDefaultApplication(at: Bundle.main.bundleURL, toOpen: markdownType) { error in
            Task { @MainActor in
                if let error {
                    showMessage("기본 앱으로 지정하지 못했습니다.", detail: error.localizedDescription)
                } else if showSuccess {
                    showMessage("이제 .md 파일을 Remark로 엽니다.")
                }
            }
        }
    }

    private static func showMessage(_ message: String, detail: String = "") {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = detail
        alert.runModal()
    }
}
