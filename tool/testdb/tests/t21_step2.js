// v2.0 step 2 on the test database: Rates page, shop pin/radius/fee, the vector map in the customer picker.
const T = require('./tdb'); const { ok, sql } = T;
(async () => {
  const b = await T.chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const errs = [];
  const before = sql(`select fee_base||'|'||fee_per_km from settings`);
  try {
    // ---- Admin, computer size
    const ctx = await T.context(b, 1366, 900); const p = await ctx.newPage(); p.on('pageerror', e => errs.push(e.message));
    await T.adminLogin(p);
    await T.go(p, '/admin/rates', 3000);
    let t = await T.text(p);
    ok('Rates page opens with its sections', /Delivery from shops/.test(t) && /Rider pay/.test(t) && /Send a parcel/.test(t) && /Buy for me/.test(t));
    ok('examples are filled from preview_rates', /Customer pays/.test(t) && /Rider gets/.test(t) && /Rs \d/.test(t) && ctx.calls.some(c => /preview_rates/.test(c)));
    await p.screenshot({ path: (process.env.SHOTS || __dirname) + '/s21_rates.png' });
    const n0 = ctx.calls.filter(c => /preview_rates/.test(c)).length;
    await T.fill(p, /^Base fee/, '77'); await p.waitForTimeout(1500);
    ok('changing a rate asks the database for new examples', ctx.calls.filter(c => /preview_rates/.test(c)).length > n0);
    await p.getByRole('button', { name: /^Save/ }).first().click(); await p.waitForTimeout(2500);
    ok('Save writes the base fee', sql(`select fee_base::int from settings`) === '77', sql(`select fee_base from settings`));
    await T.fill(p, /^Base fee/, String(parseInt(before.split('|')[0])));
    await p.getByRole('button', { name: /^Save/ }).first().click(); await p.waitForTimeout(2500);
    ok('base fee put back', sql(`select fee_base||'|'||fee_per_km from settings`) === before, sql(`select fee_base||'|'||fee_per_km from settings`)+' vs '+before);
    await T.fill(p, /^Base fee/, 'abc'); await p.getByRole('button', { name: /^Save/ }).first().click(); await p.waitForTimeout(800);
    t = await T.text(p); ok('a wrong rate is refused with a sentence', /Enter|number|amount/i.test(t) && sql(`select fee_base||'|'||fee_per_km from settings`) === before, (t.match(/[^|]*(Enter|amount)[^|]*/) || [''])[0]);
    // ---- Shop form
    const shop = T.seed().shops['Autotest Burger Point'];
    sql(`update restaurants set lat=null,lng=null,radius_km=null,extra_fee=0 where id='${shop.id}'`);
    const type = sql(`select store_type_id from restaurants where id='${shop.id}'`);
    await T.go(p, `/admin/shops/${type}`, 2500);
    t = await T.text(p); ok('shop list says Location not set', /Location not set/.test(t));
    await T.go(p, `/admin/shops/${type}/${shop.id}`, 3000);
    t = await T.text(p);
    if (!/Where the shop is|Shop location|Location/.test(t)) { const d = p.getByRole('tab', { name: /Details/ }); if (await d.count()) { await d.first().click(); await p.waitForTimeout(1500); } }
    await p.waitForTimeout(4000);
    await p.getByRole('textbox', { name: /^Delivers up to/ }).first().scrollIntoViewIfNeeded().catch(() => {}); await p.mouse.wheel(0, 400); await p.waitForTimeout(800); await T.ff.enable(p); t = await T.text(p);
    await p.screenshot({ path: (process.env.SHOTS || __dirname) + '/s21_shop0.png' });
    ok('shop form has the location section, radius and extra fee', /Delivers up to/.test(t) && /Extra delivery fee/.test(t), (t.match(/Delivers up to[^|]*/) || [''])[0]);
    const canvas = await p.locator('canvas.maplibregl-canvas').count();
    ok('the shop map is drawn by the vector map', canvas > 0);
    const attr = await p.locator('.maplibregl-ctrl-attrib').innerText().catch(() => '');
    ok('map credits name OpenFreeMap and OpenStreetMap', /OpenFreeMap/.test(attr) && /OpenStreetMap/.test(attr), attr);
    await p.getByRole('button', { name: /Put the pin here/ }).first().click(); await p.waitForTimeout(1500);
    await T.fill(p, /^Delivers up to/, '3'); await T.fill(p, /^Extra delivery fee/, '40'); await p.waitForTimeout(2500);
    t = await T.text(p); ok('road distance to the office shows', /office/i.test(t) && /km/.test(t), (t.match(/[^|]*office[^|]*/i) || [''])[0]);
    await p.screenshot({ path: (process.env.SHOTS || __dirname) + '/s21_shop.png' });
    await p.getByRole('button', { name: /^Save/ }).first().click(); await p.waitForTimeout(3000);
    const row = sql(`select coalesce(lat::text,'-')||'|'||coalesce(lng::text,'-')||'|'||coalesce(radius_km::text,'-')||'|'||extra_fee from restaurants where id='${shop.id}'`);
    ok('Save writes pin, radius and extra fee', /^\d+\.\d+\|\d+\.\d+\|3(\.0+)?\|40(\.0+)?$/.test(row), row);
    await ctx.close();
    // ---- Customer, phone size: the picker
    const c2 = await T.context(b, 390, 844); const q = await c2.newPage(); q.on('pageerror', e => errs.push(e.message));
    await T.go(q, '/', 2000);
    const btn = q.getByRole('button', { name: /location/i }).first(); await btn.click(); await q.waitForTimeout(6000); await T.ff.enable(q);
    ok('customer picker shows the vector map', await q.locator('canvas.maplibregl-canvas').count() > 0);
    t = await T.text(q); ok('picker checks the city with location_check', c2.calls.some(c => /location_check/.test(c)) && /Inside the delivery area/.test(t), (t.match(/Inside[^|]*/) || [''])[0]);
    await q.screenshot({ path: (process.env.SHOTS || __dirname) + '/s21_picker.png' });
    // map failure: block the style
    await c2.route('https://tiles.openfreemap.org/**', r => r.abort());
    await q.goto(T.BASE + '/', { waitUntil: 'networkidle' }); await q.waitForFunction(() => window.ffUsable); await q.waitForTimeout(1500); await T.ff.enable(q);
    await q.getByRole('button', { name: /location/i }).first().click(); await q.waitForTimeout(5000); await T.ff.enable(q);
    t = await T.text(q); ok("blocked map says The map didn't load, with Try again and Call us", /The map didn.t load/.test(t) && /Try again/.test(t) && /Call us/.test(t));
    await q.screenshot({ path: (process.env.SHOTS || __dirname) + '/s21_mapfail.png' });
    await c2.close();
  } catch (e) { ok('could not finish: ' + e.message.slice(0, 200), false); }
  ok('no page errors', errs.length === 0, errs.slice(0, 3).join(' | '));
  T.done(); await b.close();
})();
