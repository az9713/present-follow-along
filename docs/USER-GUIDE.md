# Present Web App — User Guide

## What is Present?

Present is a presentation tool where **each slide is a URL**. Instead of designing slides in PowerPoint or Google Slides, you give it a list of web page URLs and it displays them fullscreen, one at a time, as you press arrow keys.

It's built for developers and technical speakers who give talks by showing code repos, documentation pages, blog posts, and live demos. Instead of screenshotting those into PowerPoint (where they go stale), you present the real, live web pages.

**Present is NOT:**
- A slide designer — no templates, text formatting, or animations
- A replacement for PowerPoint/Keynote — no bullet points or transitions
- A screen recorder — it shows live web pages, not recordings

**Present IS:**
- A web browser in fullscreen that you step through like a slideshow
- A way to organize URLs into a presentation sequence
- Controllable from your phone via a mobile remote

---

## For the Presenter

### 1. Prepare your presentation

Create a plain text file (e.g., `my-talk.txt`) with one URL per line. Optionally add speaker notes after a tab character:

```
https://en.wikipedia.org/wiki/Large_language_model	Introduce LLMs here
https://docs.python.org/3/	Show Python docs
https://i.imgur.com/example.png	Architecture diagram
```

**Important: Not all websites work.** Many major sites block being embedded. See "Which URLs Work" below, and use the **Check** button in the editor to verify before presenting.

### 2. Start the server

Open a terminal and run:

```
cd path/to/web-app
node server.js
```

You'll see:

```
  Present is running!

  Editor:    http://localhost:9123
  Present:   http://localhost:9123/present
  Remote:    http://192.168.1.99:9123/remote
  Live:      http://192.168.1.99:9123/live
```

Note the IP address shown (e.g., `192.168.1.99`) — you'll need this for your phone and audience.

If you see `EADDRINUSE`, a previous server is still running. Kill it first:
```
taskkill /F /IM node.exe    (Windows)
killall node                (Mac/Linux)
```

### 3. Load your slides

1. Open `http://localhost:9123` in your browser
2. Click **Open** in the toolbar (top-left of sidebar)
3. Select your `.txt` file
4. Your slides appear in the sidebar with a live preview on the right

You can also build your presentation directly in the editor:
- Click **+** (bottom-left) to add a slide
- Type or paste a URL in the input field
- Click a slide to preview it
- Drag the slide number to reorder
- Click **-** to remove the selected slide

### 4. Check your URLs

Click the yellow **Check** button in the toolbar. The server will test each URL and show:

- Green **"embeddable"** — this URL will display correctly
- Red **"BLOCKED — won't display"** — this site blocks iframe embedding; replace it with a different URL
- Grey **"check failed"** — couldn't reach the site (timeout or network error)

A banner appears at the top:
- Green: "All N URLs can be embedded. You're good to go!"
- Red: "Warning: N of M URLs will not display (iframe blocked)"

**Do this before your talk** to avoid surprises during the presentation.

### 5. Add speaker notes

Click any slide in the sidebar. In the **Speaker Notes** panel at the bottom of the screen, type your notes. These notes are:
- **Visible** on the remote control (your phone) — so you can read them while presenting
- **NOT visible** on the presentation screen — your audience never sees them

### 6. Save your presentation

- Click **Save** in the toolbar to download a `.txt` file
- Your slides are also auto-saved — if the server restarts, your last session is restored automatically

### 7. Start presenting

**Option A — From the editor:**
- Click the green **Play** button (far right of toolbar), or press `Ctrl+Shift+P`
- A new tab opens with the presentation

If the sidebar is too narrow to see the Play button, either widen the sidebar by dragging its right edge, or use the keyboard shortcut `Ctrl+Shift+P`.

**Option B — Navigate directly:**
- Open `http://localhost:9123/present` in a new tab

**Option C — From your phone:**
- Open the remote control (see step 8)
- Tap the green **Play** button

Once in the presentation tab:
- Press **F** to go fullscreen — this is what your audience sees on the projector
- The current web page fills the entire screen
- A hint bar at the top briefly shows keyboard shortcuts, then fades away

### 8. Navigate during the presentation

**From the keyboard:**

| Key | Action |
|-----|--------|
| **→** (Right arrow) | Next slide |
| **←** (Left arrow) | Previous slide |
| **Space** | Next slide |
| **Q** | Stop presentation |
| **F** | Toggle fullscreen |
| **G** | Show/hide slide strip (thumbnail bar at bottom) |
| **L** | Show/hide QR code overlay for audience |
| **Escape** | Exit fullscreen (but stay on presentation page) |

**From your phone:** Tap **Next** or **Prev** on the remote control.

Navigation wraps around — pressing Next on the last slide goes back to slide 1.

**Note:** The presentation is not a slideshow that auto-advances. Each slide stays on screen until you manually press an arrow key. Think of it as a web browser in fullscreen that you step through.

### 9. Control from your phone

Open your phone's browser and type the remote URL. But first you need to know your laptop's IP address.

**How to find your IP address (do this BEFORE the talk, while setting up):**

