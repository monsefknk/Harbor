import AppKit
import HarborKit
import SwiftUI

/// `Harbor -snapshot <folder>` renders the README images from sample data and exits.
@MainActor
enum Snapshots {
    static func render(to folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let home = "/Users/you"
        func r(_ pid: Int32, _ name: String, _ args: [String], _ cwd: String?, _ ports: [(UInt16, Bool)]) -> ProcessInfoRecord {
            ProcessInfoRecord(pid: pid, name: name, arguments: args, cwd: cwd, sockets: ports.map { Socket(port: $0.0, exposed: $0.1) })
        }
        let records = [
            r(48211, "node", ["/opt/homebrew/bin/node", "\(home)/code/storefront/node_modules/.bin/vite", "--port", "5173"], "\(home)/code/storefront", [(5173, false)]),
            r(48390, "node", ["/opt/homebrew/bin/node", "\(home)/code/storefront/node_modules/.bin/storybook", "dev", "-p", "6006"], "\(home)/code/storefront", [(6006, false)]),
            r(50112, "ruby", ["puma 6.4.2 (tcp://0.0.0.0:3000) [billing]"], "\(home)/code/billing", [(3000, true)]),
            r(50877, "Python", ["/usr/bin/python3", "-m", "http.server", "8000"], "\(home)/Desktop/slides", [(8000, true)]),
            r(1203, "postgres", ["/opt/homebrew/opt/postgresql@16/bin/postgres", "-D", "/opt/homebrew/var/postgresql@16"], "/opt/homebrew/var/postgresql@16", [(5432, false)]),
            r(1188, "redis-server", ["/opt/homebrew/opt/redis/bin/redis-server", "127.0.0.1:6379"], "/", [(6379, false)]),
        ]
        let servers = Harbor.servers(records, showAll: false, home: home)
        let shots: [(String, AnyView)] = [
            ("servers", AnyView(MenuView(servers: servers, stopping: [50877], showAll: .constant(false), opensAtLogin: .constant(true)))),
            ("empty", AnyView(MenuView(servers: [], showAll: .constant(false), opensAtLogin: .constant(true)))),
        ]
        for (name, view) in shots {
            for dark in [false, true] {
                let v = view.background(dark ? Color(white: 0.16) : Color(white: 0.96)).clipShape(RoundedRectangle(cornerRadius: 12))
                write(v, dark: dark, to: folder.appending(path: "\(name)-\(dark ? "dark" : "light").png"))
            }
        }
    }

    /// Draws through a real off-screen window: ImageRenderer dims text in an agent app that is never active.
    private static func write(_ view: some View, dark: Bool, to url: URL) {
        let host = NSHostingView(rootView: view)
        host.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        let size = host.fittingSize
        host.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.backgroundColor = .clear
        window.isOpaque = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = size
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}
