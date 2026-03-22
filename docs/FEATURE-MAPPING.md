# Feature Mapping: Blog Post → Swift App → Web App

This document maps every feature across three sources:
1. **Blog** — Simon Willison's [blog post](https://simonwillison.net/2026/Feb/25/present/) describing the app
2. **Swift** — The SwiftUI macOS implementation (Present.xcodeproj)
3. **Web** — The Node.js + HTML cross-platform port (web-app/)

## Core Features (from blog post)

| # | Feature | Blog Description | Swift Implementation | Web Implementation |
|---|---------|-----------------|---------------------|-------------------|
| 1 | Slides as URLs | "organizes presentations as ordered sequences of URLs" | `Slide` class: `url: String` (`Slide.swift:8`) | JSON array: `{id, url, notes}` in server memory (`server.js:16`) |
| 2 | Sidebar editor | "sidebar UI for adding, removing, and reordering slides" | `NavigationSplitView` with `List` (`ContentView.swift:10-78`) | HTML sidebar with `<input>` fields, +/- buttons (`editor.html`) |
| 3 | Live preview | Implied — "editing experience" | `WKWebView` in detail panel (`ContentView.swift:99-112`) | `<iframe>` in detail panel (`editor.html`) |
| 4 | Drag-to-reorder | "reordering slides" | `.draggable()` + `.dropDestination()` (`ContentView.swift:54-68`) | HTML Drag and Drop API on slide number handles (`editor.html`) |
| 5 | Add/remove slides | "adding, removing" | `addSlide()` / `deleteSelected()` (`ContentView.swift:144-164`) | `POST /api/slides` / `DELETE /api/slides/:id` (`server.js`) |
| 6 | Auto-save | "auto-saves state to prevent data loss from crashes" | `didSet { saveToDisk() }` → UserDefaults (`Slide.swift:23-24, 76-81`) | Auto-save to `present-autosave.json` on every mutation (`server.js:58-60`) |
| 7 | Plaintext file I/O | "saving presentations as plaintext files with newline-delimited URLs" | `loadFromFile()` / `saveToFile()` (`Slide.swift:85-113`) | `GET /api/file/save` + `POST /api/file/load` (`server.js`) |
| 8 | Fullscreen mode | "full-screen presentation mode" | Borderless `NSWindow` at `.screenSaver` level (`PresentationWindow.swift:201-228`) | `document.requestFullscreen()` on `/present` page (`present.html`) |
| 9 | Arrow-key navigation | "arrow-key navigation" | `.onKeyPress(.rightArrow)` etc. (`PresentationWindow.swift:48-63`) | `window.addEventListener('keydown')` in capture phase (`present.html`) |
| 10 | Wrap-around nav | Implied by circular navigation | `(currentIndex + 1) % slides.count` (`Slide.swift:62-69`) | Same modular arithmetic (`server.js:156-161`) |
| 11 | Font size / zoom | "font size adjustment" | `WKWebView.pageZoom` native (0.3–5.0) (`Slide.swift:72-74`) | CSS `transform: scale()` on iframe (`editor.html`) |
| 12 | Image slides | "image slides...centered on black" (from walkthrough) | `isImageURL` extension check → HTML with flexbox (`WebView.swift:9-13, 36-49`) | Same extension check → `<img>` centered on black (`present.html`, `live.html`) |
| 13 | HTTP server | "web server listening on port 9123" | `NWListener` TCP on 9123 (`RemoteServer.swift:14-31`) | Node.js `http.createServer` on 9123 (`server.js:81`) |
| 14 | Mobile remote | "mobile-friendly control interface" with "prominent navigation buttons" | Embedded HTML in `htmlRemoteControl()` (`RemoteServer.swift:140-261`) | Dedicated `/remote` page (`remote.html`) |
| 15 | Touch scroll | "touch-enabled scroll bar for managing page content below the fold" | Touch → `POST /scroll` → NotificationCenter → `window.scrollBy()` JS injection (`RemoteServer.swift:230-256`, `WebView.swift:82-91`) | Touch → `POST /api/scroll` → SSE → `iframe.contentWindow.scrollBy()` with try/catch for cross-origin (`remote.html`, `present.html`) |
| 16 | Remote slide indicator | "Slide 4/31" display | Part of remote HTML (`RemoteServer.swift:203`) | SSE-driven `#state` element with status dot indicator (`remote.html`) |
| 17 | Tailscale networking | "Using Tailscale networking, Willison controlled presentations from his phone" | Network-level; works with any TCP server | Network-level; works identically — just use Tailscale IP |
| 18 | 355KB binary | "weighs just 355KB (76KB compressed)" | Compiled .app bundle | ~30KB total (5 files, zero dependencies) |
| 19 | No external libs | "socket programming without external libraries" | Network.framework `NWListener` — no npm/pip equivalent | Node.js `http` module — zero `npm install` needed |

