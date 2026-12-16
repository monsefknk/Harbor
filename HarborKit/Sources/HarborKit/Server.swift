import Foundation

/// One listening TCP socket.
public struct Socket: Sendable, Hashable {
    public var port: UInt16
    /// True when bound to a wildcard or LAN address, so other devices on the network can connect.
    public var exposed: Bool

    public init(port: UInt16, exposed: Bool) {
        self.port = port
        self.exposed = exposed
    }
}

/// A process with listening sockets, as read from libproc.
public struct ProcessInfoRecord: Sendable, Equatable {
    public var pid: Int32
    public var name: String
    public var arguments: [String]
    public var cwd: String?
    public var sockets: [Socket]

    public init(pid: Int32, name: String, arguments: [String], cwd: String?, sockets: [Socket]) {
        self.pid = pid
        self.name = name
        self.arguments = arguments
        self.cwd = cwd
        self.sockets = sockets
    }
}

/// What Harbor shows for one process: its ports, what it probably is, and which project it serves.
public struct Server: Sendable, Equatable, Identifiable {
    public var id: Int32 { pid }
    public var pid: Int32
    public var process: String
    public var ports: [UInt16]
    public var exposed: Bool
    public var kind: Kind
    /// The project folder name ("shop" for ~/code/shop), when the process runs inside one.
    public var project: String?
    public var cwd: String?
    public var command: String

    public var url: URL? { ports.first.map { URL(string: "http://localhost:\($0)")! } }

    public init(_ p: ProcessInfoRecord, home: String = NSHomeDirectory()) {
        pid = p.pid
        process = p.name
        let unique = Set(p.sockets.map(\.port))
        ports = unique.sorted()
        exposed = p.sockets.contains { $0.exposed }
        kind = Kind.detect(name: p.name, arguments: p.arguments)
        cwd = p.cwd
        project = Project.name(cwd: p.cwd, home: home)
        command = Command.short(p.arguments, fallback: p.name)
    }

    /// Something you started while developing, as opposed to a background part of macOS or an app.
    public var isDev: Bool {
        if Kind.system.contains(process) { return false }
        if kind != .other { return true }
        return project != nil
    }
}

public enum Kind: String, Sendable, CaseIterable {
    case vite = "Vite", next = "Next.js", nuxt = "Nuxt", astro = "Astro", remix = "Remix", webpack = "webpack",
         storybook = "Storybook", node = "Node", deno = "Deno", bun = "Bun",
         rails = "Rails", django = "Django", flask = "Flask", fastapi = "FastAPI", jupyter = "Jupyter",
         pythonHTTP = "http.server", python = "Python", php = "PHP", hugo = "Hugo", jekyll = "Jekyll",
         go = "Go", cargo = "Rust", java = "Java", dotnet = ".NET", swift = "Swift",
         postgres = "PostgreSQL", mysql = "MySQL", redis = "Redis", mongo = "MongoDB", docker = "Docker",
         ollama = "Ollama", other = ""

    /// Background processes that listen on ports but aren't yours to manage.
    public static let system: Set<String> = ["rapportd", "ControlCenter", "ControlCe", "sharingd", "launchd",
                                              "AirPlayXPCHelper", "identityservicesd", "remoted", "Spotify"]

