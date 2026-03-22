# Present Web App — Cross-Platform Port

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Port Simon Willison's "Present" macOS SwiftUI app to a pure web app (Node.js + HTML) that runs on Windows, with all original features plus the 3 new features (speaker notes & timer, slide thumbnails, live audience view).

**Architecture:** Single Node.js server (`server.js`) serves a main editor SPA (`/`), a fullscreen presentation view (`/present`), a mobile remote control (`/remote`), and a live audience view (`/live`). All state lives server-side in memory with auto-persistence to a JSON file. Communication via REST API + Server-Sent Events (SSE) for real-time updates (replaces SwiftUI's `@Observable` + `NotificationCenter`).

**Tech Stack:** Node.js (built-in `http`, `fs`, `path`, `os`, `url` — zero npm dependencies), vanilla HTML/CSS/JS, `html2canvas` CDN for thumbnails, `qrcode-generator` CDN for QR codes.

---

## Feature Mapping Documentation

### Feature Matrix: Blog → Swift → Web

| # | Feature | Blog Post | Swift Implementation | Web Implementation | Notes |
|---|---------|-----------|---------------------|-------------------|-------|
| 1 | **Slides as URLs** | "ordered sequences of URLs" | `Slide` class with `url: String` in `Slide.swift:6-17` | JSON array of `{id, url, notes}` objects in server memory | Core concept preserved identically |
| 2 | **Sidebar URL editor** | "sidebar UI for adding, removing, and reordering slides" | `NavigationSplitView` with `List` in `ContentView.swift:10-78` | HTML sidebar panel with `<input>` fields, +/- buttons | Web uses `contenteditable` or input fields instead of SwiftUI `TextField` |
| 3 | **Live WebView preview** | "editing experience" with preview | `WebView` (WKWebView) in detail panel, `ContentView.swift:99-112` | `<iframe>` in detail panel | iframe replaces WKWebView; some sites block iframe embedding (X-Frame-Options) |
| 4 | **Drag-to-reorder** | "reordering slides" | `.draggable()` + `.dropDestination()` in `ContentView.swift:54-68` | HTML Drag and Drop API on sidebar items | Behavioral parity via `dragstart`/`dragover`/`drop` events |
| 5 | **Add/remove slides** | "adding, removing" | `addSlide()` / `deleteSelected()` in `ContentView.swift:144-164` | POST `/api/slides` / DELETE `/api/slides/:id` | REST API instead of direct state mutation |
| 6 | **Auto-save to disk** | "auto-saves state to prevent data loss" | `didSet { saveToDisk() }` → UserDefaults in `Slide.swift:23-24, 76-81` | Auto-save to `present-autosave.json` on every state change | JSON file replaces UserDefaults; functionally identical |
| 7 | **File I/O (plaintext)** | "saving presentations as plaintext files with newline-delimited URLs" | `loadFromFile`/`saveToFile` in `Slide.swift:85-113` | Upload/download `.txt` files via browser; server parses same format | `URL\tNOTES` tab-separated format preserved |
| 8 | **Fullscreen presentation** | "full-screen presentation mode" | `PresentationWindowController` creates borderless `NSWindow` at `.screenSaver` level in `PresentationWindow.swift:201-228` | `document.documentElement.requestFullscreen()` + dedicated `/present` page | Browser Fullscreen API replaces NSWindow; Escape exits both |
| 9 | **Arrow-key navigation** | "arrow-key navigation" | `.onKeyPress(.rightArrow)` etc. in `PresentationView`, `PresentationWindow.swift:48-63` | `document.addEventListener('keydown')` on `/present` page | Same keys: ←/→/Space/Q |
| 10 | **Wrap-around navigation** | Implied by "navigation" | Modular arithmetic in `goToNext()`/`goToPrevious()`, `Slide.swift:62-69` | Same modular arithmetic in server-side state | `(i + 1) % count` / `(i - 1 + count) % count` |
| 11 | **Zoom controls** | "font size adjustment" | `pageZoom` on WKWebView (0.3–5.0), `Slide.swift:72-74`, menu commands in `PresentApp.swift:50-64` | CSS `transform: scale()` on iframe container | Cmd+=/- keyboard shortcuts mapped; visual zoom via CSS transform |
| 12 | **Image slide detection** | "image slides that detect image URLs and render them centered on black" | `isImageURL` checks extensions, renders HTML with flexbox in `WebView.swift:9-13, 36-49` | Same extension check; renders `<img>` centered on black instead of iframe | Identical behavior: `.png/.jpg/.gif/.jpeg/.webp/.svg` |
| 13 | **Remote control server** | "web server listening on port 9123" | `NWListener` TCP on 9123, `RemoteServer.swift:14-31` | Node.js `http.createServer` on port 9123 | Node replaces Network.framework; same port |
| 14 | **Remote control HTML** | "mobile-friendly control interface" with "prominent navigation buttons" | Embedded HTML string in `htmlRemoteControl()`, `RemoteServer.swift:140-261` | Served from `/remote` route | Same dark UI, same button layout |
| 15 | **Remote scroll (touch)** | "touch-enabled scroll bar" | Touch events → POST `/scroll` → NotificationCenter → `window.scrollBy()` JS injection, `RemoteServer.swift:230-256`, `WebView.swift:82-91` | Touch events → POST `/api/scroll` → SSE → `postMessage` to presentation iframe | SSE replaces NotificationCenter; postMessage replaces JS injection |
| 16 | **Open/Save dialogs** | "saving presentations" | `NSOpenPanel`/`NSSavePanel` in `PresentApp.swift:80-100` | `<input type="file">` for open; `<a download>` for save | Browser file APIs replace AppKit panels |
| 17 | **Menu bar commands** | Implied by macOS app | `.commands { }` in `PresentApp.swift:36-74` | Toolbar buttons + keyboard shortcuts in HTML | No native menu bar in web; toolbar replicates functionality |
| 18 | **Cmd+Shift+P to present** | "Cmd+Shift+P" | `.keyboardShortcut("p", modifiers: [.command, .shift])` in `PresentApp.swift:69-71` | `Ctrl+Shift+P` keyboard listener (Cmd unavailable on Windows) | Modifier key adapted for Windows |
| 19 | **Entitlements (network)** | Implied | `com.apple.security.network.server` in `Present.entitlements` | N/A — Node.js has network access by default | Not needed in web environment |

### New Features (not in original blog post)

| # | Feature | Blog Post | Swift Implementation | Web Implementation | Notes |
|---|---------|-----------|---------------------|-------------------|-------|
| 20 | **Speaker notes** | NOT IN BLOG | `notes: String` on `Slide`, `Slide.swift:9`, notes editor in `ContentView.swift:114-129` | `notes` field in slide JSON; `<textarea>` in editor; displayed on `/remote` | New feature added in our Swift port |
| 21 | **Presentation timer** | NOT IN BLOG | `presentationStartTime: Date?`, `elapsedFormatted` in `Slide.swift:31, 39-46` | `startTime` tracked server-side; elapsed computed in `/api/state` | Timer shown on remote control |
| 22 | **Slide thumbnails** | NOT IN BLOG | `WKWebView.takeSnapshot()` in `WebView.swift:93-105`, thumbnail display in `ContentView.swift:16-35` | `html2canvas` captures iframe content; stored as data URLs server-side | CDN library replaces native snapshot API |
| 23 | **Slide strip overlay** | NOT IN BLOG | `showSlideStrip` toggle, horizontal `ScrollView` with thumbnails in `PresentationWindow.swift:18-24, 80-131` | Horizontal thumbnail strip at bottom of `/present`, toggled by `G` key | Same visual behavior |
| 24 | **Live audience view** | NOT IN BLOG | `/live` endpoint in `RemoteServer.swift:265-322`, iframe polls `/state` | `/live` route, SSE-powered real-time sync (no polling needed) | SSE upgrade over polling |
| 25 | **QR code overlay** | NOT IN BLOG | `CIQRCodeGenerator` in `PresentationWindow.swift:160-173`, toggle with `L` key | `qrcode-generator` JS library, toggle with `L` key | JS library replaces CoreImage filter |

### Features with NO equivalent across sources

| Feature | Present In | Absent From | Reason |
|---------|-----------|-------------|--------|
| `NSWindow.level = .screenSaver` (above all windows) | Swift | Web | Browser fullscreen is OS-managed; can't control window level |
| `NSWindow.canHide = false` | Swift | Web | No browser equivalent |
| `NSWindow.styleMask = []` (no title bar) | Swift | Web | Browser fullscreen removes chrome automatically |
| UserDefaults persistence | Swift | Web | Replaced by JSON file; functionally equivalent |
| `@Observable` / `@Bindable` reactivity | Swift | Web | Replaced by SSE + DOM updates; same reactive pattern |
| NotificationCenter pub/sub | Swift | Web | Replaced by SSE event stream; same decoupling pattern |
| `WKWebView.pageZoom` (native) | Swift | Web | Replaced by CSS `transform: scale()`; visual equivalent |
| Network.framework `NWListener` | Swift | Web | Replaced by Node.js `http` module |
| Tailscale integration | Blog | Both | Network-level concern; works identically with any TCP server |
| `getifaddrs()` for local IP | Swift | Web | Replaced by Node.js `os.networkInterfaces()` |

---

## Implementation Tasks

### Task 1: Server Foundation — `server.js`

**Files:**
- Create: `web-app/server.js`

**Step 1: Create the server with state management and all API routes**

```js
// server.js — zero-dependency Node.js server
const http = require('http');
const fs = require('fs');
const path = require('path');
const os = require('os');
const { URL } = require('url');
const crypto = require('crypto');

const PORT = 9123;
const AUTOSAVE_PATH = path.join(__dirname, 'present-autosave.json');

// --- State ---
const state = {
  slides: [],       // [{id, url, notes, thumbnail}]
  currentIndex: 0,
  isPresenting: false,
  zoomLevel: 1.0,
  startTime: null,
  showSlideStrip: false,
  showQROverlay: false,
};

// SSE clients
const sseClients = new Set();

function broadcast(event, data) {
  const msg = `event: ${event}\ndata: ${JSON.stringify(data)}\n\n`;
  for (const res of sseClients) {
    res.write(msg);
  }
}

function stateSnapshot() {
  const slide = state.slides[state.currentIndex];
  const elapsed = state.startTime
    ? Math.floor((Date.now() - state.startTime) / 1000)
    : 0;
  const m = Math.floor(elapsed / 60);
  const s = elapsed % 60;
  return {
    isPresenting: state.isPresenting,
    currentIndex: state.currentIndex,
    slideCount: state.slides.length,
    notes: slide ? slide.notes : '',
    currentURL: slide ? slide.url : '',
    elapsedTime: elapsed,
    elapsedFormatted: `${m}:${s.toString().padStart(2, '0')}`,
    zoomLevel: state.zoomLevel,
    showSlideStrip: state.showSlideStrip,
    showQROverlay: state.showQROverlay,
  };
}

function autosave() {
  const data = { slides: state.slides.map(s => ({ url: s.url, notes: s.notes })) };
  fs.writeFile(AUTOSAVE_PATH, JSON.stringify(data, null, 2), () => {});
}

function autoload() {
  try {
    const raw = fs.readFileSync(AUTOSAVE_PATH, 'utf8');
    const data = JSON.parse(raw);
    if (data.slides && data.slides.length) {
      state.slides = data.slides.map(s => ({
        id: crypto.randomUUID(),
        url: s.url || '',
        notes: s.notes || '',
        thumbnail: s.thumbnail || null,
      }));
    }
  } catch {}
}

function getLocalIP() {
  const nets = os.networkInterfaces();
  for (const name of Object.keys(nets)) {
    for (const net of nets[name]) {
      if (net.family === 'IPv4' && !net.internal) return net.address;
    }
  }
  return 'localhost';
}

// --- Load autosaved state on startup ---
autoload();

// --- HTTP Server ---
const server = http.createServer((req, res) => {
  const parsed = new URL(req.url, `http://localhost:${PORT}`);
  const pathname = parsed.pathname;
  const method = req.method;

  // CORS
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
  if (method === 'OPTIONS') { res.writeHead(204); res.end(); return; }

  // --- SSE ---
  if (pathname === '/api/events') {
    res.writeHead(200, {
      'Content-Type': 'text/event-stream',
      'Cache-Control': 'no-cache',
      'Connection': 'keep-alive',
    });
    res.write(`data: ${JSON.stringify(stateSnapshot())}\n\n`);
    sseClients.add(res);
    req.on('close', () => sseClients.delete(res));
    return;
  }

  // --- API routes ---
  if (pathname === '/api/state' && method === 'GET') {
    json(res, stateSnapshot());
    return;
  }

  if (pathname === '/api/slides' && method === 'GET') {
    json(res, state.slides);
    return;
  }

  if (pathname === '/api/slides' && method === 'POST') {
    readBody(req, body => {
      const { url, notes, index } = body;
      const slide = { id: crypto.randomUUID(), url: url || 'https://example.com', notes: notes || '', thumbnail: null };
      if (typeof index === 'number' && index >= 0 && index <= state.slides.length) {
        state.slides.splice(index, 0, slide);
      } else {
        state.slides.push(slide);
      }
      autosave();
      broadcast('stateChange', stateSnapshot());
      broadcast('slidesChange', state.slides);
      json(res, slide, 201);
    });
    return;
  }

  if (pathname.startsWith('/api/slides/') && method === 'PUT') {
    const id = pathname.split('/')[3];
    readBody(req, body => {
      const slide = state.slides.find(s => s.id === id);
      if (!slide) { res.writeHead(404); res.end('Not found'); return; }
      if (body.url !== undefined) slide.url = body.url;
      if (body.notes !== undefined) slide.notes = body.notes;
      if (body.thumbnail !== undefined) slide.thumbnail = body.thumbnail;
      autosave();
      broadcast('stateChange', stateSnapshot());
      broadcast('slidesChange', state.slides);
      json(res, slide);
    });
    return;
  }

  if (pathname.startsWith('/api/slides/') && method === 'DELETE') {
    const id = pathname.split('/')[3];
    const idx = state.slides.findIndex(s => s.id === id);
    if (idx === -1) { res.writeHead(404); res.end('Not found'); return; }
    state.slides.splice(idx, 1);
    if (state.currentIndex >= state.slides.length) {
      state.currentIndex = Math.max(0, state.slides.length - 1);
    }
    autosave();
    broadcast('stateChange', stateSnapshot());
    broadcast('slidesChange', state.slides);
    json(res, { ok: true });
    return;
  }

  if (pathname === '/api/reorder' && method === 'POST') {
    readBody(req, body => {
      const { fromIndex, toIndex } = body;
      if (fromIndex == null || toIndex == null) { res.writeHead(400); res.end(); return; }
      const [item] = state.slides.splice(fromIndex, 1);
      state.slides.splice(toIndex, 0, item);
      autosave();
      broadcast('stateChange', stateSnapshot());
      broadcast('slidesChange', state.slides);
      json(res, { ok: true });
    });
    return;
  }

  if (pathname === '/api/navigate' && method === 'POST') {
    readBody(req, body => {
      const { direction, index } = body;
      if (direction === 'next') {
        if (state.slides.length) state.currentIndex = (state.currentIndex + 1) % state.slides.length;
      } else if (direction === 'prev') {
        if (state.slides.length) state.currentIndex = (state.currentIndex - 1 + state.slides.length) % state.slides.length;
      } else if (typeof index === 'number') {
        state.currentIndex = Math.max(0, Math.min(index, state.slides.length - 1));
      }
      broadcast('stateChange', stateSnapshot());
      json(res, stateSnapshot());
    });
    return;
  }

  if (pathname === '/api/present' && method === 'POST') {
    readBody(req, body => {
      if (body.action === 'play') {
        state.isPresenting = true;
        state.startTime = Date.now();
      } else if (body.action === 'stop') {
        state.isPresenting = false;
        state.startTime = null;
        state.showSlideStrip = false;
        state.showQROverlay = false;
      }
      broadcast('stateChange', stateSnapshot());
      json(res, stateSnapshot());
    });
    return;
  }

  if (pathname === '/api/zoom' && method === 'POST') {
    readBody(req, body => {
      if (body.action === 'in') state.zoomLevel = Math.min(state.zoomLevel + 0.1, 5.0);
      else if (body.action === 'out') state.zoomLevel = Math.max(state.zoomLevel - 0.1, 0.3);
      else if (body.action === 'reset') state.zoomLevel = 1.0;
      broadcast('stateChange', stateSnapshot());
      json(res, stateSnapshot());
    });
    return;
  }

  if (pathname === '/api/scroll' && method === 'POST') {
    readBody(req, body => {
      broadcast('scroll', { dy: body.dy || 0 });
      json(res, { ok: true });
    });
    return;
  }

  if (pathname === '/api/toggle' && method === 'POST') {
    readBody(req, body => {
      if (body.target === 'slideStrip') state.showSlideStrip = !state.showSlideStrip;
      else if (body.target === 'qrOverlay') state.showQROverlay = !state.showQROverlay;
      broadcast('stateChange', stateSnapshot());
      json(res, stateSnapshot());
    });
    return;
  }

  if (pathname === '/api/file/save' && method === 'GET') {
    const txt = state.slides.map(s => {
      if (s.notes) return `${s.url}\t${s.notes.replace(/\t/g, ' ')}`;
      return s.url;
    }).join('\n') + '\n';
    res.writeHead(200, {
      'Content-Type': 'text/plain; charset=utf-8',
      'Content-Disposition': 'attachment; filename="presentation.txt"',
    });
    res.end(txt);
    return;
  }

  if (pathname === '/api/file/load' && method === 'POST') {
    readBody(req, body => {
      const lines = (body.content || '').split('\n').filter(l => l.trim());
      state.slides = lines.map(line => {
        const parts = line.split('\t');
        return {
          id: crypto.randomUUID(),
          url: parts[0] || '',
          notes: parts[1] || '',
          thumbnail: null,
        };
      });
      state.currentIndex = 0;
      autosave();
      broadcast('stateChange', stateSnapshot());
      broadcast('slidesChange', state.slides);
      json(res, { ok: true, count: state.slides.length });
    });
    return;
  }

  if (pathname === '/api/ip' && method === 'GET') {
    json(res, { ip: getLocalIP(), port: PORT });
    return;
  }

  // --- HTML pages ---
  const pages = {
    '/': 'editor.html',
    '/present': 'present.html',
    '/remote': 'remote.html',
    '/live': 'live.html',
  };

  if (pages[pathname]) {
    const filePath = path.join(__dirname, 'public', pages[pathname]);
    fs.readFile(filePath, 'utf8', (err, content) => {
      if (err) { res.writeHead(500); res.end('File not found'); return; }
      res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
      res.end(content);
    });
    return;
  }

  // Static files
  const staticPath = path.join(__dirname, 'public', pathname);
  fs.readFile(staticPath, (err, content) => {
    if (err) { res.writeHead(404); res.end('Not found'); return; }
    const ext = path.extname(pathname);
    const types = { '.js': 'application/javascript', '.css': 'text/css', '.html': 'text/html', '.png': 'image/png', '.jpg': 'image/jpeg', '.svg': 'image/svg+xml' };
    res.writeHead(200, { 'Content-Type': types[ext] || 'application/octet-stream' });
    res.end(content);
  });
});