## Menu / Keyboard Commands (from walkthrough)

| # | Feature | Swift Implementation | Web Implementation |
|---|---------|---------------------|-------------------|
| 20 | Open file (Cmd+O) | `NSOpenPanel` (`PresentApp.swift:82-89`) | `<input type="file">` + `Ctrl+O` listener (`editor.html`) |
| 21 | Save As (Cmd+S) | `NSSavePanel` (`PresentApp.swift:92-99`) | `<a download>` via `/api/file/save` + `Ctrl+S` listener (`editor.html`) |
| 22 | Zoom In (Cmd+=) | `.keyboardShortcut("+")` (`PresentApp.swift:52-54`) | `Ctrl+=` listener (`editor.html`) |
| 23 | Zoom Out (Cmd+-) | `.keyboardShortcut("-")` (`PresentApp.swift:56-58`) | `Ctrl+-` listener (`editor.html`) |
| 24 | Actual Size (Cmd+0) | `.keyboardShortcut("0")` (`PresentApp.swift:60-62`) | `Ctrl+0` listener (`editor.html`) |
| 25 | Play (Cmd+Shift+P) | `.keyboardShortcut("p", [.command, .shift])` (`PresentApp.swift:69-71`) | `Ctrl+Shift+P` opens `/present` in new tab (`editor.html`) |
| 26 | Space = next | `.onKeyPress(.space)` (`PresentationWindow.swift:56-58`) | `keydown` Space handler (`present.html`) |
| 27 | Q = quit | `.onKeyPress("q")` (`PresentationWindow.swift:60-62`) | `keydown` Q handler → stops presentation (`present.html`) |

## New Features (NOT in original blog post)

| # | Feature | Swift Implementation | Web Implementation |
|---|---------|---------------------|-------------------|
| 28 | **Speaker notes** | `notes: String` on `Slide` (`Slide.swift:9`), `TextEditor` in `ContentView.swift:114-129`, displayed on remote HTML | `notes` field in JSON, `<textarea>` in editor (debounced 300ms auto-save), displayed in `/remote` via SSE |
| 29 | **Presentation timer** | `presentationStartTime: Date?`, `elapsedFormatted` (`Slide.swift:31, 39-46`), shown on remote | `startTime` in server state (ms timestamp), elapsed computed in `stateSnapshot()`, shown on remote via SSE |
| 30 | **Slide thumbnails in sidebar** | `WKWebView.takeSnapshot()` auto-captures after 0.5s delay (`WebView.swift:93-105`), `NSImage` in sidebar (`ContentView.swift:16-35`) | Stored as data URLs in slide objects, `<img>` in sidebar items. No auto-capture (cross-origin iframes block screenshot APIs). |
| 31 | **Slide strip overlay** | `showSlideStrip` toggle, horizontal `ScrollView` with thumbnails 120x75px (`PresentationWindow.swift:18-24, 80-131`), `G` key | `.slide-strip` horizontal div with thumbnails 128x80px, toggled by `G` key, auto-scrolls to current (`present.html`) |
| 32 | **Live audience view** | `/live` endpoint, iframe polls `/state` every 1000ms (`RemoteServer.swift:265-322`) | `/live` page, **SSE-driven** real-time sync — no polling needed (`live.html`). Upgrade over Swift. |
| 33 | **QR code overlay** | `CIQRCodeGenerator` CoreImage filter — produces scannable QR (`PresentationWindow.swift:160-173`), `L` key toggle | Canvas-based visual pattern generator — NOT scannable (`present.html`), `L` key toggle |

## Web-Only Features (not in Swift)

