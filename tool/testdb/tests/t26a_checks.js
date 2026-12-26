// v2.0 Checks, customer part, on the test database: hero (keys, hover, hidden tab, reduced motion,
// services off, closed, no rider, no jump, first paint), Home with 0 / 40 shops and 2,000 items,
// long names and Rs 1 / Rs 100,000, a shop outside the radius everywhere, search, item sheet,
// returning customer taps, each refusal, double tap and lost internet, the same fee everywhere.
const T = require('./tdb'); const { ok, sql } = T;
const SHOTS = process.env.SHOTS || __dirname;
const ONLY = process.env.ONLY || 'abcdefghij';
const NEAR = { lat: 32.935, lng: 72.4156, area: 'Autotest Near Place', line: 'Autotest Near Place' };
const setLoc = (p, l) => p.evaluate(l => localStorage.setItem('flutter.ff_location', JSON.stringify(JSON.stringify(l))), l);
const money = v => 'Rs ' + Math.round(v).toLocaleString('en-US');
const PH = '03001234566';
const S = T.seed().shops; const BP = S['Autotest Burger Point'], KH = S['Autotest Karahi House'];
const ZINGER = BP.items['Autotest Zinger Burger'];
async function allText(p, x = 195, y = 500, steps = 6) {
  let t = await T.text(p);
  await p.mouse.move(x, y);
  for (let i = 0; i < steps; i++) { await p.mouse.wheel(0, 600); await p.waitForTimeout(350); t += ' ' + await T.text(p); }
  await p.mouse.wheel(0, -600 * steps); await p.waitForTimeout(400);
  return t;
}
const fillS = async (p, v) => {
  const t = p.getByRole('textbox', { name: /Search items and shops/, disabled: false }).first();
  await t.click({ force: true }); await p.keyboard.press('Control+A'); await p.keyboard.press('Backspace'); await p.keyboard.type(v); await p.waitForTimeout(150);
};
const slideNow = async p => {
  const t = await T.text(p);
  return /Kuch bhejna hai/.test(t) && !/Bhook lagi/.test(t) ? 2 : /Kuch mangwana hai/.test(t) && !/Bhook lagi/.test(t) ? 3 : 1;
};
const heroBox = p => p.locator('flt-semantics[aria-label="What FattaFat does"]').first().boundingBox().catch(() => null);
const settingsWas = sql(`select row_to_json(s) from (select is_open, rider_available, parcel_on, errand_on, min_order, fee_base from settings) s`);
const was = JSON.parse(settingsWas);
function restore() {
  sql(`update settings set is_open=${was.is_open}, rider_available=${was.rider_available}, parcel_on=${was.parcel_on}, errand_on=${was.errand_on}, min_order=${was.min_order}, fee_base=${was.fee_base}`);
  sql(`update restaurants set is_open=true, is_active=true where name like 'Autotest%'`);
  sql(`update restaurants set lat=null, lng=null, radius_km=null where id in ('${BP.id}','${KH.id}')`);
  sql(`update menu_items set is_available=true, price=550 where id='${ZINGER}'`);
  sql(`delete from orders where customer_phone='${PH}'`);
  sql(`delete from restaurants where name like 'Autotest Bulk%'`);
}

