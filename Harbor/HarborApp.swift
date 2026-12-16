import AppKit
import HarborKit
import SwiftUI

@main
struct HarborApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var store = Store(live: !CommandLine.arguments.contains { ["-snapshot", "-list"].contains($0) })

    var body: some Scene {
        MenuBarExtra {
            MenuView(
                servers: store.servers, stopping: store.stopping,
                showAll: Binding(get: { store.showAll }, set: { store.showAll = $0 }),
                opensAtLogin: Binding(get: { store.opensAtLogin }, set: { store.opensAtLogin = $0 }),
                actions: MenuActions(open: store.open, copy: store.copy, reveal: store.reveal, stop: store.stop)
            )
            .onAppear { store.isOpen = true }
            .onDisappear { store.isOpen = false }
        } label: {
            HStack(spacing: 3) {
                Image(systemName: "ferry")
                if store.devCount > 0 { Text("\(store.devCount)") }
            }
            .accessibilityLabel("\(store.devCount) servers listening")
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "-snapshot"), i + 1 < args.count {
            Snapshots.render(to: URL(filePath: args[i + 1]))
            exit(0)
        }
        // `Harbor -list [-all]` prints the table and exits.
        if args.contains("-list") {
            let t = Date()
            let servers = Harbor.servers(Scanner.scan(), showAll: args.contains("-all"))
            for s in servers {
                let ports = s.ports.map(String.init).joined(separator: ",")
                print("\(ports.padding(toLength: 12, withPad: " ", startingAt: 0)) \(s.kind.rawValue.padding(toLength: 18, withPad: " ", startingAt: 0)) \((s.project ?? "-").padding(toLength: 16, withPad: " ", startingAt: 0)) \(s.exposed ? "LAN " : "    ") \(s.command)")
            }
            print("scanned in \(Int(Date().timeIntervalSince(t) * 1000)) ms")
            exit(0)
        }
    }
}