server.listen(PORT, '0.0.0.0', () => {
  const ip = getLocalIP();
  console.log(`\n  Present is running!\n`);
  console.log(`  Editor:    http://localhost:${PORT}`);
  console.log(`  Present:   http://localhost:${PORT}/present`);
  console.log(`  Remote:    http://${ip}:${PORT}/remote`);
  console.log(`  Live:      http://${ip}:${PORT}/live\n`);
});

// --- Helpers ---
function json(res, data, status = 200) {
  res.writeHead(status, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify(data));
}

function readBody(req, cb) {
  let body = '';
  req.on('data', c => body += c);
  req.on('end', () => {
    try { cb(JSON.parse(body)); }
    catch { cb({}); }
  });
}
```

**Step 2: Verify server starts**

Run: `cd web-app && node server.js`
Expected: Console prints "Present is running!" with URLs

**Step 3: Commit**

```bash
git add web-app/server.js
git commit -m "feat: add Node.js server with state management, API routes, and SSE"
```

---

### Task 2: Editor Page — `public/editor.html`

**Files:**
- Create: `web-app/public/editor.html`

This is the main editing interface — equivalent to `ContentView.swift`. Split-view with sidebar (slide list with thumbnails, drag-to-reorder, +/- buttons) and detail panel (iframe preview + speaker notes editor).

**Step 1: Create the editor HTML**

See `web-app/public/editor.html` in implementation.

Key behaviors to replicate:
- Sidebar with numbered slides showing thumbnail + URL input
- Click to select → updates iframe preview
- Drag handle on slide number to reorder
- `+` button appends slide, `-` deletes selected
- Detail panel: iframe showing current URL + notes `<textarea>` below
- Toolbar: Open file, Save file, Zoom +/-/Reset, Play button
- Keyboard: `Ctrl+Shift+P` opens `/present` in new tab
- Auto-reconnects SSE on disconnect

**Step 2: Verify editor loads**

Run: Open `http://localhost:9123` in browser
Expected: Split-view editor with empty state and "Add a URL to get started" placeholder

