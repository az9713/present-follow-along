# Present — Web App

A cross-platform port of Simon Willison's [Present](https://simonwillison.net/2026/Feb/25/present/) macOS SwiftUI presentation app, rebuilt as a pure web application with zero npm dependencies.

Each slide is a URL. Build your presentation as a list of URLs, then present them fullscreen with keyboard navigation and mobile remote control.

## Quick Start

```bash
cd web-app
node server.js
```

Then open:

| Page | URL | Purpose |
|------|-----|---------|
| Editor | http://localhost:9123 | Add/edit/reorder slides |
| Present | http://localhost:9123/present | Fullscreen presentation |
| Remote | http://\<your-ip\>:9123/remote | Phone remote control |
| Live | http://\<your-ip\>:9123/live | Audience follow-along |

## Keyboard Shortcuts

### Editor
| Key | Action |
|-----|--------|
| Ctrl+Shift+P | Start presentation |
| Ctrl+O | Open file |
| Ctrl+S | Save file |
| Ctrl+= | Zoom in |
| Ctrl+- | Zoom out |
| Ctrl+0 | Reset zoom |

### Presentation
| Key | Action |
|-----|--------|
| Right Arrow / Space | Next slide |
| Left Arrow | Previous slide |
| Q | Quit presentation |
| G | Toggle slide strip |
| L | Toggle QR overlay |
| F | Toggle fullscreen |
| Escape | Exit fullscreen |

## File Format

Plain text, one URL per line. Optional tab-separated speaker notes:

```
https://example.com
https://simonwillison.net	This is Simon's blog
https://example.com/image.png
```

Compatible with the original Swift app's file format.

## Architecture

```
server.js              Node.js HTTP server (state, API, SSE, file serving)
public/
  editor.html          Split-view slide editor (sidebar + preview)
  present.html         Fullscreen presentation with overlays
  remote.html          Mobile remote control
  live.html            Read-only audience view
present-autosave.json  Auto-saved state (created automatically)
```

- **Zero dependencies** — only Node.js built-in modules
- **Server-Sent Events** for real-time sync (replaces SwiftUI's @Observable + NotificationCenter)
- **REST API** for all state mutations
- **Auto-persistence** to JSON file on every change

## Limitations

**Most major websites will not load in the iframe preview or presentation view.** Sites like GitHub, Reddit, Hacker News, Substack, TechCrunch, and Google set `X-Frame-Options` or `Content-Security-Policy` headers that block iframe embedding. This is a browser security feature — not a bug.

**What works well as slides:**
- Direct image URLs (`.png`, `.jpg`, `.gif`, `.svg`, `.webp`)
- Personal blogs and sites without iframe restrictions
- Documentation sites (many allow embedding)
- Your own hosted content

**What won't work:**
- Most major websites (GitHub, Reddit, HN, Twitter, Google, etc.)

The original Swift app doesn't have this limitation because `WKWebView` ignores `X-Frame-Options`. See `docs/FEATURE-MAPPING.md` for the full limitations analysis and workaround options.

## Requirements

- Node.js 18+ (for `crypto.randomUUID()`)
- Any modern browser
