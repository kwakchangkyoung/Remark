import Foundation

final class FileWatcher: @unchecked Sendable {
    private let url: URL
    private let queue = DispatchQueue(label: "app.remark.Remark.file-watcher")
    private let onEvent: (URL, Date) -> Void
    private var source: (any DispatchSourceFileSystemObject)?
    private var parentSource: (any DispatchSourceFileSystemObject)?
    private var fileDescriptor: Int32 = -1
    private var watchedDevice: dev_t = 0
    private var watchedInode: ino_t = 0
    private var pendingWorkItem: DispatchWorkItem?
    private var firstEventDate: Date?
    private var reopenDeadline: Date?
    private var isReopenScheduled = false
    private var isCancelled = false

    init(url: URL, onEvent: @escaping (URL, Date) -> Void) {
        self.url = url
        self.onEvent = onEvent
    }

    func start() {
        queue.async {
            self.reopenDeadline = Date().addingTimeInterval(1)
            self.openFile()
            if self.source == nil {
                self.scheduleReopen()
            }
        }
    }

    func cancel() {
        queue.async {
            self.isCancelled = true
            self.pendingWorkItem?.cancel()
            self.closeSource()
            self.parentSource?.cancel()
            self.parentSource = nil
        }
    }

    private func openFile() {
        guard !isCancelled, source == nil else {
            return
        }

        let descriptor = open(url.path, O_EVTONLY)
        guard descriptor >= 0 else {
            return
        }

        var descriptorInfo = stat()
        if fstat(descriptor, &descriptorInfo) == 0 {
            watchedDevice = descriptorInfo.st_dev
            watchedInode = descriptorInfo.st_ino
        }
        fileDescriptor = descriptor
        reopenDeadline = nil
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: [.write, .extend, .attrib, .delete, .rename, .revoke],
            queue: queue
        )
        source.setEventHandler { [weak self] in
            self?.handleSourceEvent()
        }
        source.setCancelHandler { [weak self] in
            close(descriptor)
            guard let self, self.fileDescriptor == descriptor else {
                return
            }
            self.fileDescriptor = -1
        }
        self.source = source
        source.resume()
    }

    private func closeSource() {
        source?.cancel()
        source = nil
    }

    private func handleSourceEvent() {
        guard !isCancelled, let source else {
            return
        }

        let data = source.data
        if data.contains([.delete, .rename, .revoke]) || pathWasReplaced() || !FileManager.default.fileExists(atPath: url.path) {
            noteEvent()
            closeSource()
            reopenDeadline = Date().addingTimeInterval(1)
            scheduleReopen()
            return
        }
        noteEvent()
    }

    private func pathWasReplaced() -> Bool {
        var pathInfo = stat()
        guard stat(url.path, &pathInfo) == 0 else {
            return false
        }
        return pathInfo.st_dev != watchedDevice || pathInfo.st_ino != watchedInode
    }

    private func watchParentDirectory() {
        guard parentSource == nil else {
            return
        }
        let directory = url.deletingLastPathComponent()
        let descriptor = open(directory.path, O_EVTONLY)
        guard descriptor >= 0 else {
            return
        }
        let parent = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: [.write, .rename, .delete],
            queue: queue
        )
        parent.setEventHandler { [weak self] in
            guard let self, FileManager.default.fileExists(atPath: self.url.path) else {
                return
            }
            self.parentSource?.cancel()
            self.parentSource = nil
            self.reopenDeadline = Date().addingTimeInterval(1)
            self.openFile()
            self.noteEvent()
        }
        parent.setCancelHandler {
            close(descriptor)
        }
        parentSource = parent
        parent.resume()
    }

    private func noteEvent() {
        if firstEventDate == nil {
            firstEventDate = Date()
        }
        scheduleNotify()
    }

    private func scheduleNotify() {
        pendingWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            guard let self, !self.isCancelled, let firstEventDate = self.firstEventDate else {
                return
            }
            self.firstEventDate = nil
            self.onEvent(self.url, firstEventDate)
        }
        pendingWorkItem = workItem
        queue.asyncAfter(deadline: .now() + .milliseconds(75), execute: workItem)
    }

    private func scheduleReopen() {
        guard !isReopenScheduled else {
            return
        }
        isReopenScheduled = true
        queue.asyncAfter(deadline: .now() + .milliseconds(30)) { [weak self] in
            guard let self, !self.isCancelled else {
                return
            }
            self.isReopenScheduled = false
            guard self.source == nil, let deadline = self.reopenDeadline else {
                return
            }
            guard Date() < deadline else {
                self.watchParentDirectory()
                return
            }
            self.openFile()
            if self.source == nil {
                self.scheduleReopen()
            }
        }
    }
}
