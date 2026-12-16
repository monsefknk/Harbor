# Harbor — every dev server on your Mac, one click away

[![CI](https://github.com/monsefknk/Harbor/actions/workflows/ci.yml/badge.svg)](https://github.com/monsefknk/Harbor/actions/workflows/ci.yml)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)
![macOS 14](https://img.shields.io/badge/macOS-14%2B-000?logo=apple)
![License](https://img.shields.io/badge/license-MIT-lightgrey)

"Port 3000 is already in use." Which terminal tab was that? **Harbor** sits in the menu bar and lists
everything listening on your Mac: the port, what it is (Vite, Rails, Postgres…), which project folder
it runs in, and whether it's reachable from the café Wi-Fi. Open it, copy its URL, show its folder,
or stop it.

| Your servers | Nothing running |
|---|---|
| ![](screenshots/servers-light.png) | ![](screenshots/empty-light.png) |
| ![](screenshots/servers-dark.png) | ![](screenshots/empty-dark.png) |

<!-- A short GIF of stopping a server goes here: screenshots/demo.gif -->

## Features

- **Ports at a glance**, with the number of running dev servers right in the menu bar.
- **Knows what it's looking at.** Recognises about 30 stacks from the command line: Vite, Next.js,
  Nuxt, Astro, Storybook, webpack, Rails/Puma, Django, Flask, FastAPI/Uvicorn, Jupyter,
  `python -m http.server`, PHP, Hugo, Jekyll, Go, Rust, Swift, Java, .NET, Deno, Bun, Node,
  PostgreSQL, MySQL, Redis, MongoDB, Docker, Ollama…
- **Names the project.** The server's working folder becomes its name: `~/code/shop/frontend` shows
  as **shop/frontend**.
- **Exposure warning.** A server bound to `0.0.0.0` instead of `127.0.0.1` can be reached by anyone on
  the same network. Harbor marks it with an orange Wi-Fi sign, which is worth knowing on a laptop in a
  café or a conference.
- **One-click actions:** open `http://localhost:<port>`, copy the URL, reveal the folder in Finder,
  stop the process. Stop sends `SIGTERM` first so databases shut down cleanly; if the process is
  still there, a second click sends `SIGKILL`.
- **Quiet by default.** macOS's own listeners (AirPlay receiver, `rapportd`…) are hidden unless you
  tick **Show all**.
- Open at login, no Dock icon. A full scan takes about 45 ms, every 15 s while closed and every 2 s while
  open.

## Install

**Download:** get `Harbor.zip` from the [latest release](https://github.com/monsefknk/Harbor/releases/latest),
unzip it and move **Harbor.app** to Applications. The app isn't notarized yet, so the first time macOS
will block it: open **System Settings → Privacy & Security** and click **Open Anyway** (see Known limitations).

**Homebrew:** a cask is on the roadmap.

## Usage

Click the ferry in the menu bar. Hover over a row for its actions.

From a terminal:

```bash
/Applications/Harbor.app/Contents/MacOS/Harbor -list        # your dev servers
/Applications/Harbor.app/Contents/MacOS/Harbor -list -all   # everything listening
```

```
8765         http.server        -                     Python -m http.server 8765 --bind 127.0.0.1
8766         http.server        -                LAN  Python -m http.server 8766
scanned in 46 ms
```

## How it works

- **No `lsof` shell-out.** Harbor talks to libproc directly, the public interface `lsof` itself uses:
  `proc_listallpids`, then `PROC_PIDLISTFDS` for each process's file descriptors, then
  `PROC_PIDFDSOCKETINFO` for every socket, keeping TCP sockets in the `LISTEN` state.
- **Exposure** comes from the socket's local address. Only `127.0.0.0/8` and `::1` count as private.
- **Working folder** comes from `PROC_PIDVNODEPATHINFO`. The **command line** comes from the
  `KERN_PROCARGS2` sysctl, whose packed buffer (argc, exec path, padding, arguments) is parsed by a
  small, tested function.
- **Stack detection** matches whole words, so `bundle exec jekyll` is Jekyll and not Bun, and
  `astronomy` isn't Astro.
- Without root, macOS only lets a process inspect processes of the same user. Your dev servers are
  yours, so that's exactly the right scope.

The parsing and classification live in `HarborKit`. Its tests:

```bash
cd HarborKit && swift test
```

## Build from source

Requires Xcode 16 or later and macOS 14+.

```bash
brew install xcodegen
xcodegen generate
open Harbor.xcodeproj
```

`Harbor -snapshot <folder>` renders the README screenshots from sample data and exits.

## Roadmap

- [ ] Show Docker container names for ports published by Docker Desktop / OrbStack
- [ ] Open the project in your editor (VS Code, Xcode, Zed)
- [ ] Notify when a port you use often is taken by something unexpected
- [ ] Homebrew cask

## Known limitations

- **Not signed or notarized.** CI builds are ad-hoc signed, so Gatekeeper warns on first launch:
  use **Open Anyway** in System Settings → Privacy & Security, or run `xattr -dr com.apple.quarantine /Applications/Harbor.app`.
  Notarization needs a paid Apple Developer account.
- Processes owned by other users (root daemons, other accounts) aren't visible, so their ports
  aren't listed.
- Only TCP listeners are shown; UDP has no "listening" state to read.

## Contributing

Issues and pull requests are welcome; see [CONTRIBUTING.md](CONTRIBUTING.md). Adding a stack to the
detector is a one-line change in `Kind.detect` plus a test.

## License

MIT © Monsef Kounka