**Step 3: Commit**

```bash
git add web-app/public/editor.html
git commit -m "feat: add editor page with sidebar, preview, notes, drag-reorder"
```

---

### Task 3: Presentation Page — `public/present.html`

**Files:**
- Create: `web-app/public/present.html`

Equivalent to `PresentationView` + `PresentationWindowController` in `PresentationWindow.swift`. Fullscreen iframe display with keyboard navigation and overlays.

**Step 1: Create the presentation HTML**

Key behaviors to replicate:
- Black background, full-viewport iframe
- Image URL detection → centered `<img>` on black instead of iframe
- Arrow keys (←/→), Space, Q for navigation
- `G` key toggles slide strip overlay (horizontal thumbnail bar at bottom)
- `L` key toggles QR code overlay (centered modal with QR + URL)
- Escape exits fullscreen
- Slide counter badge in bottom-right corner
- SSE-driven: responds to remote control commands in real-time
- Receives scroll events via SSE → `iframe.contentWindow.scrollBy()`

**Step 2: Verify presentation mode**

Run: Open `http://localhost:9123/present`, press F11 for fullscreen
Expected: Black screen with current slide iframe, arrow keys navigate

**Step 3: Commit**

```bash
git add web-app/public/present.html
git commit -m "feat: add presentation page with fullscreen, keyboard nav, overlays"
```

