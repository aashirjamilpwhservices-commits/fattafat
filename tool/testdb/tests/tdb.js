// Shared helpers for tests on the test database through the test gateway.
const { chromium } = require('playwright'); const osm = require('./osm_mock'); const ff = require('./ff');
const { toTestDb } = require('../route');
const fs = require('fs'); const { execFileSync } = require('child_process');
const URL0 = JSON.parse(fs.readFileSync(require('path').join(__dirname, '../../../env.json'), 'utf8')).SUPABASE_URL;
const seed = () => JSON.parse(fs.readFileSync('/var/lib/ff-testdb/seed.json', 'utf8'));
const sql = q => execFileSync('psql', ['-X', '-At', '-h', '/var/lib/ff-testdb/sock', '-p', '54329', '-U', 'postgres', '-d', 'fattafat', '-c', q]).toString().trim();
const BASE = process.env.BASE || 'http://localhost:8080';
const res = []; const ok = (n, v, x = '') => { res.push(!!v); console.log(v ? 'PASS' : 'FAIL', n, x === undefined ? '' : String(x).slice(0, 200)); };
const done = () => { console.log(`\n${res.filter(Boolean).length} passed, ${res.filter(v => !v).length} failed`); };
async function context(b, w = 390, h = 844, opts = {}) {
  const ctx = await b.newContext({ viewport: { width: w, height: h }, ...opts });
  await osm.install(ctx); const calls = await toTestDb(ctx, URL0); ctx.calls = calls; return ctx;
}
async function go(p, path, wait = 1500) {
  await p.goto(BASE + path, { waitUntil: 'networkidle' }).catch(() => {});
  await p.waitForFunction(() => window.ffUsable, null, { timeout: 60000 }); await p.waitForTimeout(wait); await ff.enable(p);
}
async function text(p) { return (await p.locator('flt-semantics').allInnerTexts()).join(' | ') + ' ' + (await p.locator('body').ariaSnapshot().catch(() => '')); }
async function fill(p, re, v) { const t = p.getByRole('textbox', { name: re }).first(); await t.click({ force: true }); await p.keyboard.press('Control+A'); await p.keyboard.press('Backspace'); if (v) await p.keyboard.type(v); await p.waitForTimeout(150); }
async function adminLogin(p) {
  const a = JSON.parse(fs.readFileSync('/var/lib/ff-testdb/admin.json', 'utf8'));
  await go(p, '/admin/login');
  await fill(p, /^Email/, a.email); await fill(p, /^Password/, a.password);
  await p.keyboard.press('Enter'); await p.waitForTimeout(3500); await ff.enable(p);
}
module.exports = { chromium, ff, sql, seed, BASE, ok, done, context, go, text, fill, adminLogin };
