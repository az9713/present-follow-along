// Present — zero-dependency Node.js server
// Port of Simon Willison's SwiftUI "Present" app
import http from 'http';
import fs from 'fs';
import path from 'path';
import os from 'os';
import crypto from 'crypto';
import { fileURLToPath } from 'url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const PORT = 9123;
const AUTOSAVE_PATH = path.join(__dirname, 'present-autosave.json');

// --- State (equivalent to PresentationState in Slide.swift) ---
const state = {
  slides: [],       // [{id, url, notes, thumbnail}]
  currentIndex: 0,
  isPresenting: false,
  zoomLevel: 1.0,
  startTime: null,
  showSlideStrip: false,
  showQROverlay: false,
};

// --- SSE (replaces NotificationCenter in RemoteServer.swift) ---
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

// --- Persistence (replaces UserDefaults in Slide.swift:76-81) ---
function autosave() {
  const data = { slides: state.slides.map(s => ({ url: s.url, notes: s.notes, thumbnail: s.thumbnail })) };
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

// --- Network (replaces getifaddrs() in PresentationWindow.swift:175-196) ---
function getLocalIP() {
  const nets = os.networkInterfaces();
  for (const name of Object.keys(nets)) {
    for (const net of nets[name]) {
      if (net.family === 'IPv4' && !net.internal) return net.address;
    }
  }
  return 'localhost';
}

autoload();

// --- HTTP Server (replaces NWListener in RemoteServer.swift:14-31) ---
const server = http.createServer((req, res) => {
  const parsed = new URL(req.url, `http://localhost:${PORT}`);
  const pathname = parsed.pathname;
  const method = req.method;

  // CORS
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
  if (method === 'OPTIONS') { res.writeHead(204); res.end(); return; }

  // --- SSE endpoint ---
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

  // --- API: state ---
  if (pathname === '/api/state' && method === 'GET') {
    return json(res, stateSnapshot());
  }

  // --- API: slides CRUD ---
  if (pathname === '/api/slides' && method === 'GET') {
    return json(res, state.slides);
  }

  if (pathname === '/api/slides' && method === 'POST') {
    return readBody(req, body => {
      const slide = {
        id: crypto.randomUUID(),
        url: body.url || 'https://example.com',
        notes: body.notes || '',
        thumbnail: null,
      };
      if (typeof body.index === 'number' && body.index >= 0 && body.index <= state.slides.length) {
        state.slides.splice(body.index, 0, slide);
      } else {
        state.slides.push(slide);
      }
      state.currentIndex = state.slides.length - 1;
      autosave();
      broadcast('stateChange', stateSnapshot());
      broadcast('slidesChange', state.slides);
      json(res, slide, 201);
    });
  }

  if (pathname.startsWith('/api/slides/') && method === 'PUT') {
    const id = pathname.split('/')[3];
    return readBody(req, body => {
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
    return json(res, { ok: true });
  }

  // --- API: reorder (replaces .draggable/.dropDestination in ContentView.swift:54-68) ---
  if (pathname === '/api/reorder' && method === 'POST') {
    return readBody(req, body => {
      const { fromIndex, toIndex } = body;
      if (fromIndex == null || toIndex == null) { res.writeHead(400); res.end(); return; }
      const [item] = state.slides.splice(fromIndex, 1);
      state.slides.splice(toIndex, 0, item);
      autosave();
      broadcast('stateChange', stateSnapshot());
      broadcast('slidesChange', state.slides);
      json(res, { ok: true });
    });
  }

  // --- API: navigation (replaces goToNext/goToPrevious in Slide.swift:62-69) ---
  if (pathname === '/api/navigate' && method === 'POST') {
    return readBody(req, body => {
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
  }

  // --- API: present control (replaces .remotePlay/.remoteStop notifications) ---
  if (pathname === '/api/present' && method === 'POST') {
    return readBody(req, body => {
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
  }

  // --- API: zoom (replaces zoomIn/zoomOut/zoomReset in Slide.swift:72-74) ---
  if (pathname === '/api/zoom' && method === 'POST') {
    return readBody(req, body => {
      if (body.action === 'in') state.zoomLevel = Math.min(state.zoomLevel + 0.1, 5.0);
      else if (body.action === 'out') state.zoomLevel = Math.max(state.zoomLevel - 0.1, 0.3);
      else if (body.action === 'reset') state.zoomLevel = 1.0;
      broadcast('stateChange', stateSnapshot());
      json(res, stateSnapshot());
    });
  }

  // --- API: scroll (replaces .remoteScroll notification in WebView.swift:82-91) ---
  if (pathname === '/api/scroll' && method === 'POST') {
    return readBody(req, body => {
      broadcast('scroll', { dy: body.dy || 0 });
      json(res, { ok: true });
    });
  }

  // --- API: toggle overlays ---
  if (pathname === '/api/toggle' && method === 'POST') {
    return readBody(req, body => {
      if (body.target === 'slideStrip') state.showSlideStrip = !state.showSlideStrip;
      else if (body.target === 'qrOverlay') state.showQROverlay = !state.showQROverlay;
      broadcast('stateChange', stateSnapshot());
      json(res, stateSnapshot());
    });
  }

  // --- API: file save (replaces saveToFile in Slide.swift:100-113) ---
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

  // --- API: file load (replaces loadFromFile in Slide.swift:85-98) ---
  if (pathname === '/api/file/load' && method === 'POST') {
    return readBody(req, body => {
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
  }

  // --- API: check iframe embedding for all slides ---
  if (pathname === '/api/check-urls' && method === 'GET') {
    const results = [];
    const checks = state.slides.map((slide, i) => {
      return checkIframeAllowed(slide.url).then(result => {
        results[i] = { id: slide.id, url: slide.url, ...result };
      });
    });
    Promise.all(checks).then(() => json(res, results));
    return;
  }

  // --- API: network info ---
  if (pathname === '/api/ip' && method === 'GET') {
    return json(res, { ip: getLocalIP(), port: PORT });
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
      if (err) { res.writeHead(500); res.end('File not found: ' + filePath); return; }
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
    const types = {
      '.js': 'application/javascript', '.css': 'text/css', '.html': 'text/html',
      '.png': 'image/png', '.jpg': 'image/jpeg', '.svg': 'image/svg+xml', '.ico': 'image/x-icon',
    };
    res.writeHead(200, { 'Content-Type': types[ext] || 'application/octet-stream' });
    res.end(content);
  });
});

server.listen(PORT, '0.0.0.0', () => {
  const ip = getLocalIP();
  console.log('');
  console.log('  Present is running!');
  console.log('');
  console.log(`  Editor:    http://localhost:${PORT}`);
  console.log(`  Present:   http://localhost:${PORT}/present`);
  console.log(`  Remote:    http://${ip}:${PORT}/remote`);
  console.log(`  Live:      http://${ip}:${PORT}/live`);
  console.log('');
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

// Check if a URL allows iframe embedding by inspecting response headers
async function checkIframeAllowed(url) {
  // Image URLs are always embeddable (rendered as <img>, not iframe)
  const lower = url.toLowerCase().split('?')[0];
  if (/\.(png|gif|jpg|jpeg|webp|svg)$/.test(lower)) {
    return { allowed: true, reason: 'Image URL — rendered directly' };
  }

  try {
    const resolved = url.startsWith('http') ? url : `https://${url}`;
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 10000);

    const resp = await fetch(resolved, {
      method: 'HEAD',
      redirect: 'follow',
      signal: controller.signal,
      headers: { 'User-Agent': 'Present/1.0 (iframe-check)' },
    });
    clearTimeout(timeout);

    const xfo = (resp.headers.get('x-frame-options') || '').toUpperCase();
    const csp = resp.headers.get('content-security-policy') || '';

    // Check X-Frame-Options
    if (xfo === 'DENY' || xfo === 'SAMEORIGIN') {
      return { allowed: false, reason: `X-Frame-Options: ${xfo}` };
    }

    // Check CSP frame-ancestors
    const faMatch = csp.match(/frame-ancestors\s+([^;]+)/);
    if (faMatch) {
      const ancestors = faMatch[1].trim();
      if (ancestors === "'none'" || ancestors === "'self'" ||
          (!ancestors.includes('*') && !ancestors.includes('localhost'))) {
        return { allowed: false, reason: `CSP frame-ancestors: ${ancestors.substring(0, 60)}` };
      }
    }

    return { allowed: true, reason: 'No iframe restrictions detected' };
  } catch (e) {
    return { allowed: null, reason: `Check failed: ${e.message.substring(0, 50)}` };
  }
}