---

### Task 4: Remote Control Page — `public/remote.html`

**Files:**
- Create: `web-app/public/remote.html`

Equivalent to `htmlRemoteControl()` in `RemoteServer.swift:140-261`. Mobile-friendly dark interface.

**Step 1: Create the remote control HTML**

Key behaviors to replicate:
- Dark theme, mobile-optimized (`max-width: 400px`)
- Slide indicator: "Slide X of Y"
- Timer display (when presenting)
- Speaker notes display (when present)
- Large Prev/Next buttons
- Play/Stop buttons
- Touch scroll area (drag to scroll presentation page)
- Mouse scroll support for desktop testing
- Current URL display
- SSE-driven state updates (replaces 500ms polling)

**Step 2: Verify remote control**

Run: Open `http://localhost:9123/remote` on phone or browser
Expected: Dark control interface with buttons and slide indicator

**Step 3: Commit**

```bash
git add web-app/public/remote.html
git commit -m "feat: add mobile remote control page with notes, timer, scroll"
```

---

### Task 5: Live Audience View — `public/live.html`

**Files:**
- Create: `web-app/public/live.html`

Equivalent to `htmlLiveView()` in `RemoteServer.swift:265-322`. Read-only view that follows the presenter.

**Step 1: Create the live view HTML**