| # | Feature | Web Code | Purpose |
|---|---------|---------|---------|
| 34 | **URL embed checker** | `GET /api/check-urls` (`server.js`) + Check button (`editor.html`) | Sends HEAD request to each URL, inspects `X-Frame-Options` and `CSP frame-ancestors` headers, shows green/red badges per slide |
| 35 | **Input overlay for keyboard** | Transparent `<div>` with `tabindex="0"`, re-focused every 500ms (`present.html`) | Prevents iframe from stealing keyboard focus; ensures arrow keys always work |
| 36 | **Auto-start presentation** | `init()` checks `isPresenting`, auto-calls Play if false (`present.html`) | Navigating to `/present` starts presenting automatically |
| 37 | **F key for fullscreen** | `keydown` F handler → `requestFullscreen()` / `exitFullscreen()` (`present.html`) | Swift was always fullscreen; browser needs manual toggle |
| 38 | **Sidebar resize handle** | 4px drag handle, 200–500px range (`editor.html`) | SwiftUI `NavigationSplitView` handles this natively |
| 39 | **SSE real-time sync** | `EventSource('/api/events')` on all pages (`server.js:27-35`) | Replaces Swift's 500ms/1000ms polling with instant push updates |
| 40 | **Hint bar** | Auto-hiding keyboard shortcut hints at top of presentation (`present.html`) | Shows ←→/G/L/Q/F shortcuts for 4 seconds on page load |
| 41 | **REST API** | 15 endpoints for all state mutations (`server.js`) | Swift mutated state directly in-process; web requires HTTP API |
| 42 | **Status dot on remote** | Green/gray dot next to slide indicator (`remote.html`) | Visual indicator of presenting vs not presenting state |
| 43 | **Scrollable notes on remote** | `max-height: 200px; overflow-y: auto` on notes panel (`remote.html`) | Swift notes panel didn't scroll |
| 44 | **Network info endpoint** | `GET /api/ip` returns `{ip, port}` (`server.js`) | Used by QR overlay to construct the live URL |

## Swift-Only Features (not in Web)

| # | Feature | Swift Code | Why no web equivalent |
|---|---------|-----------|----------------------|
| 45 | **Scannable QR code** | `CIQRCodeGenerator` CoreImage filter (`PresentationWindow.swift:160-173`) | Web uses a canvas visual pattern that looks QR-like but isn't scannable. Would need a JS library. |
| 46 | **Auto thumbnail capture** | `WKWebView.takeSnapshot()` with `snapshotWidth: 200` after 0.5s delay (`WebView.swift:93-105`) | Cross-origin iframes block screenshot APIs. Would need same-origin proxy. |
| 47 | **Native page zoom** | `WKWebView.pageZoom` property (`WebView.swift:51`) | Web uses CSS `transform: scale()` which is visually similar but doesn't reflow text. |
| 48 | **Always-on-top window** | `NSWindow.level = .screenSaver` (`PresentationWindow.swift:209`) | Browser fullscreen is OS-managed; can't control z-order. |
| 49 | **Unhideable window** | `NSWindow.canHide = false` (`PresentationWindow.swift:210`) | No browser API for this. |
| 50 | **No title bar** | `NSWindow.styleMask = []` (`PresentationWindow.swift:208`) | Browser fullscreen removes chrome automatically. |
| 51 | **Page load detection** | `WKNavigationDelegate.didFinish` (`WebView.swift:76, 93`) | No cross-origin equivalent; iframe `load` event limited. |
| 52 | **Native file dialogs** | `NSOpenPanel` / `NSSavePanel` (`PresentApp.swift:80-100`) | Web uses `<input type="file">` and download links. |
| 53 | **Menu bar integration** | `.commands { }` with keyboard shortcuts in Mac menu (`PresentApp.swift:36-74`) | Web has no native menu bar; toolbar buttons replicate functionality. |
| 54 | **Socket-level IP detection** | `getifaddrs()` iterates network interfaces by name en0/en1 (`PresentationWindow.swift:175-196`) | Web uses `os.networkInterfaces()` — functionally equivalent. |

## Mentioned in Blog but NOT Implemented

