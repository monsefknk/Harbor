import AppKit
import HarborKit
import Observation
import ServiceManagement

@MainActor @Observable
final class Store {
    private(set) var servers: [Server] = []
    private(set) var devCount = 0
    private(set) var stopping: Set<Int32> = []
    private var timer: Timer?

    var showAll = UserDefaults.standard.bool(forKey: "showAll") {
        didSet { UserDefaults.standard.set(showAll, forKey: "showAll"); refresh() }
    }

    /// While the menu is open, refresh every 2 s; otherwise every 15 s, just for the count.
    var isOpen = false {
        didSet { if isOpen != oldValue { refresh(); schedule() } }
    }

    init(live: Bool = true) {
        guard live else { return }
        refresh()
        schedule()
    }

    private func schedule() {
        timer?.invalidate()
        let interval: TimeInterval = isOpen ? 2 : 15
        let t = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        t.tolerance = interval / 4
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func refresh() {
        let records = Scanner.scan()
        let all = Harbor.servers(records, showAll: true)
        let next = showAll ? all : all.filter(\.isDev)
        if next != servers { servers = next }
        devCount = all.filter(\.isDev).count
        stopping = stopping.filter { kill($0, 0) == 0 }
    }

    // MARK: Actions

    func open(_ s: Server) { if let url = s.url { NSWorkspace.shared.open(url) } }

    func copy(_ s: Server) {
        guard let url = s.url else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
    }

    func reveal(_ s: Server) {
        guard let cwd = s.cwd else { return }
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: cwd)
    }

    /// First click asks politely (SIGTERM, so databases shut down cleanly); if it's still running, the
    /// next click forces it (SIGKILL).
    func stop(_ s: Server) {
        let force = stopping.contains(s.pid)
        kill(s.pid, force ? SIGKILL : SIGTERM)
        stopping.insert(s.pid)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.refresh() }
    }

    var opensAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do { newValue ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister() }
            catch { NSLog("Harbor: login item: \(error)") }
        }
    }
}
