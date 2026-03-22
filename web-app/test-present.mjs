// Test the Present web app — pure Node.js, no browser needed
// Tests the server API + verifies the HTML pages load
// Run: node test-present.mjs  (with server running)

const BASE = 'http://localhost:9123';

async function api(path, method = 'GET', body = null) {
  const opts = { method, headers: { 'Content-Type': 'application/json' } };
  if (body) opts.body = JSON.stringify(body);
  const res = await fetch(BASE + path, opts);
  if (path === '/api/file/save') return res.text();
  if (res.headers.get('content-type')?.includes('json')) return res.json();
  return res.text();
}

let passed = 0, failed = 0;
function check(name, condition) {
  if (condition) { console.log(`  PASS: ${name}`); passed++; }
  else { console.log(`  FAIL: ${name}`); failed++; }
}

async function test() {
  console.log('Testing Present web app at', BASE);

  // --- Test 1: Server is running ---
  console.log('\n--- Test 1: Server health ---');
  const state0 = await api('/api/state');
  check('Server responds', state0 && typeof state0.slideCount === 'number');

  // --- Test 2: Clear and add slides ---
  console.log('\n--- Test 2: Slide CRUD ---');
  // Clear existing
  const existing = await api('/api/slides');
  for (const s of existing) await api('/api/slides/' + s.id, 'DELETE');

  const cleared = await api('/api/state');
  check('Cleared all slides', cleared.slideCount === 0);

  // Add 3 slides
  const s1 = await api('/api/slides', 'POST', { url: 'https://en.wikipedia.org/wiki/Node.js', notes: 'Slide 1 notes' });
  const s2 = await api('/api/slides', 'POST', { url: 'https://example.com', notes: 'Slide 2 notes' });
  const s3 = await api('/api/slides', 'POST', { url: 'https://upload.wikimedia.org/test.jpg', notes: 'Image slide' });

  const afterAdd = await api('/api/state');
  check('Added 3 slides', afterAdd.slideCount === 3);
  check('Slide 1 has correct URL', s1.url === 'https://en.wikipedia.org/wiki/Node.js');
  check('Slide 1 has notes', s1.notes === 'Slide 1 notes');

  // --- Test 3: Navigation ---
  console.log('\n--- Test 3: Navigation (arrow key equivalent) ---');
  await api('/api/navigate', 'POST', { index: 0 });
  let st = await api('/api/state');
  check('Navigate to index 0', st.currentIndex === 0);
  check('Current URL is slide 1', st.currentURL === 'https://en.wikipedia.org/wiki/Node.js');

  // Next (equivalent to ArrowRight)
  await api('/api/navigate', 'POST', { direction: 'next' });
  st = await api('/api/state');
  check('Next -> index 1', st.currentIndex === 1);
  check('Current URL is slide 2', st.currentURL === 'https://example.com');

  // Next again
  await api('/api/navigate', 'POST', { direction: 'next' });
  st = await api('/api/state');
  check('Next -> index 2', st.currentIndex === 2);

  // Next wraps around
  await api('/api/navigate', 'POST', { direction: 'next' });
  st = await api('/api/state');
  check('Next wraps to index 0', st.currentIndex === 0);

  // Prev (equivalent to ArrowLeft)
  await api('/api/navigate', 'POST', { direction: 'prev' });
  st = await api('/api/state');
  check('Prev wraps to index 2', st.currentIndex === 2);

  // Prev again
  await api('/api/navigate', 'POST', { direction: 'prev' });
  st = await api('/api/state');
  check('Prev -> index 1', st.currentIndex === 1);

  // --- Test 4: Play/Stop ---
  console.log('\n--- Test 4: Presentation play/stop ---');
  await api('/api/present', 'POST', { action: 'play' });
  st = await api('/api/state');
  check('Play sets isPresenting=true', st.isPresenting === true);
  check('Timer starts (elapsedTime >= 0)', st.elapsedTime >= 0);

  await api('/api/present', 'POST', { action: 'stop' });
  st = await api('/api/state');
  check('Stop sets isPresenting=false', st.isPresenting === false);

  // --- Test 5: Zoom ---
  console.log('\n--- Test 5: Zoom controls ---');
  await api('/api/zoom', 'POST', { action: 'reset' });
  st = await api('/api/state');
  check('Zoom reset = 1.0', Math.abs(st.zoomLevel - 1.0) < 0.01);

  await api('/api/zoom', 'POST', { action: 'in' });
  st = await api('/api/state');
  check('Zoom in = 1.1', Math.abs(st.zoomLevel - 1.1) < 0.01);

  await api('/api/zoom', 'POST', { action: 'out' });
  await api('/api/zoom', 'POST', { action: 'out' });
  st = await api('/api/state');
  check('Zoom out twice = 0.9', Math.abs(st.zoomLevel - 0.9) < 0.01);

  // --- Test 6: Reorder ---
  console.log('\n--- Test 6: Drag-to-reorder ---');
  await api('/api/navigate', 'POST', { index: 0 });
  const before = await api('/api/slides');
  const firstURL = before[0].url;
  const lastURL = before[2].url;

  await api('/api/reorder', 'POST', { fromIndex: 0, toIndex: 2 });
  const after = await api('/api/slides');
  check('Reorder: first moved to last', after[2].url === firstURL);
  check('Reorder: last moved up', after[1].url === lastURL);

  // --- Test 7: Update slide ---
  console.log('\n--- Test 7: Update slide ---');
  const slides = await api('/api/slides');
  await api('/api/slides/' + slides[0].id, 'PUT', { url: 'https://updated.com', notes: 'Updated notes' });
  const updated = await api('/api/slides');
  check('URL updated', updated[0].url === 'https://updated.com');
  check('Notes updated', updated[0].notes === 'Updated notes');

  // --- Test 8: Delete slide ---
  console.log('\n--- Test 8: Delete slide ---');
  await api('/api/slides/' + slides[0].id, 'DELETE');
  const afterDel = await api('/api/state');
  check('Delete reduces count', afterDel.slideCount === 2);

  // --- Test 9: File save/load ---
  console.log('\n--- Test 9: File I/O ---');
  const saved = await api('/api/file/save');
  check('Save returns text', saved.includes('example.com') || saved.includes('wikipedia'));

  await api('/api/file/load', 'POST', { content: 'https://a.com\tNote A\nhttps://b.com\nhttps://c.com\tNote C\n' });
  const loaded = await api('/api/state');
  check('Load creates 3 slides', loaded.slideCount === 3);
  const loadedSlides = await api('/api/slides');
  check('Tab-separated notes parsed', loadedSlides[0].notes === 'Note A');
  check('Missing notes = empty string', loadedSlides[1].notes === '');
  check('Third slide has notes', loadedSlides[2].notes === 'Note C');

  // --- Test 10: HTML pages load ---
  console.log('\n--- Test 10: HTML pages serve ---');
  const editor = await fetch(BASE + '/').then(r => r.text());
  check('Editor HTML loads', editor.includes('Present') && editor.includes('slide-list'));

  const present = await fetch(BASE + '/present').then(r => r.text());
  check('Present HTML loads', present.includes('slideContainer') && present.includes('ArrowRight'));

  const remote = await fetch(BASE + '/remote').then(r => r.text());
  check('Remote HTML loads', remote.includes('Present Remote') && remote.includes('Prev'));

  const live = await fetch(BASE + '/live').then(r => r.text());
  check('Live HTML loads', live.includes('Present — Live') && live.includes('Waiting'));

  // --- Test 11: Verify keyboard handler exists in present.html ---
  console.log('\n--- Test 11: Keyboard handler in present.html ---');
  check('Has window keydown listener', present.includes("window.addEventListener('keydown'"));
  check('Has inputOverlay element', present.includes('inputOverlay'));
  check('Has tabindex on overlay', present.includes('tabindex'));
  check('Has focus interval', present.includes('setInterval'));
  check('Handles ArrowRight', present.includes("'ArrowRight'"));
  check('Handles ArrowLeft', present.includes("'ArrowLeft'"));
  check('Handles Space', present.includes("' '"));
  check('Handles Q key', present.includes("'q'") || present.includes("'Q'"));

  // --- Summary ---
  console.log(`\n========== RESULTS ==========`);
  console.log(`  ${passed} passed, ${failed} failed`);
  if (failed === 0) console.log('  ALL TESTS PASSED!');
  else console.log('  SOME TESTS FAILED');
}

test().catch(e => {
  console.error('Test crashed:', e.message);
  process.exit(1);
});
