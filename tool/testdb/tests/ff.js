// Helpers for driving the Flutter web app through its accessibility tree.
const { chromium } = require('playwright');
const BASE = 'http://localhost:8080';
async function open(route, width = 360, height = 800, opts = {}) {
  const b = opts.browser || await chromium.launch();
  const ctx = opts.context || await b.newContext({ viewport: { width, height }, deviceScaleFactor: 1, ...(opts.ctx || {}) });
  const p = await ctx.newPage();
  p.errors = [];
  p.on('pageerror', e => p.errors.push(String(e)));
  p.on('console', m => { if (m.type() === 'error' && !/favicon/.test(m.text())) p.errors.push(m.text()); });
  await p.goto(BASE + route, { waitUntil: 'networkidle' });
  await p.waitForTimeout(1500);
  await enable(p);
  return { b, ctx, p };
}
async function enable(p) {
  await p.evaluate(() => {
    const el = document.querySelector('flt-semantics-placeholder');
    if (el) el.click();
  });
  await p.waitForTimeout(800);
}
// Find a semantics node by its accessible name (substring or regex).
function node(p, name) {
  return p.locator('flt-semantics').filter({ has: p.locator(':scope') }).locator(`xpath=self::*[@aria-label or text()]`)
    .and(p.locator(`[aria-label*="${name}"], flt-semantics:text("${name}")`)).first();
}
async function tap(p, name, { exact = false, nth = 0 } = {}) {
  const loc = exact ? p.getByRole('button', { name, exact: true }) : p.getByRole('button', { name });
  const n = await loc.count();
  if (n > nth) { await loc.nth(nth).dispatchEvent('click'); await p.waitForTimeout(700); return true; }
  const any = p.getByText(name, { exact }).nth(nth);
  if (await any.count()) { await any.dispatchEvent('click'); await p.waitForTimeout(700); return true; }
  const sem = p.locator(`flt-semantics[aria-label*="${name}"], flt-semantics[role="menuitem"]:has-text("${name}"), flt-semantics:text-is("${name}")`);
  if (await sem.count() > nth) { await sem.nth(nth).dispatchEvent('click'); await p.waitForTimeout(700); return true; }
  throw new Error('not found: ' + name);
}
// Scrolls down step by step until a button or text is found, then taps it.
async function tapScroll(p, name, opts = {}) {
  for (let i = 0; i < 12; i++) {
    try { return await tap(p, name, opts); } catch (e) {
      await p.mouse.move(200, 400); await p.mouse.wheel(0, 500); await p.waitForTimeout(500);
    }
  }
  throw new Error('not found after scrolling: ' + name);
}
async function text(p) {
  return (await p.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics').forEach(e => {
      const label = e.getAttribute('aria-label') || '';
      let own = '';
      e.childNodes.forEach(c => { if (c.nodeType === 3) own += c.textContent; else if (c.tagName && /^(span|h[1-6])$/.test(c.tagName.toLowerCase())) own += c.textContent; });
      const t = (label + ' ' + own).trim();
      if (t) out.push(t);
    });
    return out;
  })).join(' | ');
}
async function shot(p, file) { await p.screenshot({ path: file }); }
module.exports = { open, enable, tap, tapScroll, text, shot, node };
