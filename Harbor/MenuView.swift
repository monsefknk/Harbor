import AppKit
import HarborKit
import SwiftUI

struct MenuActions {
    var open: (Server) -> Void = { _ in }
    var copy: (Server) -> Void = { _ in }
    var reveal: (Server) -> Void = { _ in }
    var stop: (Server) -> Void = { _ in }
}

struct MenuView: View {
    var servers: [Server]
    var stopping: Set<Int32> = []
    var showAll: Binding<Bool>
    var opensAtLogin: Binding<Bool>
    var actions = MenuActions()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Listening on this Mac").font(.headline)
                Spacer()
                Text(servers.isEmpty ? "" : "\(servers.count)").font(.headline.monospacedDigit()).foregroundStyle(.secondary)
            }
            .padding(14)
            Divider()
            if servers.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "ferry").font(.system(size: 28)).foregroundStyle(.secondary)
                    Text("Nothing's docked").font(.callout.weight(.medium))
                    Text("Start a dev server and it shows up here.").font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 24)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(servers) { s in
                            ServerRow(server: s, stopping: stopping.contains(s.pid), actions: actions)
                            if s.id != servers.last?.id { Divider().padding(.leading, 14) }
                        }
                    }
                }
                .frame(height: servers.count > 6 ? 440 : nil)
                .fixedSize(horizontal: false, vertical: servers.count <= 6)
            }
            Divider()
            HStack {
                Toggle("Show all", isOn: showAll).help("Include ports opened by macOS and other apps")
                Toggle("Open at login", isOn: opensAtLogin)
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
            .toggleStyle(.checkbox).font(.caption)
            .padding(.horizontal, 14).padding(.vertical, 10)
        }
        .frame(width: 400)
    }
}

struct ServerRow: View {
    var server: Server
    var stopping: Bool
    var actions: MenuActions
    @State private var hovering = false

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                ForEach(server.ports.prefix(3), id: \.self) { p in
                    Text(":\(String(p))").font(.system(.title3, design: .monospaced).weight(.semibold))
                }
                if server.ports.count > 3 {
                    Text("+\(server.ports.count - 3) more").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .frame(width: 78, alignment: .leading)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(server.project ?? server.process).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                        .layoutPriority(1)
                    if server.kind != .other {
                        Text(server.kind.rawValue)
                            .font(.caption2.weight(.semibold))
                            .lineLimit(1).fixedSize()
                            .padding(.horizontal, 6).padding(.vertical, 1)
                            .background(Color.accentColor.opacity(0.15), in: Capsule())
                            .foregroundStyle(Color.accentColor)
                    }
                    if server.exposed {
                        Image(systemName: "wifi.exclamationmark")
                            .font(.caption).foregroundStyle(.orange)
                            .help("Listening on all interfaces: other devices on this network can connect.")
                    }
                }
                Text(server.command).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.tail)
                    .help(server.command)
                Text("pid \(String(server.pid))" + (stopping ? " · stopping…" : "")).font(.caption2).foregroundStyle(.tertiary)
            }
            Spacer(minLength: 4)
            HStack(spacing: 2) {
                iconButton("safari", "Open http://localhost:\(server.ports.first.map(String.init) ?? "")") { actions.open(server) }
                iconButton("doc.on.doc", "Copy URL") { actions.copy(server) }
                if server.cwd != nil { iconButton("folder", "Show folder in Finder") { actions.reveal(server) } }
                iconButton(stopping ? "xmark.octagon.fill" : "stop.circle", stopping ? "Force stop (SIGKILL)" : "Stop (SIGTERM)",
                           tint: stopping ? .red : .secondary) { actions.stop(server) }
            }
            .opacity(hovering || stopping ? 1 : 0.55)
        }
        .padding(.horizontal, 14).padding(.vertical, 9)
        .background(hovering ? Color.primary.opacity(0.05) : .clear)
        .onHover { hovering = $0 }
    }

    private func iconButton(_ symbol: String, _ help: String, tint: Color = .secondary, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: 24, height: 24).contentShape(Rectangle())
        }
        .buttonStyle(.plain).foregroundStyle(tint).help(help)
    }
}