Key behaviors to replicate:
- Full-viewport iframe showing current slide
- SSE-driven (no polling needed — upgrade over Swift version)
- "Waiting for presentation..." placeholder when not presenting
- "Presentation paused" when stopped
- Slide counter badge in top-right
- Auto-follows presenter's current slide in real-time

**Step 2: Verify live view**

Run: Open `http://localhost:9123/live`
Expected: Shows "Waiting for presentation..." until Play is activated

**Step 3: Commit**

```bash
git add web-app/public/live.html
git commit -m "feat: add live audience view with SSE real-time sync"
```

---

### Task 6: Integration Testing & Documentation

**Files:**
- Create: `web-app/README.md`

**Step 1: Test all features end-to-end**

1. Start server: `node server.js`
2. Open editor: add 3 URLs, verify thumbnails appear
3. Drag to reorder slides
4. Add speaker notes to slide 2
5. Save to file, reload, open file — verify state restored
6. Press Ctrl+Shift+P → presentation opens in new tab
7. Arrow keys navigate, Q stops
8. Press G → slide strip overlay
9. Press L → QR overlay
10. Open `/remote` on phone → verify buttons, notes, timer
11. Use scroll area on remote → presentation page scrolls
12. Open `/live` → verify it follows presenter
13. Kill server, restart → verify autosave restored state

**Step 2: Write README**

Include: setup instructions, feature list, architecture overview, keyboard shortcuts, file format spec.

**Step 3: Commit**

```bash
git add web-app/README.md
git commit -m "docs: add README with setup, features, and architecture"
```

---

## Summary

| Task | File | Equivalent Swift File | Lines (est.) |
|------|------|-----------------------|-------------|
| 1 | `server.js` | `Slide.swift` + `RemoteServer.swift` + `PresentApp.swift` | ~200 |
| 2 | `public/editor.html` | `ContentView.swift` | ~400 |
| 3 | `public/present.html` | `PresentationWindow.swift` + `WebView.swift` | ~350 |
| 4 | `public/remote.html` | `RemoteServer.swift` (HTML portion) | ~250 |
| 5 | `public/live.html` | `RemoteServer.swift` (live HTML portion) | ~100 |
| 6 | `README.md` | — | ~80 |

**Total: 5 files + README, ~1380 lines, zero npm dependencies.**