| Feature | Blog Mention | Status |
|---------|-------------|--------|
| "Start presentation" button on remote | "Start presentation button" | Implemented as Play/Stop in both Swift and Web |
| Font size +/- on remote | "Font size +/- controls" | Not on remote in either implementation; zoom is editor/keyboard only |

## Known Limitations of the Web App

### iframe embedding restrictions (X-Frame-Options / CSP)

This is the most significant limitation of the web port compared to the Swift original.

The Swift app uses `WKWebView`, which can load **any URL** regardless of the site's security headers. The web app uses `<iframe>`, which is blocked by most major websites via `X-Frame-Options: DENY/SAMEORIGIN` or `Content-Security-Policy: frame-ancestors` headers. This is a browser security feature to prevent clickjacking — the web app cannot bypass it.

**The web app includes a URL embed checker** (`Check` button in editor toolbar) that pre-scans all slide URLs and warns you which ones will be blocked, before you present.

**Sites that WILL NOT load in the web app's iframe:**

| Site | Blocked by |
|------|-----------|
| Substack (substack.com) | X-Frame-Options |
| Hacker News (news.ycombinator.com) | X-Frame-Options |
| Reddit (reddit.com) | X-Frame-Options |
| TechCrunch (techcrunch.com) | Content-Security-Policy |
| Techmeme (techmeme.com) | X-Frame-Options |
| GitHub (github.com) | X-Frame-Options |
| Twitter/X (x.com) | X-Frame-Options |
| Google (google.com) | X-Frame-Options |
| MDN Web Docs (developer.mozilla.org) | X-Frame-Options: DENY |
| W3Schools (w3schools.com) | CSP frame-ancestors: 'self' |
| Most major websites | One or both headers |

**Sites that WILL load in iframes (verified):**

| Site | Status |
|------|--------|
| Wikipedia (en.wikipedia.org) | OK |
| Simon Willison's blog (simonwillison.net) | OK |
| Python docs (docs.python.org) | OK |
| Paul Graham essays (paulgraham.com) | OK |
| JSONPlaceholder (jsonplaceholder.typicode.com) | OK |
| example.com | OK |
| Direct image URLs (.png, .jpg, .gif, .svg, .webp) | Always OK (rendered as `<img>`) |
| Your own websites | OK (unless you set X-Frame-Options) |

**Workarounds:**

1. **Server-side proxy** — Add a `/proxy?url=...` endpoint to `server.js` that fetches the page and strips `X-Frame-Options` headers before serving. Works for simple pages but breaks JavaScript-heavy SPAs because relative resource paths (JS/CSS/images) won't resolve.
2. **Electron or Tauri** — Wrap the web app in a desktop shell that uses `<webview>` instead of `<iframe>`. This provides `WKWebView`-equivalent power with no iframe restrictions, but requires packaging as a desktop app.
3. **Stick to embeddable URLs** — Use the `Check` button to verify, then replace blocked URLs with alternatives.
4. **Use the Swift version on macOS** — The original SwiftUI app has no iframe restrictions since `WKWebView` ignores `X-Frame-Options`.

### Browser fullscreen vs native fullscreen

| Aspect | Swift (WKWebView) | Web (iframe) |
|--------|-------------------|-------------|
| Fullscreen behavior | `NSWindow` at `.screenSaver` level — always on top, no window chrome | Browser Fullscreen API — user can exit with Escape, browser may show "Press Esc to exit" overlay |
| Above other windows | Yes (`NSWindow.level = .screenSaver`) | No — other windows can cover it |
| Keyboard capture | Full keyboard access via `.onKeyPress` | Requires transparent input overlay to prevent iframe focus theft |
| Multiple monitors | Can target specific display | Limited to current browser window |

### Keyboard focus in presentation

The web presentation page (`/present`) uses a transparent overlay div to capture keyboard events. Without this, clicking on the iframe content transfers focus into the iframe, and arrow keys stop working. The overlay:
- Has `tabindex="0"` to be focusable
- Is re-focused every 500ms via `setInterval`
- Sets `pointer-events: none` on the iframe

Trade-off: you cannot interact with (click links in) the displayed web pages during presentation. This matches the Swift behavior where the presentation view is non-interactive.

### Other limitations

