import AppKit

// A connection is created only by the file picker. Imported layouts never grant write access.
@MainActor final class MarkdownSync {
    enum Decision: Equatable { case idle, read, write, conflict }
    nonisolated static func decide(base:String, local:String, disk:String) -> Decision {
        if local == disk { return .idle }
        if local == base { return .read }
        if disk == base { return .write }
        return .conflict
    }

    private let file:URL
    private var base:String
    private var timer:Timer?
    private var running = false
    var current: (() -> String?)?
    var received: ((String) -> Void)?
    var failed: (() -> Void)?
    init(file:URL,text:String) {
        self.file = file
        base = text
    }

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval:4,repeats:true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self else { timer.invalidate(); return }
                self.poll()
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func poll() {
        guard timer != nil, !running else { return }
        guard let local = current?() else { stop(); failed?(); return }
        running = true
        let file = file, original = base
        Task {
            let value = await Task.detached(priority:.utility) { () -> String? in
                let coordinator = NSFileCoordinator()
                var error:NSError?
                var result:String?
                coordinator.coordinate(writingItemAt:file,options:[],error:&error) { url in
                    guard let properties = try? url.resourceValues(forKeys:[.fileSizeKey,.isRegularFileKey,.isSymbolicLinkKey]),
                          properties.isRegularFile == true, properties.isSymbolicLink != true,
                          (properties.fileSize ?? Int.max) <= 2_000_000,
                          let disk = try? String(contentsOf:url,encoding:.utf8) else { return }
                    switch MarkdownSync.decide(base:original,local:local,disk:disk) {
                    case .idle,.read: result = disk
                    case .write:
                        guard local.utf8.count <= 2_000_000 else { return }
                        do { try local.write(to:url,atomically:true,encoding:.utf8); result = local }
                        catch { return }
                    case .conflict: return
                    }
                }
                return error == nil ? result : nil
            }.value
            running = false
            guard timer != nil else { return }
            guard let value else { stop(); failed?(); return }
            if value != local {
                guard current?() == local else { stop(); failed?(); return }
                received?(value)
            }
            base = value
        }
    }
}
