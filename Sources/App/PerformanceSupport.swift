import AppKit
import OSLog
import WebKit

enum PerformanceLog {
    private static let log = OSLog(subsystem: "app.remark.Remark", category: "performance")

    static func emit(_ message: String) {
        FileHandle.standardOutput.write(Data((message + "\n").utf8))
        os_log("%{public}@", log: log, type: .info, message)
    }
}

enum ProcessStartClock {
    static let processStartDate: Date = kernelProcessStartDate() ?? Date()

    static func millisecondsSinceProcessStart() -> Int {
        let milliseconds = Date().timeIntervalSince(processStartDate) * 1000
        return Int(max(0, milliseconds).rounded())
    }

    private static func kernelProcessStartDate() -> Date? {
        var mib = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.size
        let result = sysctl(&mib, UInt32(mib.count), &info, &size, nil, 0)
        guard result == 0 else {
            return nil
        }

        let startTime = info.kp_proc.p_starttime
        let seconds = TimeInterval(startTime.tv_sec) + TimeInterval(startTime.tv_usec) / 1_000_000
        return Date(timeIntervalSince1970: seconds)
    }
}

final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var delegate: (any WKScriptMessageHandler)?

    init(delegate: any WKScriptMessageHandler) {
        self.delegate = delegate
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        delegate?.userContentController(userContentController, didReceive: message)
    }
}

final class DocumentDataCache: @unchecked Sendable {
    private let lock = NSLock()
    private var data: Data?

    func seed(_ newData: Data) {
        lock.lock()
        if data == nil {
            data = newData
        }
        lock.unlock()
    }

    func replaceIfChanged(_ newData: Data) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard data != newData else {
            return false
        }
        data = newData
        return true
    }
}

struct RenderedDocument: Sendable {
    let data: Data
    let bodyHTML: String
    let frontMatterHTML: String?
    let completeHTML: String
}