The server prints it when it starts:
```
  Present is running!

  Remote:    http://192.168.1.99:9123/remote   ← this is the URL for your phone
```

If you missed it, find your IP from a terminal:
- **Windows:** `ipconfig` → look for "IPv4 Address" under your Wi-Fi adapter
- **Mac:** `ifconfig en0` → look for "inet"
- **Linux:** `hostname -I`

**Tip for the talk:** Before you go on stage, type the remote URL into your phone and bookmark it, or write it on a sticky note. You don't want to be hunting for an IP address while the audience watches.

Example: if your IP is `192.168.1.99`, type this into your phone's browser:
```
http://192.168.1.99:9123/remote
```

**Important:**
- `localhost` only works on the laptop itself — it will NOT work on your phone
- Your phone and laptop must be on the **same Wi-Fi network**
- Conference/hotel Wi-Fi sometimes isolates devices from each other (called "client isolation"). If the remote doesn't connect, try using a personal hotspot instead
- If it doesn't connect on your home Wi-Fi, Windows Firewall may be blocking Node.js — see "Allowing Node.js Through Windows Firewall" below

**What you see on the remote control:**

```
┌─────────────────────────┐
│     Present Remote      │
│                         │
│   ● Slide 3 of 8       │
│      ⏱ 4:32            │
│                         │
│  ┌───────────────────┐  │
│  │ Your speaker notes│  │
│  │ appear here...    │  │
│  └───────────────────┘  │
│                         │
│  [← Prev]  [Next →]    │
│  [▶ Play]  [■ Stop]    │
│                         │
│  ┌───────────────────┐  │
│  │ ↕ Drag to scroll  │  │
│  │   page            │  │
│  └───────────────────┘  │
│                         │
│  https://current.url    │
└─────────────────────────┘
```

- **Status dot** (● green = presenting, ● grey = not presenting)
- **Slide indicator** — which slide you're on and how many total
- **Timer** — elapsed time since you started presenting
- **Speaker notes** — your notes for the current slide (scrollable if long)
- **Prev/Next** — advance or go back
- **Play/Stop** — start or end the presentation
- **Scroll area** — drag your finger up/down to scroll the current web page on the big screen (useful for long pages that extend below the fold)
- **Current URL** — shows what page is being displayed

### 10. Let audience follow along

During your presentation, press **L** to show a QR code overlay. This displays a URL like `http://192.168.1.99:9123/live` that audience members can type into their phones.

Alternatively, share the URL verbally or on a slide before you begin:
```
http://<your-ip>:9123/live
```

The audience view automatically follows whichever slide you're on.

**Note:** The QR code displayed is a visual pattern, not a standards-compliant scannable QR code. Audience members should type the URL manually.

---

## For the Audience

### Following along on your device

The presenter will share a URL — either verbally, on a slide, or via a QR-like code displayed on screen. It looks like:

```
http://192.168.1.99:9123/live
```

The numbers will be different for each presenter — type exactly what they show you.

**Step by step:**
1. Make sure you're connected to the **same Wi-Fi network** as the presenter (ask them which network if unsure)
2. Open your phone's browser (Safari, Chrome, etc.)
3. Type the URL the presenter shared — all of it, including `http://` and the port `:9123`
4. You'll see whatever slide the presenter is showing
5. When they advance slides, your screen updates automatically
6. You don't need to press anything — just watch

**If it doesn't work:**
- Double-check you typed the URL exactly, including `http://` (not `https://`)
- Make sure you're on the same Wi-Fi — conference Wi-Fi sometimes has "client isolation" that blocks device-to-device connections
- Try connecting to a different Wi-Fi or ask the presenter for their phone's hotspot

### What you see

- The current slide fills your screen
- A small counter in the top-right shows the slide number (e.g., "3/8")
- When the presentation hasn't started: "Waiting for presentation..."
- When the presenter pauses: "Presentation paused"

### What you cannot do

- You **cannot advance slides** — only the presenter controls navigation
- You **cannot see speaker notes** — those are private to the presenter
- You **cannot interact** with the web pages — they display in a read-only view
- You **cannot change the zoom** — the presenter controls zoom level

---

## Which URLs Work as Slides

### Will work (verified)

| Type | Examples |
|------|---------|
| Wikipedia | `https://en.wikipedia.org/wiki/...` |
| Python docs | `https://docs.python.org/3/...` |
| Simon Willison's blog | `https://simonwillison.net/...` |
| Paul Graham essays | `https://paulgraham.com/...` |
| JSONPlaceholder | `https://jsonplaceholder.typicode.com/` |
| example.com | `https://example.com/` |
| Direct image URLs | Any URL ending in `.png`, `.jpg`, `.gif`, `.svg`, `.webp` |
| Your own websites | Unless you've set X-Frame-Options headers |
| Many personal blogs | Sites on custom domains without iframe restrictions |

### Will NOT work (verified)

