// The published v1.5.0 zip (on :8090) places an order on the test database through the test gateway.
// Usage: node t20_zip.js <label>
const { chromium } = require('playwright'); const osm = require('./osm_mock'); const ff = require('./ff');
const { toTestDb } = require('../route');
const fs = require('fs'); const { execFileSync } = require('child_process');
const URL0 = JSON.parse(fs.readFileSync(require('path').join(__dirname, '../../../env.json'), 'utf8')).SUPABASE_URL;
const seed = JSON.parse(fs.readFileSync('/var/lib/ff-testdb/seed.json', 'utf8'));
const sql = q => execFileSync('psql', ['-X', '-At', '-h', '/var/lib/ff-testdb/sock', '-p', '54329', '-U', 'postgres', '-d', 'fattafat', '-c', q]).toString().trim();
const label = process.argv[2] || 'run'; const BASE = process.env.BASE || 'http://localhost:8090';
const res = []; const ok = (n, v, x = '') => { res.push(v); console.log(v ? 'PASS' : 'FAIL', n, x); };
(async () => {
  const b = await chromium.launch(); const errs = [];
  const ctx = await b.newContext({ viewport: { width: 390, height: 844 } });
  await osm.install(ctx); const calls = await toTestDb(ctx, URL0);
  const shop = seed.shops['Autotest Burger Point']; const itemId = shop.items['Autotest Zinger Burger'];
  const cart = JSON.stringify(JSON.stringify({ restaurantId: shop.id, restaurantName: 'Autotest Burger Point', lines: [{ id: itemId, name: 'Autotest Zinger Burger', price: 550, qty: 2, img: null, unit: null }] }));
  const loc = JSON.stringify(JSON.stringify({ lat: 32.93, lng: 72.418, area: 'Main Bazaar', line: 'Main Bazaar Road' }));
  await ctx.addInitScript(([c, l]) => { if (!sessionStorage.getItem('seeded')) { localStorage.setItem('flutter.ff_cart', c); localStorage.setItem('flutter.ff_location', l); sessionStorage.setItem('seeded', '1'); } }, [cart, loc]);
  const p = await ctx.newPage(); p.on('pageerror', e => errs.push(e.message));
  const name = `Autotest Zip ${label} ${Date.now() % 100000}`;
  try {
    await p.goto(BASE + '/r/' + shop.id, { waitUntil: 'networkidle' }); await p.waitForFunction(() => window.ffUsable, null, { timeout: 60000 }); await p.waitForTimeout(2000); await ff.enable(p);
    const home = (await p.locator('flt-semantics').allInnerTexts()).join(' ') + (await p.locator('body').ariaSnapshot().catch(() => ''));
    ok('the shop page shows the Autotest shop and item from the test database', home.includes('Autotest Burger Point') && home.includes('Autotest Zinger Burger'));
    await p.goto(BASE + '/checkout', { waitUntil: 'networkidle' }); await p.waitForFunction(() => window.ffUsable, null, { timeout: 60000 }); await p.waitForTimeout(2000); await ff.enable(p);
    const fill = async (re, v) => { const t = p.getByRole('textbox', { name: re }).first(); await t.click({ force: true }); await p.keyboard.press('Control+A'); await p.keyboard.type(v); await p.waitForTimeout(200); };
    await fill(/^Name/, name); await fill(/^Phone/, '0300' + String(Date.now()).slice(-7)); await fill(/^Address/, 'Autotest house 1');
    const t = (await p.locator('flt-semantics').allInnerTexts()).join(' ');
    ok('checkout shows the total from the test database', /Place order, Rs 1,2\d0/.test(t), (t.match(/Place order[^\n]*/) || [''])[0].slice(0, 40));
    await p.getByRole('button', { name: /^Place order/ }).first().click(); await p.waitForTimeout(4000);
    const row = sql(`select order_number||'|'||status||'|'||subtotal||'|'||delivery_fee||'|'||total||'|'||(select string_agg(name||' x'||quantity, ',') from order_items where order_id = orders.id) from orders where customer_name = '${name}'`);
    ok('order saved in the test database', !!row, row);
    ok('the page moved to the order page', /\/order\/|\/track\//.test(p.url()), p.url().replace(BASE, ''));
    ok('the order went through place_order', calls.some(c => /rpc\/place_order/.test(c)));
  } catch (e) { ok('could not finish: ' + e.message.slice(0, 150), false); }
  ok('no page errors', errs.length === 0, errs.slice(0, 2).join(' | '));
  ok('nothing went to the live project', calls.length > 0);
  console.log(`\n${res.filter(Boolean).length} passed, ${res.filter(v => !v).length} failed`); await b.close();
})();