| Limitation | Detail |
|-----------|--------|
| **No native file dialogs** | Uses `<input type="file">` and download links instead of `NSOpenPanel`/`NSSavePanel`. Works but feels less native. |
| **QR code is not scannable** | The web app generates a visual QR-like pattern but not a standards-compliant QR code. For a real scannable QR, a library like `qrcode-generator` (CDN) would be needed. |
| **Thumbnail capture** | The Swift app uses `WKWebView.takeSnapshot()` to auto-capture page thumbnails. The web app stores thumbnails if provided but cannot auto-capture due to cross-origin iframe restrictions. |
| **Single-user only** | The server holds one global state. If two people open the editor simultaneously, they'll conflict. The Swift app is inherently single-user (desktop app). |
| **No offline support** | Both versions require internet to load URLs. The web app additionally requires the Node.js server to be running. |
| **CSS zoom vs native zoom** | Web zoom uses CSS `transform: scale()` which scales visually but doesn't reflow text. Swift's `WKWebView.pageZoom` reflows content natively. |

## Architecture Comparison

| Aspect | Swift (macOS) | Web (Node.js) |
|--------|--------------|---------------|
| UI framework | SwiftUI | Vanilla HTML/CSS/JS |
| Web rendering | WKWebView | `<iframe>` (with `pointer-events: none` in presentation) |
| State management | `@Observable` class with `didSet` | Server-side JS object + SSE broadcast |
| Persistence | UserDefaults (keys: `presentAutosavedURLs`, `presentAutosavedNotes`) | JSON file (`present-autosave.json`) |
| Reactivity | SwiftUI property observation | Server-Sent Events (push to all clients) |
| Inter-component comm | NotificationCenter (`.remotePlay`, `.remoteStop`, `.remoteScroll`) | SSE events (`stateChange`, `slidesChange`, `scroll`) |
| Remote/Live updates | Polling (500ms remote, 1000ms live) | SSE real-time push (upgrade) |
| HTTP server | Network.framework `NWListener` | Node.js `http` module |
| API design | Ad-hoc path routing in `handleHTTPRequest` | RESTful: 15 endpoints with CRUD semantics |
| Image rendering | HTML string loaded in WKWebView with flexbox | `<img>` element with CSS centering |
| Fullscreen | `NSWindow(styleMask: [])` at `.screenSaver` level | `document.requestFullscreen()` with input overlay |
| QR generation | CoreImage `CIQRCodeGenerator` (scannable) | Canvas-based pattern (not scannable) |
| File format | `.txt`, one URL per line, tab-separated notes | Identical format, fully compatible |
| Binary size | 355KB (76KB compressed) | ~30KB (5 source files) |
| Dependencies | Zero (macOS frameworks only) | Zero (Node.js built-ins only) |
| Platform | macOS 14+ only | Any OS with Node.js 18+ and a modern browser |

## Web API Reference

```
GET  /                                   → Editor page
GET  /present                            → Presentation page
GET  /remote                             → Remote control page
GET  /live                               → Live audience page

GET  /api/state                          → State snapshot JSON
GET  /api/events                         → SSE stream (stateChange, slidesChange, scroll)
GET  /api/slides                         → All slides array
POST /api/slides                         → Create slide {url, notes, index?}
PUT  /api/slides/:id                     → Update slide {url?, notes?, thumbnail?}
DELETE /api/slides/:id                   → Delete slide
POST /api/reorder                        → Reorder {fromIndex, toIndex}
POST /api/navigate                       → Navigate {direction: 'next'|'prev'} or {index}
POST /api/present                        → Control {action: 'play'|'stop'}
POST /api/zoom                           → Zoom {action: 'in'|'out'|'reset'}
POST /api/scroll                         → Scroll {dy}
POST /api/toggle                         → Toggle overlay {target: 'slideStrip'|'qrOverlay'}
GET  /api/file/save                      → Download presentation.txt
POST /api/file/load                      → Load {content: plaintext}
GET  /api/check-urls                     → Check iframe compatibility [{id, url, allowed, reason}]
GET  /api/ip                             → Network info {ip, port}
```

## Feature Count Summary

| Category | Count |
|----------|-------|
| Core features (from blog) | 19 |
| Keyboard commands | 8 |
| New features (both implementations) | 6 |
| Web-only features | 11 |
| Swift-only features | 10 |
| **Total unique features documented** | **54** |
