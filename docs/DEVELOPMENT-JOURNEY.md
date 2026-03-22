# Development Journey: From Swift to Web

A detailed account of porting Simon Willison's SwiftUI "Present" app to a cross-platform web application, including every problem encountered, how each was resolved, and what we'd do differently next time.

**Timeline:** Single session, March 22, 2026
**Starting point:** A blog post URL in `sources.txt`
**End result:** A working web app with 54 documented features, plus comprehensive documentation

---

## Phase 1: Understanding the Source Material

### Step 1: Reading the blog post

We started with a single URL: `https://simonwillison.net/2026/Feb/25/present/`. The blog post described a macOS presentation app called "Present" that Simon Willison built in ~45 minutes using AI-assisted coding. Key facts from the blog:

- Built with Swift/SwiftUI, 355KB binary
- Each slide is a URL displayed in a WebView
- Sidebar editor, fullscreen presentation, mobile remote control via HTTP server on port 9123
- Zero external dependencies

### Step 2: Finding the source code

The blog post linked to `https://github.com/simonw/present` and critically, a detailed code walkthrough at `https://github.com/simonw/present/blob/main/walkthrough.md`. This walkthrough contained the **complete source code** for all 6 Swift files with detailed explanations — essentially a 716-line annotated codebase.

**Lesson learned:** The walkthrough was far more useful than the blog post for reconstruction. The blog gave the "what" and "why"; the walkthrough gave the "how" with exact code.

### Step 3: Reconstructing the Swift app

We recreated all 6 Swift source files plus the Xcode project file from the walkthrough:

| File | Lines | Purpose |
|------|-------|---------|
| `Slide.swift` | 114 | Data model + state management |
| `WebView.swift` | 114 | WKWebView wrapper with image detection |
| `ContentView.swift` | 165 | Split-view editor UI |
| `PresentationWindow.swift` | 228 | Fullscreen presentation + overlays |
| `RemoteServer.swift` | 323 | HTTP server + embedded HTML |
| `PresentApp.swift` | 100 | App entry point + menu commands |
| `Present.entitlements` | 8 | Network permissions |
| `project.pbxproj` | ~250 | Xcode project configuration |

**Problem: Xcode project file.** The `project.pbxproj` format is notoriously complex. We hand-wrote a minimal version with unique identifiers (AA000001, AB000001, etc.) — a simplified but functional approach. A real Xcode project would have UUIDs.

---

## Phase 2: Adding New Features to Swift

Before porting to web, we designed and implemented 3 new features on top of the base Swift app:

### Feature 1: Speaker Notes & Timer

**What we added:**
- `notes: String` property on the `Slide` class
- `presentationStartTime: Date?` and `elapsedFormatted` computed property on `PresentationState`
- Notes editor (`TextEditor`) below the WebView preview in the editor
- Notes display + elapsed timer on the remote control HTML page
- Extended file format: `URL\tNOTES` (tab-separated, backward-compatible)
- Auto-save notes to UserDefaults alongside URLs