| Site | Why |
|------|-----|
| GitHub | Blocks iframe embedding |
| Reddit | Blocks iframe embedding |
| Hacker News | Blocks iframe embedding |
| Twitter / X | Blocks iframe embedding |
| Google | Blocks iframe embedding |
| Substack | Blocks iframe embedding |
| TechCrunch | Blocks iframe embedding |
| MDN Web Docs | Blocks iframe embedding (`X-Frame-Options: DENY`) |
| W3Schools | Blocks iframe embedding (`CSP frame-ancestors: 'self'`) |
| Most major websites | Security headers prevent embedding |

These sites set security headers that tell browsers not to load them inside iframes. This is a browser security feature — there is no way around it in a web app.

### How to tell if a site works

1. **Quick check:** Add the URL as a slide and look at the preview in the editor. If you see a broken page icon or a blank frame, it won't work.
2. **Batch check:** Click the yellow **Check** button in the editor toolbar. It scans all your URLs at once and marks each one green (works) or red (blocked).

---

## Editor Keyboard Shortcuts

| Key | Action |
|-----|--------|
| Ctrl+Shift+P | Start presentation (opens in new tab) |
| Ctrl+O | Open presentation file |
| Ctrl+S | Save presentation file |
| Ctrl+= | Zoom in |
| Ctrl+- | Zoom out |
| Ctrl+0 | Reset zoom to 100% |

---

## Troubleshooting

| Problem | Solution |
|---------|----------|
| **Phone can't reach the remote** | Use your PC's IP address (shown at server startup), not `localhost`. Both devices must be on the same Wi-Fi. |
| **Phone still can't connect** | Windows Firewall is blocking Node.js. See "Allowing Node.js Through Windows Firewall" below. |
| **Slide shows broken page icon** | The website blocks iframe embedding. Click **Check** in the toolbar to verify, then replace blocked URLs. |
| **Arrow keys don't work in presentation** | Click anywhere on the presentation page to give it focus, then try again. If it still doesn't work, press **Tab** once and then try arrow keys. |
| **Server won't start: "EADDRINUSE"** | A previous instance is still running. Run `taskkill /F /IM node.exe` (Windows) or `killall node` (Mac/Linux), then try again. |
| **Slides from last session are gone** | Check if `present-autosave.json` exists in the `web-app` folder. If the server was started from a different directory, autosave may be in a different location. |
| **QR code won't scan** | The built-in QR generator produces a visual pattern, not a scannable QR code. Share the URL verbally or type it manually. |
| **Remote page keeps spinning in Chrome** | Normal behavior. The remote page uses Server-Sent Events (SSE), which keeps a connection open. Chrome shows the tab spinner because the connection never "finishes." The page content loads and works correctly despite the spinner. |
| **Play button not visible** | The sidebar may be too narrow. Drag the right edge of the sidebar to make it wider, or press `Ctrl+Shift+P`. |
| **Can't see presenter notes** | Notes only appear on the `/remote` page (your phone). They never appear on the `/present` page (what the audience sees). |

---

## Allowing Node.js Through Windows Firewall

If your phone or other devices can't reach the server, Windows Firewall is likely blocking Node.js from accepting network connections.

### Step-by-step (GUI)

1. Open **Windows Settings**
2. Go to **Privacy & security** → **Windows Security** → **Firewall & network protection**
3. Click **Allow an app through firewall**
4. Click the **Change settings** button at the top (it has a shield icon) — this requires admin permission. A UAC prompt will appear; click **Yes**.
5. If `node.exe` is already in the list: check both **Private** and **Public** boxes next to it
6. If `node.exe` is NOT in the list:
   - Click **Allow another app** at the bottom
   - Click **Browse**
   - Navigate to your Node.js executable (likely `C:\nvm4w\nodejs\node.exe` or `C:\Program Files\nodejs\node.exe`)
   - Click **Add**
   - Check both **Private** and **Public**

**If the "Change settings" button is greyed out:** You don't have admin rights on this machine. Use the command-line method below instead.

### Step-by-step (command line — requires admin)

Right-click the Start button → select **Terminal (Admin)** or **PowerShell (Admin)**, then run:

```
netsh advfirewall firewall add rule name="Node.js" dir=in action=allow program="C:\nvm4w\nodejs\node.exe" enable=yes
```

If your `node.exe` is in a different location, find it by running `where node` in a regular terminal, then adjust the path above.

### Verify it worked

After allowing Node.js through the firewall:
1. Restart the server: `node server.js`
2. On your phone, open `http://<your-ip>:9123/remote`
3. You should see the Present Remote control interface

---

## Quick Reference Card

```
EDITOR (http://localhost:9123)
  Open/Save/Check     — toolbar buttons (top-left)
  +/- slides          — bottom-left buttons
  Play                — green button (top-right) or Ctrl+Shift+P
  Notes               — panel below preview

PRESENTATION (http://localhost:9123/present)
  → or Space          — next slide
  ←                   — previous slide
  F                   — toggle fullscreen
  G                   — slide strip overlay
  L                   — QR code overlay
  Q                   — stop presenting

REMOTE (http://<ip>:9123/remote)
  Shows: slide number, timer, notes
  Buttons: Prev, Next, Play, Stop
  Scroll area: drag to scroll presentation page

LIVE (http://<ip>:9123/live)
  Read-only audience view — auto-follows presenter
```