    /// Needles: with a space, "/" or "." they match anywhere in the command line; `x*` matches a word
    /// that starts with x; anything else must be a whole word. Words split on spaces and slashes, so
    /// "bun" doesn't match "bundle" and "astro" doesn't match "astronomy".
    public static func detect(name: String, arguments: [String]) -> Kind {
        let all = ([name] + arguments).joined(separator: " ").lowercased()
        let words = all.split(whereSeparator: { $0 == " " || $0 == "/" || $0 == "=" }).map(String.init)
        func matches(_ n: String) -> Bool {
            if n.contains(" ") || n.contains("/") || n.contains(".") { return all.contains(n) }
            if n.hasSuffix("*") { return words.contains { $0.hasPrefix(n.dropLast()) } }
            return words.contains(n)
        }
        let checks: [(Kind, [String])] = [
            (.storybook, ["storybook*"]), (.vite, ["vite*"]), (.next, ["next dev", "next start", "next-server*", "/next/"]),
            (.nuxt, ["nuxt*"]), (.astro, ["astro"]), (.remix, ["remix*"]), (.webpack, ["webpack*"]),
            (.jupyter, ["jupyter*"]), (.django, ["manage.py runserver", "django*"]), (.flask, ["flask"]),
            (.fastapi, ["uvicorn*", "fastapi*", "hypercorn*"]), (.pythonHTTP, ["http.server", "simplehttpserver"]),
            (.rails, ["rails", "puma*"]), (.php, ["php -s", "artisan serve"]), (.hugo, ["hugo"]), (.jekyll, ["jekyll"]),
            (.postgres, ["postgres*"]), (.mysql, ["mysqld"]), (.redis, ["redis-server*"]), (.mongo, ["mongod"]),
            (.docker, ["com.docker*", "docker*", "vpnkit*", "colima", "orbstack*"]), (.ollama, ["ollama"]),
            (.cargo, ["cargo run", "/target/debug/", "/target/release/"]), (.dotnet, ["dotnet"]),
            (.java, ["java", "gradle*", "mvn"]), (.deno, ["deno"]), (.bun, ["bun", "bunx"]),
            (.swift, ["/.build/debug/", "/.build/release/", "swift run"]),
            (.go, ["go run", "/go-build"]), (.node, ["node", "npm", "npx", "pnpm", "yarn"]), (.python, ["python*"]),
        ]
        for (kind, needles) in checks where needles.contains(where: matches) { return kind }
        return .other
    }
}

public enum Project {
    /// The folder a server runs in, as a short name. Nil for "/", the home folder itself, or system paths.
    public static func name(cwd: String?, home: String) -> String? {
        guard let cwd, cwd != "/", cwd != home else { return nil }
        for prefix in ["/System", "/usr", "/Library", "/private", "/Applications", "/opt/homebrew/var"] where cwd.hasPrefix(prefix) {
            return nil
        }
        let parts = cwd.split(separator: "/")
        guard let last = parts.last else { return nil }
        // Servers started from a sub-folder: "shop/frontend" reads better than "frontend" alone.
        if ["src", "app", "web", "frontend", "backend", "server", "client", "api", "site", "docs"].contains(last.lowercased()),
           parts.count >= 2, "/" + parts.dropLast().joined(separator: "/") != home {
            return "\(parts[parts.count - 2])/\(last)"
        }
        return String(last)
    }
}

public enum Command {
    /// A readable command line: the executable's file name plus arguments, long paths shortened.
    public static func short(_ args: [String], fallback: String) -> String {
        guard let first = args.first else { return fallback }
        let rest = args.dropFirst().map { a -> String in
            a.hasPrefix("/") && a.count > 32 ? "…/" + (a.split(separator: "/").suffix(2).joined(separator: "/")) : a
        }
        // Some servers rewrite their title into argv[0] ("puma 6.4 (tcp://0.0.0.0:3000) [app]"); keep those whole.
        let exe = first.contains(" ") ? first : (first as NSString).lastPathComponent
        let line = ([exe] + rest).joined(separator: " ")
        return line.count > 80 ? String(line.prefix(79)) + "…" : line
    }

    /// Parses the `KERN_PROCARGS2` sysctl buffer: argc (Int32), the executable path, NUL padding, then
    /// argc NUL-terminated arguments (environment follows; it's ignored).
    public static func parseProcArgs(_ bytes: [UInt8]) -> [String] {
        guard bytes.count > 4 else { return [] }
        let argc = Int(bytes[0]) | Int(bytes[1]) << 8 | Int(bytes[2]) << 16 | Int(bytes[3]) << 24
        var i = 4
        while i < bytes.count && bytes[i] != 0 { i += 1 }          // executable path
        while i < bytes.count && bytes[i] == 0 { i += 1 }          // padding
        var args: [String] = []
        while args.count < argc && i < bytes.count {
            var j = i
            while j < bytes.count && bytes[j] != 0 { j += 1 }
            args.append(String(decoding: bytes[i..<j], as: UTF8.self))
            i = j + 1
        }
        return args
    }
}

public enum Harbor {
    /// Servers to show, dev servers first then by lowest port.
    public static func servers(_ records: [ProcessInfoRecord], showAll: Bool, home: String = NSHomeDirectory()) -> [Server] {
        records.filter { !$0.sockets.isEmpty }
            .map { Server($0, home: home) }
            .filter { showAll || $0.isDev }
            .sorted { ($0.isDev ? 0 : 1, $0.ports.first ?? 0) < ($1.isDev ? 0 : 1, $1.ports.first ?? 0) }
    }
}