**Design decisions:**
- Tab separator chosen because URLs never contain tabs, making parsing unambiguous
- Timer starts when presentation begins, resets when stopped
- Notes visible only on remote (presenter's phone), never on the presentation screen

### Feature 2: Slide Thumbnails

**What we added:**
- `thumbnail: Data?` property on `Slide` (PNG data, not persisted to UserDefaults)
- `WKWebView.takeSnapshot()` triggered by `WKNavigationDelegate.didFinish` after 0.5s delay
- Thumbnail display in sidebar (48x32px) replacing the plain slide number
- Slide strip overlay in presentation mode (`G` key toggle) — horizontal scrollable bar of thumbnails at bottom

**Design decisions:**
- 0.5s delay to allow page rendering before snapshot
- `snapshotWidth: 200` for small file size while still recognizable
- Thumbnails not persisted (regenerated on each session) to avoid bloating UserDefaults

### Feature 3: Live Audience View + QR Code

**What we added:**
- `/live` endpoint in RemoteServer serving a read-only HTML page
- The page polls `/state` every 1000ms and displays the current slide URL in an iframe
- `L` key toggles a QR code overlay in presentation mode
- QR generated using CoreImage's `CIQRCodeGenerator` — produces a scannable QR code
- Local IP detection via `getifaddrs()` to construct the QR URL

**Design decisions:**
- 1000ms polling (not 500ms like the remote) because audience view is read-only and doesn't need instant updates
- QR displays `http://<local-ip>:9123/live` so audience can scan and follow along

---

## Phase 3: The Web Port — Planning

### Why port to web?

The user wanted to **demo the app on Windows**. SwiftUI is macOS-only. We evaluated 4 options:

1. **Demo web parts only** — serve the remote control HTML from a Node.js server
2. **Electron/Tauri** — full desktop app with webview, no iframe restrictions
3. **Pure web app** — Node.js server + HTML pages, runs everywhere
4. **Remote Mac** — use a Mac VM or cloud Mac

**We chose option 3** because it required zero additional tools, ran on any OS with Node.js, and could be built with zero npm dependencies (matching the original's zero-dependency philosophy).

### Architecture decisions

| Swift Concept | Web Equivalent | Reasoning |
|--------------|---------------|-----------|
| `@Observable` + `@Bindable` | Server-side state + SSE | Server is the single source of truth; SSE pushes changes to all connected clients |
| `NotificationCenter` | Server-Sent Events | SSE is the web equivalent of pub/sub — real-time, unidirectional server→client |
| `WKWebView` | `<iframe>` | Only option in a browser for embedding external pages |
| `NSWindow` fullscreen | `document.requestFullscreen()` | Browser API equivalent |
| UserDefaults | JSON file | Node.js has no UserDefaults; JSON file is the simplest persistence |
| `NWListener` TCP | `http.createServer` | Node.js built-in HTTP server |

**What we should have discussed at this point but didn't:** The iframe embedding limitation. This would cause significant problems later. See "What We'd Do Differently" below.

---

## Phase 4: Building the Web App

### The 5 files

We created 5 files with zero npm dependencies:

```
web-app/
├── server.js          (~230 lines) — HTTP server, state, API, SSE
├── public/
│   ├── editor.html    (~500 lines) — Split-view slide editor
│   ├── present.html   (~350 lines) — Fullscreen presentation
│   ├── remote.html    (~250 lines) — Mobile remote control
│   └── live.html      (~100 lines) — Audience follow-along
```

### SSE: An upgrade over Swift's polling

The Swift app used polling — the remote control fetched `/state` every 500ms, the live view every 1000ms. The web app uses Server-Sent Events (SSE), which pushes updates instantly to all connected clients. This was actually an **improvement** over the original:

```javascript
// Server broadcasts to all SSE clients
function broadcast(event, data) {
  const msg = `event: ${event}\ndata: ${JSON.stringify(data)}\n\n`;
  for (const res of sseClients) {
    res.write(msg);
  }
}
```

Every state mutation calls `broadcast('stateChange', stateSnapshot())`, so the remote, live view, and even the editor all update in real-time.

---

## Phase 5: Problems and Solutions

### Problem 1: ES Module vs CommonJS (`require is not defined`)

**When:** First attempt to start the server
**Error:** `ReferenceError: require is not defined in ES module scope`

**Root cause:** The user had a `package.json` in their home directory (`C:\Users\simon\package.json`) with `"type": "module"`, which forced all `.js` files in subdirectories to be treated as ES modules. Our `server.js` used CommonJS `require()` syntax.

**Solution:** Converted the imports to ES module syntax:
```javascript
// Before (CommonJS):
const http = require('http');
const path = require('path');

// After (ES module):
import http from 'http';
import path from 'path';
import { fileURLToPath } from 'url';
const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
```

The `__dirname` reconstruction was necessary because ES modules don't have `__dirname` as a global.

**Lesson:** Always check the user's Node.js module system before writing server code. A parent `package.json` with `"type": "module"` can silently affect all JavaScript files in child directories.

**Prevention:** Could have renamed the file to `server.cjs` to force CommonJS regardless of the parent `package.json`, or added a local `package.json` with `"type": "commonjs"` in the web-app directory.

### Problem 2: Port already in use (`EADDRINUSE`)

**When:** User tried to restart the server
**Error:** `Error: listen EADDRINUSE: address already in use 0.0.0.0:9123`

**Root cause:** A previous `node server.js` process was still running in the background (launched by Claude Code's background bash execution).

**Solution:** Kill the process first:
```bash
taskkill /F /IM node.exe
node server.js
```

**Lesson:** Background processes launched by Claude Code persist after the conversation moves on. Always kill old instances before restarting.

**Prevention:** Could add a graceful shutdown handler to `server.js` or try the port first and show a helpful error message with the PID.

### Problem 3: Bash commands hanging

**When:** Throughout the session, many bash commands timed out or hung
**Symptoms:** Commands like `mkdir`, `ls`, and even `node -e "console.log('test')"` would hang indefinitely

**Root cause:** Windows Git Bash (MINGW64) has known issues with stdout buffering and process management. Commands that should complete instantly would block.

**Workarounds used:**
1. Used the `Write` tool to create files directly instead of `mkdir`
2. Used `Glob` tool instead of `ls`
3. Ran commands with explicit timeouts
4. Read output files manually when `TaskOutput` timed out

**Lesson:** On Windows with Git Bash, don't rely on bash for file creation or directory operations. Use dedicated file tools.

### Problem 4: iframe embedding — the biggest limitation

**When:** User loaded their presentation with URLs like substack.com, news.ycombinator.com, reddit.com
**Symptom:** Every slide showed a broken page icon instead of the website

**Root cause:** Most major websites set `X-Frame-Options: DENY` or `Content-Security-Policy: frame-ancestors 'self'` headers, which tell browsers to refuse loading the page inside an iframe. This is a security feature to prevent clickjacking attacks.

The Swift app's `WKWebView` ignores these headers — it's a native view, not an iframe. This is the fundamental difference between native and web rendering.

**Impact:** This affected the editor preview, the presentation view, and the live audience view — essentially every page that displays a URL.

**What we did:**
1. Documented which sites work and which don't (verified by checking HTTP headers with `curl -sI`)
2. Updated `presentations.txt` to only include verified-working URLs
3. Built a URL embed checker feature (`GET /api/check-urls`) that scans all slides and warns the user

**What we did NOT do (and why):**
- **Server-side proxy:** Would work for simple HTML pages but breaks JavaScript-heavy SPAs because relative resource paths (scripts, stylesheets, images) still point to the original domain. Building a full rewriting proxy is essentially building a web browser, which defeats the purpose.
- **Electron/Tauri port:** Would solve the problem completely (webview instead of iframe) but adds build tooling, increases complexity, and requires the user to install a desktop app.

**Lesson:** This should have been identified and discussed **before** building the web app. The iframe limitation is inherent to any browser-based approach and affects the core value proposition (presenting arbitrary URLs).

### Problem 5: Arrow keys not working in presentation mode

**When:** User tried to navigate slides with arrow keys on `/present` page
**Symptom:** Pressing ← → did nothing

**Root cause (1st attempt diagnosis):** We assumed the iframe was stealing keyboard focus. When you click inside an iframe's content, the parent document's `keydown` listener stops receiving events.

**Fix attempt 1:** Added `pointer-events: none` to the iframe CSS and a transparent overlay div. This prevented clicking into the iframe but arrow keys still didn't work.

**Root cause (2nd diagnosis via console screenshot):** The real problem was much simpler. The SSE handler had this code:
```javascript
if (!data.isPresenting) {
  document.body.innerHTML = '<div>Presentation ended</div>';
}
```

When `isPresenting` was `false` (because the user navigated to `/present` directly without clicking Play), this code **destroyed the entire DOM** — including all event listeners, the slide container, the overlay, everything. Subsequent SSE events then crashed with `Cannot read properties of null`.

**Fix 2 (actual fix):**
1. Removed the DOM-destroying code entirely
2. Added auto-start: if `isPresenting` is false when `/present` loads, automatically call `POST /api/present` with `{action: 'play'}`
3. Added null-safe DOM access: `const el = document.getElementById('x'); if (el) el.classList...`
4. Changed keyboard listener to use `window.addEventListener('keydown', handler, true)` — capture phase on `window`, which fires before anything else
5. Made the overlay focusable with `tabindex="0"` and auto-focused it with `setInterval` every 500ms

**Why multiple attempts were needed:** The console screenshot the user provided (showing the actual errors) was essential. Without seeing `Cannot set properties of null (setting 'innerHTML')` and `Slides: 0`, we were guessing at the wrong root cause (iframe focus) instead of the actual one (DOM destruction).

**Lesson:** Always check the browser console first. Ask the user for console output immediately when something doesn't work in the browser.

### Problem 6: Chrome extension disconnecting

**When:** Tried to use Claude in Chrome (browser automation) to test the presentation
**Symptom:** `Browser extension is not connected` error

**Root cause:** The Chrome extension connection is session-based and can drop if Chrome restarts, tabs are closed, or there's a timeout.

**Impact:** We couldn't automate browser testing of the arrow keys, which would have quickly identified the DOM destruction bug.

**Workaround:** Asked the user for manual screenshots, console output, and eventually wrote a Node.js API test instead.

### Problem 7: Playwright import failures

**When:** Tried to write a Playwright test to verify arrow keys in a real browser
**Multiple failures:**
1. `require('playwright')` — not found (ES module context)
2. Dynamic import of global playwright path — wrong file extension
3. `createRequire` with global npm root — module not found
4. Global install was `@playwright/cli` (CLI only, not a library)
5. `npm install playwright` failed due to corrupted parent `package.json` with dependency conflicts

**Final approach:** Abandoned browser-based testing. Wrote a pure Node.js test (`test-present.mjs`) that tests the server API directly with `fetch()`. This verified all 41 backend behaviors (navigation, zoom, file I/O, etc.) but couldn't test browser-side keyboard handling.

**Lesson:** On Windows with a polluted global npm environment, getting Playwright to work as a library (not just CLI) can be surprisingly difficult. A `package.json` in the user's home directory with legacy dependencies can poison npm installs in any subdirectory.

**Prevention:** Create an isolated project directory with its own `package.json` from the start, or use `npx playwright test` with a proper `playwright.config.ts` instead of trying to import it programmatically.

### Problem 8: Windows Firewall blocking phone access

**When:** User tried to open `http://192.168.1.99:9123/remote` on their iPhone
**Symptom:** "This site can't be reached"

**Root cause:** Windows Firewall blocks incoming connections to `node.exe` by default. When Node.js first listens on a port, Windows shows a firewall popup — but it can be easily dismissed or missed, especially when the server is started from a terminal that doesn't have focus.

**Additional complication:** The firewall settings UI requires clicking "Change settings" (which triggers UAC elevation) before checkboxes become editable. Without this step, all checkboxes appear greyed out and the user can't allow Node.js.

**Solution documented:** Step-by-step instructions including:
1. GUI path: Settings → Firewall → Allow an app → Change settings (admin) → Allow node.exe
2. CLI fallback: `netsh advfirewall firewall add rule name="Node.js" dir=in action=allow program="C:\nvm4w\nodejs\node.exe" enable=yes`

**Lesson:** Always document the firewall step for Windows users. It's not obvious, especially the "Change settings" admin elevation requirement.

### Problem 9: Test contaminating production state

**When:** After running the 41-test suite, the user opened `/present` and saw dummy URLs
**Symptom:** Slides showed `https://a.com`, `https://b.com`, `https://c.com` — test URLs from the file I/O test

**Root cause:** The test script's Test 9 (File I/O) loaded dummy URLs into the server state:
```javascript
await api('/api/file/load', 'POST', { content: 'https://a.com\tNote A\nhttps://b.com\n...' });
```
Since the server holds a single global state, this replaced the user's real slides.

**Lesson:** Tests should clean up after themselves, or use a separate server instance. The test did clear slides at the start but not at the end.

### Problem 10: Remote control page spinning in Chrome

**When:** User opened `/remote` in a Chrome tab
**Symptom:** Tab spinner kept spinning endlessly

**Root cause:** The `/remote` page connects to `/api/events` (SSE), which is a long-lived HTTP connection that never closes. Chrome shows the tab loading spinner for any open HTTP connection.

**Resolution:** This is normal behavior for SSE — not a bug. The page content loads and works correctly despite the spinner. Documented in troubleshooting guide.

---

## Phase 6: What We Built That Wasn't in the Original

Beyond the 3 planned features (notes, thumbnails, live view), the web port naturally required or inspired several additional features:

| Feature | Why it was needed |
|---------|-------------------|
| URL embed checker | Iframe limitations made this essential for usability |
| Input overlay + focus management | Iframe focus theft broke keyboard navigation |
| Auto-start presentation | Navigating to `/present` without clicking Play first caused crashes |
| F key for fullscreen | Browser doesn't auto-fullscreen like Swift's NSWindow |
| Hint bar | No menu bar in web; users need shortcut hints |
| Sidebar resize handle | SwiftUI handles this natively; HTML needs explicit implementation |
| SSE (upgrade from polling) | Better than Swift's original 500ms/1000ms polling |
| REST API with 15 endpoints | Swift mutated state in-process; web requires HTTP API |
| Status dot on remote | Visual indicator since SSE connection status isn't obvious |

---

## What We'd Do Differently

### 1. Identify the iframe limitation BEFORE building

**The single biggest mistake** was not discussing iframe embedding restrictions during the planning phase. This is the fundamental difference between native (WKWebView) and web (iframe) rendering, and it affects the core value proposition of the app.

**What we should have done:** Before writing any code, run `curl -sI` against 5-10 common URLs and check for `X-Frame-Options` headers. This takes 30 seconds and would have revealed that most major websites block iframes.

**What this would have changed:**
- We might have chosen Electron/Tauri instead of pure web
- Or we might have designed the web version with a built-in proxy from day 1
- Or we might have scoped the web version as "works with documentation sites, blogs, and images" from the start, setting correct expectations

### 2. Check the user's Node.js environment first

The ES module error (`require is not defined`) and the npm install failures were both caused by a `package.json` in the user's home directory. A 10-second check (`cat ~/package.json`) would have revealed this.

**Recommendation for similar projects:** Before writing any server code:
```bash
# Check for parent package.json that might force ES modules
cat ~/package.json 2>/dev/null | grep '"type"'
# Check Node.js version
node --version
# Check for global npm pollution
npm root -g
```

### 3. Create a local package.json from the start

Even though we had zero npm dependencies, a local `package.json` would have:
- Isolated us from the parent `package.json` with `"type": "module"`
- Made `npm install playwright` work for testing
- Documented the Node.js version requirement

```json
{
  "name": "present-web",
  "type": "commonjs",
  "engines": { "node": ">=18" }
}
```

### 4. Test in a real browser earlier

We spent significant time on the arrow key bug. If we had tested in a real browser (not just API tests) immediately after creating `present.html`, we would have caught:
- The DOM destruction bug (`innerHTML` replacement when `isPresenting` is false)
- The iframe focus issue

**Recommendation:** For any web app that relies on keyboard input, test keyboard handling in a real browser as the very first integration test.

### 5. Add the URL embed checker from the start

The embed checker (`GET /api/check-urls`) was added late, after the user had already experienced the frustration of broken slides. If this had been a launch feature, the user would have gotten a warning before presenting.

### 6. Use a web framework's approach to the Swift → Web mapping

The conceptual mapping we used worked but had gaps:

| Swift Concept | Our Mapping | Better Mapping |
|--------------|-------------|---------------|
| `@Observable` state | Global JS object | Could use a reactive library or at minimum EventEmitter |
| `NotificationCenter` | SSE | SSE was actually better than the original |
| `WKWebView` | `<iframe>` | Should have flagged this as "lossy translation" immediately |
| `NSWindow` fullscreen | `requestFullscreen()` | Need to also handle keyboard focus explicitly |
| Menu bar commands | Toolbar buttons | OK, but should also handle Cmd→Ctrl mapping for keyboard |

The key insight: **not every Swift → Web mapping is lossless.** `WKWebView → iframe` is fundamentally different in capability. Identifying these "lossy translations" upfront prevents surprises.

---

## Metrics

| Metric | Value |
|--------|-------|
| Total files created | 18 (8 Swift + 5 web + 5 docs/tests) |
| Lines of code (web app) | ~1,430 |
| Lines of code (Swift app) | ~1,044 |
| Lines of documentation | ~850 |
| API endpoints | 17 (web) vs 7 (Swift) |
| Features documented | 54 |
| Tests written | 41 (API) |
| Tests passing | 41/41 |
| Problems encountered | 10 major |
| npm dependencies | 0 |

## Tools Used

| Tool | Purpose |
|------|---------|
| Claude Code | AI-assisted development (writing code, debugging, documentation) |
| Claude in Chrome | Browser automation for testing (when connected) |
| Node.js 22.22.0 | Server runtime |
| Chrome | Browser for testing |
| curl | HTTP header inspection for iframe compatibility |
| Git Bash (MINGW64) | Terminal on Windows |
| Playwright 1.58.2 | Attempted browser testing (CLI only, library not available) |

## File Inventory

```
swift_ui_presentations/
├── docs/
│   ├── sources.txt                  # Original source URL
│   ├── presentations.txt            # Sample presentation (verified embeddable URLs)
│   ├── FEATURE-MAPPING.md           # 54-feature comparison across blog/Swift/web
│   ├── USER-GUIDE.md                # End-user guide for presenters and audience
│   ├── DEVELOPMENT-JOURNEY.md       # This document
│   └── plans/
│       └── 2026-03-22-present-web-app.md  # Implementation plan
├── Present/                         # Swift/SwiftUI macOS app
│   ├── Present/
│   │   ├── Slide.swift              # Data model + state
│   │   ├── WebView.swift            # WKWebView wrapper
│   │   ├── ContentView.swift        # Editor UI
│   │   ├── PresentationWindow.swift # Presentation + overlays
│   │   ├── RemoteServer.swift       # HTTP server + HTML
│   │   ├── PresentApp.swift         # App entry point
│   │   └── Present.entitlements     # Network permissions
│   └── Present.xcodeproj/
│       └── project.pbxproj          # Xcode project
└── web-app/                         # Node.js web port
    ├── server.js                    # HTTP server, state, API, SSE
    ├── public/
    │   ├── editor.html              # Split-view editor
    │   ├── present.html             # Fullscreen presentation
    │   ├── remote.html              # Mobile remote control
    │   └── live.html                # Audience follow-along
    ├── test-present.mjs             # API test suite (41 tests)
    ├── README.md                    # Quick start + limitations
    └── present-autosave.json        # Auto-saved state (generated)
```