(async () => {
  restore();
  const b = await T.chromium.launch();
  const errs = [];
  const watch = p => p.on('pageerror', e => errs.push(e.message));
  try {
    // ---------------- a. Hero ----------------
    if (ONLY.includes('a')) {
      for (const w of [390, 1366]) {
        const ctx = await T.context(b, w, w === 390 ? 844 : 900); const p = await ctx.newPage(); watch(p);
        await T.go(p, '/', 3500);
        // Same height for every slide: the page never jumps.
        const h1 = await heroBox(p);
        const below = async () => (await p.getByRole('button', { name: /Order from shops/ }).first().boundingBox().catch(() => null))?.y;
        const y1 = await below();
        await p.getByRole('button', { name: /^Slide 2 of 3/ }).click(); await p.waitForTimeout(700);
        const y2 = await below();
        await p.getByRole('button', { name: /^Slide 3 of 3/ }).click(); await p.waitForTimeout(700);
        const y3 = await below();
        ok(`${w}: the page below the hero doesn't move between slides`, y1 && y1 === y2 && y2 === y3, `${y1} ${y2} ${y3}`);
        // Arrow keys move the slides once the hero has focus.
        await p.getByRole('button', { name: /^Slide 1 of 3/ }).click(); await p.waitForTimeout(700);
        // A keyboard user reaches a dot with Tab, then uses the arrows.
        let onDot = false;
        for (let i = 0; i < 25 && !onDot; i++) { await p.keyboard.press('Tab'); await p.waitForTimeout(80); onDot = await p.evaluate(() => /^Slide \d of 3/.test(document.activeElement?.getAttribute('aria-label') || document.activeElement?.textContent || '')); }
        ok(`${w}: Tab reaches the dots`, onDot);
        const s0 = await slideNow(p);
        await p.keyboard.press('ArrowRight'); await p.waitForTimeout(700);
        const s1 = await slideNow(p);
        ok(`${w}: arrow right moves to the next slide`, s1 === s0 % 3 + 1, `${s0} -> ${s1}`);
        await p.keyboard.press('ArrowLeft'); await p.waitForTimeout(700);
        ok(`${w}: arrow left moves back`, await slideNow(p) === s0);
        await ctx.close();
        if (h1) ok(`${w}: hero has a size`, h1.height > 0);
      }
      // Hover and hidden tab make it wait; reduced motion never moves.
      {
        const ctx = await T.context(b, 390, 844); const p = await ctx.newPage(); watch(p);
        await T.go(p, '/', 3000);
        const hb = await p.locator('flt-glass-pane').boundingBox();
        await p.mouse.move(195, 200); await p.waitForTimeout(7000);
        ok('the hero waits while the mouse is on it', await slideNow(p) === 1);
        await p.mouse.move(195, 820); await p.waitForTimeout(7000);
        ok('it moves on once the mouse leaves', await slideNow(p) === 2, hb && hb.height);
        await p.evaluate(() => {
          Object.defineProperty(document, 'visibilityState', { configurable: true, get: () => 'hidden' });
          Object.defineProperty(document, 'hidden', { configurable: true, get: () => true });
          document.dispatchEvent(new Event('visibilitychange'));
        });
        const s = await slideNow(p); await p.waitForTimeout(7000);
        ok('it waits while the tab is hidden', await slideNow(p) === s, `${s} -> ${await slideNow(p)}`);
        await ctx.close();
        const rctx = await T.context(b, 390, 844, { reducedMotion: 'reduce' });
        const r = await rctx.newPage(); watch(r);
        await T.go(r, '/', 3000); await r.mouse.move(195, 820); await r.waitForTimeout(8000);
        ok('with reduced motion it never moves by itself', await slideNow(r) === 1);
        await rctx.close();
      }
      // First paint from index.html sits where the app's hero is.
      {
        const ctx = await T.context(b, 390, 844); const p = await ctx.newPage(); watch(p);
        await p.route(/main\.dart\.(js|mjs|wasm)/, async r => { await new Promise(x => setTimeout(x, 2500)); r.fallback(); });
        await p.goto(T.BASE + '/', { waitUntil: 'domcontentloaded' });
        await p.waitForSelector('.ff-hero', { timeout: 5000 }).catch(() => {});
        const html = await p.locator('.ff-hero').first().boundingBox().catch(() => null);
        await p.waitForTimeout(6000); await T.ff.enable(p); await p.waitForTimeout(800);
        const app = await heroBox(p);
        ok('index.html paints the hero in the same place and size as the app', html && app && Math.abs(html.x - app.x) <= 1 && Math.abs(html.y - app.y) <= 1 && Math.abs(html.width - app.width) <= 1 && Math.abs(html.height - app.height) <= 2, JSON.stringify({ html, app }));
        await ctx.close();
      }
      // Services off, closed, no rider.
      {
        const ctx = await T.context(b, 390, 844); const p = await ctx.newPage(); watch(p);
        sql(`update settings set parcel_on=false`);
        await T.go(p, '/', 3500);
        let t = await T.text(p);
        ok('parcel off: two slides and no Send a parcel tile', /Slide 2 of 2/.test(t) && !/Send a parcel/.test(t));
        sql(`update settings set errand_on=false`);
        await T.go(p, '/', 3500); t = await T.text(p);
        ok('both off: one slide, no dots, no Pause', !/Slide 1 of/.test(t) && !/\bPause\b/.test(t) && !/Buy for me/.test(t));
        ok('both off: Order from shops stays', /Order from shops/.test(t));
        sql(`update settings set parcel_on=true, errand_on=true, is_open=false`);
        await T.go(p, '/', 3500); t = await T.text(p);
        ok('closed: slide 1 shows the closed line', /band|closed|Closed/i.test(t) && !/Talagang ki dukanon se/.test(t), t.slice(0, 300));
        await p.getByRole('button', { name: /^Slide 2 of 3/ }).click(); await p.waitForTimeout(700);
        t = await T.text(p);
        ok('the status label stays on slide 2', /Closed|Band/i.test(t));
        sql(`update settings set is_open=true, rider_available=false`);
        await T.go(p, '/', 3500); t = await T.text(p);
        ok('no rider: slide 1 shows the no rider line', /rider/i.test(t) && !/Talagang ki dukanon se/.test(t));
        await p.screenshot({ path: SHOTS + '/s26_norider.png' });
        sql(`update settings set rider_available=true`);
        await ctx.close();
      }
    }

    // ---------------- b. Home with many and few ----------------
    if (ONLY.includes('b')) {
      const ctx = await T.context(b, 390, 844); const p = await ctx.newPage(); watch(p);
      // 0 shops (only for this check; the seed shops come back at once).
      sql(`update restaurants set is_active=false where name like 'Autotest%'`);
      await T.go(p, '/', 3500);
      let t = await allText(p);
      ok('0 shops: Home says so without breaking', !/Popular near you/.test(t) && /shop/i.test(t), t.slice(0, 200));
      sql(`update restaurants set is_active=true where name like 'Autotest%'`);
      // 40 shops and 2,000 items, long names, Rs 1 and Rs 100,000.
      const type = T.seed().store_type;
      sql(`insert into restaurants (name, phone, eta_minutes, is_open, is_active, store_type_id)
           select 'Autotest Bulk ' || g || case when g = 1 then ' with a very long shop name that goes on and on and on' else '' end, '03001234567', 30, true, true, '${type}'
           from generate_series(1, 40) g`);
      sql(`insert into categories (restaurant_id, name) select id, 'Autotest Bulk Cat' from restaurants where name like 'Autotest Bulk%'`);
      sql(`insert into menu_items (category_id, name, price, is_available)
           select c.id, 'Autotest Bulk Item ' || r.name || ' ' || g || case when g = 1 then ' extra long item name to see that it wraps to two lines only' else '' end,
                  case when g = 1 then 1 when g = 2 then 100000 else 100 + g end, true
           from categories c join restaurants r on r.id = c.restaurant_id, generate_series(1, 50) g where r.name like 'Autotest Bulk%'`);
      ok('2,000 items were added', sql(`select count(*) from menu_items m join categories c on c.id=m.category_id where c.name='Autotest Bulk Cat'`) === '2000');
      const t0 = Date.now(); await T.go(p, '/', 300);
      await p.waitForFunction(() => document.querySelectorAll('flt-semantics').length > 20, null, { timeout: 15000 }).catch(() => {});
      ok('Home opens quickly with 40 shops and 2,000 items', Date.now() - t0 < 9000, `${Date.now() - t0} ms`);
      await p.waitForTimeout(2500);
      t = await allText(p, 195, 500, 14);
      ok('Home shows the bulk shops', /Autotest Bulk 1/.test(t));
      await T.go(p, '/items', 3500); t = await allText(p, 195, 500, 4);
      ok('/items shows 24 and Show more', /Show more/.test(t));
      await T.go(p, `/items?q=${encodeURIComponent('Autotest Bulk Item Autotest Bulk 1 1')}`, 3500);
      await p.screenshot({ path: SHOTS + '/s26_long_names.png' });
      const prices = sql(`select string_agg(price::int::text, ',') from menu_items where name like 'Autotest Bulk Item Autotest Bulk 2 %' and price in (1, 100000)`);
      ok('Rs 1 and Rs 100,000 are stored', /1/.test(prices) && /100000/.test(prices));
      await T.go(p, '/r/' + sql(`select id from restaurants where name='Autotest Bulk 2'`), 3500);
      t = await allText(p, 195, 500, 3);
      ok('Rs 1 and Rs 100,000 show as prices', /Rs 1\b/.test(t) && /Rs 100,000/.test(t), (t.match(/Rs [\d,]+/g) || []).slice(0, 6).join(' '));
      sql(`delete from restaurants where name like 'Autotest Bulk%'`);
      await ctx.close();
    }

    // ---------------- c. Outside one shop's radius: everything agrees ----------------
    if (ONLY.includes('c')) {
      // Burger Point far north with a 1 km radius; Karahi House at the hub with 5 km.
      sql(`update restaurants set lat=32.965, lng=72.4156, radius_km=1 where id='${BP.id}'`);
      sql(`update restaurants set lat=32.9277, lng=72.4156, radius_km=5 where id='${KH.id}'`);
      const ctx = await T.context(b, 390, 844); const p = await ctx.newPage(); watch(p);
      await T.go(p, '/', 1500); await setLoc(p, NEAR); await T.go(p, '/', 4000);
      let t = await allText(p, 195, 500, 10);
      ok('Home lists only the shop that delivers', /Autotest Karahi House/.test(t) && !/Autotest Burger Point/.test(t));
      ok('Home items leave out the far shop', !/Autotest Zinger Burger/.test(t));
      const fi = sql(`select count(*) from find_items('all', ${NEAR.lat}, ${NEAR.lng}, null, 'Zinger', 0, 24)`);
      ok('find_items leaves it out too', fi === '0', fi);
      await T.go(p, '/items?q=Zinger', 3500); t = await T.text(p);
      ok('search finds no Zinger here', !/Autotest Zinger Burger, Rs/.test(t) && !/Add Autotest Zinger/.test(t));
      await T.go(p, `/item/${ZINGER}`, 4000); t = await T.text(p);
      ok('the item link opens and says the shop doesn\'t deliver here', /doesn't deliver to your location/.test(t), t.slice(0, 300));
      ok('Add is off in the item sheet', await p.getByRole('button', { name: /^Add/ }).filter({ hasText: /Add/ }).count() === 0 || await p.getByRole('button', { name: /^Add\b/ }).first().isDisabled().catch(() => true));
      await T.go(p, `/r/${BP.id}`, 4000); t = await T.text(p);
      ok('the shop link says so with Change location', /doesn't deliver to your location/.test(t) && /Change location/.test(t));
      // A cart from before the move still can't be ordered.
      await p.evaluate(([bp, z]) => localStorage.setItem('flutter.ff_cart', JSON.stringify(JSON.stringify({ shops: [{ id: bp, name: 'Autotest Burger Point' }], lines: [{ id: z, name: 'Autotest Zinger Burger', price: 550, qty: 1, shop: bp, shopName: 'Autotest Burger Point' }] }))), [BP.id, ZINGER]);
      await T.go(p, '/order', 4000); t = await T.text(p);
      ok('Your order says that shop doesn\'t deliver there', /doesn't deliver|too far|Remove/.test(t), t.slice(0, 300));
      const r = JSON.parse(sql(`select shop_quote(array['${BP.id}']::uuid[], ${NEAR.lat}, ${NEAR.lng})`));
      ok('the database refuses it the same way', r.ok === false, JSON.stringify(r).slice(0, 120));
      await ctx.close();
      sql(`update restaurants set lat=null, lng=null, radius_km=null where id in ('${BP.id}','${KH.id}')`);
    }

    // ---------------- d. Search ----------------
    if (ONLY.includes('d')) {
      const ctx = await T.context(b, 390, 844); const p = await ctx.newPage(); watch(p);
      await T.go(p, '/', 1500); await setLoc(p, NEAR); await T.go(p, '/items', 3500);
      const calls = [];
      await p.route('**/rest/v1/rpc/find_items*', async route => {
        const body = route.request().postDataJSON() || {}; calls.push(body.p_query);
        // The first query answers slowly, so a newer answer must win.
        if (body.p_query === 'Autotest Z') await new Promise(r => setTimeout(r, 2500));
        route.fallback();
      });
      const box = p.getByRole('textbox', { name: /Search items and shops/, disabled: false }).first();
      await box.click(); await p.keyboard.type('Autotest Z', { delay: 30 }); await p.waitForTimeout(450);
      await p.keyboard.type('inger', { delay: 30 }); await p.waitForTimeout(3500);
      let t = await T.text(p);
      ok('fast typing asks once per pause', calls.filter(q => q && q.startsWith('Autotest')).length <= 3, JSON.stringify(calls));
      ok('the newer answer stays after the slow older one arrives', /Autotest Zinger Burger/.test(t) && !/Autotest Beef Burger/.test(t));
      await p.unroute('**/rest/v1/rpc/find_items*');
      await fillS(p, 'Zinger Burger'); await p.waitForTimeout(1500); t = await T.text(p);
      ok('two words find the item', /Autotest Zinger Burger/.test(t));
      await fillS(p, 'برگر'); await p.waitForTimeout(1500); t = await T.text(p);
      ok('Urdu text gives the no result message, no error', /No item|No result|nothing/i.test(t) && !/went wrong/i.test(t), t.slice(0, 200));
      await fillS(p, 'qqqxxzz'); await p.waitForTimeout(1500);
      ok('no result says so', /No item|No result|nothing/i.test(await T.text(p)));
      await ctx.close();
    }

    // ---------------- e. Item sheet ----------------
    if (ONLY.includes('e')) {
      const ctx = await T.context(b, 390, 844); const p = await ctx.newPage(); watch(p);
      await T.go(p, '/', 1500); await setLoc(p, NEAR); await T.go(p, `/item/${ZINGER}`, 4000);
      ok('item sheet opens from a shared link', /Autotest Zinger Burger/.test(await T.text(p)) && /See full menu/.test(await T.text(p)));
      await p.reload(); await p.waitForTimeout(4000); await T.ff.enable(p); await p.waitForTimeout(800);
      ok('a refresh keeps the item sheet', /\/item\//.test(p.url()) && /Order now/.test(await T.text(p)));
      await p.getByRole('button', { name: /^Order now/ }).click(); await p.waitForTimeout(2500);
      ok('Order now with an empty cart opens Your order with the item', /\/order/.test(p.url()) && /Autotest Zinger Burger/.test(await T.text(p)));
      await T.go(p, `/item/${ZINGER}`, 3500);
      await p.getByRole('button', { name: /^Order now/ }).click(); await p.waitForTimeout(2500);
      const cart = await p.evaluate(() => JSON.parse(JSON.parse(localStorage.getItem('flutter.ff_cart') || '"null"')));
      const line = cart && cart.lines.find(l => l.id === ZINGER);
      ok('Order now with a full cart adds to it, not a second line', line && line.qty === 2 && cart.lines.length === 1, JSON.stringify(cart).slice(0, 200));
      sql(`update restaurants set is_open=false where id='${BP.id}'`);
      await T.go(p, `/item/${ZINGER}`, 4000);
      let t = await T.text(p);
      ok('a closed shop: the sheet says Closed and Add is off', /Closed/.test(t) && !(await p.getByRole('button', { name: /^Order now/ }).isEnabled().catch(() => false)));
      sql(`update restaurants set is_open=true where id='${BP.id}'`);
      sql(`update menu_items set is_available=false where id='${ZINGER}'`);
      await T.go(p, `/item/${ZINGER}`, 4000); t = await T.text(p);
      ok('a gone item says so', /available any more/.test(t), t.slice(0, 200));
      sql(`update menu_items set is_available=true where id='${ZINGER}'`);
      await T.go(p, '/', 3000); await T.go(p, `/item/${ZINGER}`, 3500);
      await p.goBack(); await p.waitForTimeout(1500);
      ok('Back closes the sheet', !/\/item\//.test(p.url()));
      await ctx.close();
    }

    // ---------------- f, g, h, i. Ordering ----------------
    if (ONLY.includes('f')) {
      const ctx = await T.context(b, 390, 844); const p = await ctx.newPage(); watch(p);
      await T.go(p, '/', 1500); await setLoc(p, NEAR);
      await T.go(p, `/r/${BP.id}`, 3500);
      // Fee on the shop card / shop page = item sheet = Your order = saved order.
      const q = JSON.parse(sql(`select shop_quote(array['${BP.id}']::uuid[], ${NEAR.lat}, ${NEAR.lng})`));
      const feeTxt = money(q.fee);
      await T.go(p, '/', 3500);
      let t = await allText(p, 195, 500, 10);
      ok('the shop card shows the shop_quote fee', t.includes(feeTxt), feeTxt);
      await T.go(p, `/item/${ZINGER}`, 3500); t = await T.text(p);
      ok('the item sheet shows the same fee', t.includes(feeTxt));
      await p.getByRole('button', { name: /^Order now/ }).click(); await p.waitForTimeout(3000);
      t = await allText(p);
      ok('Your order shows the same fee', t.includes(feeTxt));
      // New customer: details typed once.
      await T.fill(p, /^House, street or shop/, 'Autotest House 5');
      await T.fill(p, /^Name/, 'Autotest Returning');
      await T.fill(p, /^Phone/, PH);
      await p.evaluate(() => document.activeElement && document.activeElement.blur());
      // Lost internet at the moment of Place order: the answer is lost after the server saved it.
      let lose = true;
      await p.route('**/rest/v1/rpc/create_order*', async route => {
        if (lose) { lose = false; const u = new URL(route.request().url()); const r = await route.fetch({ url: 'http://127.0.0.1:54321' + u.pathname + u.search }); await r.body().catch(() => {}); return route.abort('internetdisconnected'); }
        route.fallback();
      });
      await p.getByRole('button', { name: /^Place order/ }).first().click(); await p.waitForTimeout(3000);
      t = await T.text(p);
      ok('lost answer: a sentence, and what was typed stays', /internet|connection/i.test(t) && await p.getByRole('textbox', { name: /^Name/ }).inputValue().catch(() => '') === 'Autotest Returning');
      // Double tap now (the button reads Try again after a lost answer).
      await p.getByRole('button', { name: /^(Place order|Try again)/ }).last().dblclick(); await p.waitForTimeout(5000);
      ok('double tap and the retry make one order', sql(`select count(*) from orders where customer_phone='${PH}'`) === '1');
      const saved = sql(`select delivery_fee from orders where customer_phone='${PH}'`);
      ok('the saved fee is the same', Number(saved) === Number(q.fee), `${saved} vs ${q.fee}`);
      await p.unroute('**/rest/v1/rpc/create_order*');
      sql(`update orders set status='confirmed', confirmed_at=coalesce(confirmed_at, now()) where customer_phone='${PH}' and status='placed'`); sql(`update orders set status='out_for_delivery' where customer_phone='${PH}' and status='confirmed'`); sql(`update orders set status='delivered' where customer_phone='${PH}' and status='out_for_delivery'`);
      // Returning customer: Add, View order, Place order.
      await T.go(p, '/', 3500);
      let taps = 0;
      const add = p.getByRole('button', { name: /^Add Autotest Cola/ }).first();
      await p.mouse.move(195, 500);
      for (let i = 0; i < 12 && !(await add.count()); i++) { await p.mouse.wheel(0, 300); await p.waitForTimeout(300); }
      if (!(await add.count())) { await T.go(p, `/r/${BP.id}`, 3500); }
      await p.getByRole('button', { name: /^Add Autotest Cola/ }).first().click(); taps++; await p.waitForTimeout(900);
      await p.getByRole('button', { name: /^View order/ }).first().click(); taps++; await p.waitForTimeout(2500);
      t = await T.text(p);
      ok('the returning customer\'s details are filled in', /Autotest Returning/.test(t) || await p.getByRole('textbox', { name: /^Name/ }).inputValue().catch(() => '') === 'Autotest Returning');
      await p.getByRole('button', { name: /^Place order/ }).first().click(); taps++;
      await p.waitForURL(/confirmed/, { timeout: 12000 }).catch(() => {});
      ok('a returning customer orders in 3 taps: Add, View order, Place order', taps === 3 && /confirmed/.test(p.url()), p.url());
      sql(`update orders set status='confirmed', confirmed_at=coalesce(confirmed_at, now()) where customer_phone='${PH}' and status='placed'`); sql(`update orders set status='out_for_delivery' where customer_phone='${PH}' and status='confirmed'`); sql(`update orders set status='delivered' where customer_phone='${PH}' and status='out_for_delivery'`);
      await ctx.close();
    }

    if (ONLY.includes('g')) {
      // Each refusal its own sentence, nothing typed lost. Real ones from the database first.
      const ctx = await T.context(b, 390, 844); const p = await ctx.newPage(); watch(p);
      await T.go(p, '/', 1500); await setLoc(p, NEAR);
      await p.evaluate(([bp, z]) => localStorage.setItem('flutter.ff_cart', JSON.stringify(JSON.stringify({ shops: [{ id: bp, name: 'Autotest Burger Point' }], lines: [{ id: z, name: 'Autotest Zinger Burger', price: 550, qty: 1, shop: bp, shopName: 'Autotest Burger Point' }] }))), [BP.id, ZINGER]);
      await T.go(p, '/order', 3500);
      await T.fill(p, /^House, street or shop/, 'Autotest House 6');
      await T.fill(p, /^Name/, 'Autotest Refused');
      await T.fill(p, /^Phone/, PH);
      await p.evaluate(() => document.activeElement && document.activeElement.blur());
      const seen = {};
      const place = async () => { await p.getByRole('button', { name: /^Place order/ }).first().click(); await p.waitForTimeout(2500); return T.text(p); };
      // Fields off screen leave the page's accessibility tree, so look at the top one after scrolling up.
      const kept = async () => {
        await p.mouse.move(195, 400); await p.mouse.wheel(0, -4000); await p.waitForTimeout(700);
        return /Autotest House 6/.test(await p.locator('body').ariaSnapshot().catch(() => '')) || (await p.getByRole('textbox', { name: /^House, street or shop/ }).inputValue().catch(() => '')) === 'Autotest House 6';
      };
      const real = [
        ['STORE_CLOSED', `update settings set is_open=false`, `update settings set is_open=true`, /band|closed/i],
        ['RIDER_UNAVAILABLE', `update settings set rider_available=false`, `update settings set rider_available=true`, /rider/i],
        ['RESTAURANT_CLOSED', `update restaurants set is_open=false where id='${BP.id}'`, `update restaurants set is_open=true where id='${BP.id}'`, /closed|switched off/i],
        ['BELOW_MIN_ORDER', `update settings set min_order=5000`, `update settings set min_order=${was.min_order}`, /Rs 5,000/],
        ['PRICE_CHANGED', `update menu_items set price=560 where id='${ZINGER}'`, `select 1`, /new total|price/i],
        ['ITEM_UNAVAILABLE', `update menu_items set is_available=false where id='${ZINGER}'`, `update menu_items set is_available=true, price=550 where id='${ZINGER}'`, /no longer|available/i],
      ];
      for (const [code, on, off, re] of real) {
        sql(on);
        const t = await place();
        seen[code] = t;
        ok(`${code}: its own sentence`, re.test(t), (t.match(/[^|\n]*(minimum|Minimum|shorten|internet|went wrong|call us|Rs 5)[^|\n]*/g) || []).slice(0, 4).join(' / ') || t.slice(0, 250));
        ok(`${code}: what was typed stays`, await kept());
        sql(off);
        await p.waitForTimeout(2500);
      }
      ok('no order was made by the refusals', sql(`select count(*) from orders where customer_phone='${PH}' and status <> 'delivered'`) === '0');
      // The rest are answered by a stand-in for the server in this browser only.
      const fake = [
        ['TEXT_TOO_LONG', /shorten/i], ['BAD_QUANTITY', /For more than \d+, please call us/], ['EMPTY_CART', /empty/i],
        ['TOO_MANY_OPEN_ORDERS', /open orders|My orders/i], ['NOT_SIGNED_IN', /sign|again/i], ['SOMETHING_NEW', /went wrong|try again/i],
      ];
      for (const [code, re] of fake) {
        await p.route('**/rest/v1/rpc/create_order*', r => r.fulfill({ status: 400, contentType: 'application/json', body: JSON.stringify({ code: 'P0001', message: code, details: null, hint: null }) }));
        await place(); const t = await allText(p);
        ok(`${code}: its own sentence`, re.test(t), (t.match(/[^|\n]*(minimum|Minimum|shorten|internet|went wrong|call us)[^|\n]*/g) || []).slice(0, 4).join(' / ') || t.slice(0, 200));
        ok(`${code}: what was typed stays`, await kept());
        await p.unroute('**/rest/v1/rpc/create_order*');
      }
      await ctx.close();
    }
    ok('no page errors', errs.length === 0, errs.join(' / ').slice(0, 300));
  } catch (e) {
    ok('run without a crash', false, e.stack);
  } finally {
    restore();
    await b.close();
    T.done();
  }
})();
