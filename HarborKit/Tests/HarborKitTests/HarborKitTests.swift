import XCTest
@testable import HarborKit

final class HarborKitTests: XCTestCase {
    let home = "/Users/ada"

    func rec(_ pid: Int32, _ name: String, _ args: [String], cwd: String?, _ ports: [(UInt16, Bool)]) -> ProcessInfoRecord {
        ProcessInfoRecord(pid: pid, name: name, arguments: args, cwd: cwd, sockets: ports.map { Socket(port: $0.0, exposed: $0.1) })
    }

    func testDetectsCommonServers() {
        XCTAssertEqual(Kind.detect(name: "node", arguments: ["node", "/Users/ada/shop/node_modules/.bin/vite"]), .vite)
        XCTAssertEqual(Kind.detect(name: "node", arguments: ["node", "/Users/ada/blog/node_modules/next/dist/server/lib/start-server.js"]), .next)
        XCTAssertEqual(Kind.detect(name: "Python", arguments: ["/usr/bin/python3", "-m", "http.server", "8000"]), .pythonHTTP)
        XCTAssertEqual(Kind.detect(name: "python3.12", arguments: ["python3.12", "manage.py", "runserver"]), .django)
        XCTAssertEqual(Kind.detect(name: "ruby", arguments: ["puma 6.4.2 (tcp://localhost:3000) [shop]"]), .rails)
        XCTAssertEqual(Kind.detect(name: "postgres", arguments: ["/opt/homebrew/opt/postgresql@16/bin/postgres", "-D", "/opt/homebrew/var/postgresql@16"]), .postgres)
        XCTAssertEqual(Kind.detect(name: "server", arguments: ["/Users/ada/api/.build/debug/server"]), .swift)
        XCTAssertEqual(Kind.detect(name: "uvicorn", arguments: ["uvicorn", "main:app", "--reload"]), .fastapi)
        XCTAssertEqual(Kind.detect(name: "something", arguments: ["something"]), .other)
    }

    func testWordMatchingAvoidsFalsePositives() {
        XCTAssertEqual(Kind.detect(name: "ruby", arguments: ["bundle", "exec", "jekyll", "serve"]), .jekyll, "bundle isn't bun")
        XCTAssertNotEqual(Kind.detect(name: "astronomy", arguments: ["astronomy"]), .astro)
        XCTAssertEqual(Kind.detect(name: "bun", arguments: ["bun", "run", "dev"]), .bun)
        XCTAssertNotEqual(Kind.detect(name: "Invite", arguments: ["/Applications/Invite.app/Contents/MacOS/Invite"]), .vite)
    }

    func testProjectNames() {
        XCTAssertEqual(Project.name(cwd: "/Users/ada/code/shop", home: home), "shop")
        XCTAssertEqual(Project.name(cwd: "/Users/ada/code/shop/frontend", home: home), "shop/frontend")
        XCTAssertEqual(Project.name(cwd: "/Users/ada/site", home: home), "site", "a folder named site directly in home is the project")
        XCTAssertNil(Project.name(cwd: "/", home: home))
        XCTAssertNil(Project.name(cwd: home, home: home))
        XCTAssertNil(Project.name(cwd: "/private/var/folders/x", home: home))
        XCTAssertNil(Project.name(cwd: nil, home: home))
    }

    func testCommandShortening() {
        XCTAssertEqual(Command.short(["/opt/homebrew/bin/node", "/Users/ada/code/shop/node_modules/.bin/vite", "--port", "5173"], fallback: "node"),
                       "node …/.bin/vite --port 5173")
        XCTAssertEqual(Command.short([], fallback: "redis-server"), "redis-server")
        XCTAssertEqual(Command.short(["puma 6.4.2 (tcp://0.0.0.0:3000) [billing]"], fallback: "ruby"), "puma 6.4.2 (tcp://0.0.0.0:3000) [billing]")
        XCTAssertEqual(Command.short([String(repeating: "a", count: 100)], fallback: "").count, 80)
    }

    func testParsesProcArgsBuffer() {
        // Built step by step: one long `+` chain is too slow for some compilers to type-check.
        var b: [UInt8] = [3, 0, 0, 0]
        b.append(contentsOf: "/usr/bin/python3".utf8)
        b.append(contentsOf: [0, 0, 0, 0])
        for arg in ["python3", "-m", "http.server", "PATH=/usr/bin"] {
            b.append(contentsOf: arg.utf8)
            b.append(0)
        }
        XCTAssertEqual(Command.parseProcArgs(b), ["python3", "-m", "http.server"])
        XCTAssertEqual(Command.parseProcArgs([1, 0]), [])
        XCTAssertEqual(Command.parseProcArgs([5, 0, 0, 0, 65, 0, 66]), ["B"], "truncated buffers don't crash")
    }

    func testServersFilterAndSort() {
        let records = [
            rec(638, "rapportd", ["rapportd"], cwd: "/", [(54548, true)]),
            rec(672, "ControlCenter", ["ControlCenter"], cwd: "/", [(7000, true), (5000, true)]),
            rec(10, "node", ["node", "/Users/ada/shop/node_modules/.bin/vite"], cwd: "/Users/ada/shop", [(5173, false), (5173, false)]),
            rec(11, "Python", ["python3", "-m", "http.server"], cwd: "/Users/ada/notes", [(8000, true)]),
            rec(12, "postgres", ["postgres", "-D", "/opt/homebrew/var/postgresql@16"], cwd: "/opt/homebrew/var/postgresql@16", [(5432, false)]),
            rec(13, "nothing", ["nothing"], cwd: "/", []),
        ]
        let dev = Harbor.servers(records, showAll: false, home: home)
        XCTAssertEqual(dev.map(\.ports), [[5173], [5432], [8000]], "duplicate IPv4/IPv6 ports collapse")
        XCTAssertEqual(dev.map(\.kind), [.vite, .postgres, .pythonHTTP])
        XCTAssertEqual(dev[0].project, "shop")
        XCTAssertNil(dev[1].project)
        XCTAssertTrue(dev[2].exposed)
        XCTAssertEqual(dev[0].url, URL(string: "http://localhost:5173"))

        let all = Harbor.servers(records, showAll: true, home: home)
        XCTAssertEqual(all.count, 5)
        XCTAssertEqual(all.last?.process, "rapportd")
        XCTAssertEqual(all[3].ports, [5000, 7000])
    }
}
