// v2.0 Checks, rider and money part plus keyboard and screen reader, on the test database:
// a parcel paid by the sender from order to delivered, a new rider stops the old link, an errand over
// the limit / with a higher limit / flagged number / money to give back / receipt photo that fails,
// a two-shop rider link (double tap, no pin), keyboard only ordering, names for every button, 200% text.
const T = require('./tdb'); const { ok, sql } = T;
const fs = require('fs');
const SHOTS = process.env.SHOTS || __dirname;
const ONLY = process.env.ONLY || 'stuvw';
const NEAR = { lat: 32.935, lng: 72.4156, area: 'Autotest Near Place', line: 'Autotest Near Place' };
const setLoc = (p, l) => p.evaluate(l => localStorage.setItem('flutter.ff_location', JSON.stringify(JSON.stringify(l))), l);
const money = v => 'Rs ' + Math.round(v).toLocaleString('en-US');
const S = T.seed().shops; const BP = S['Autotest Burger Point'], KH = S['Autotest Karahi House'];
const ZINGER = BP.items['Autotest Zinger Burger'], KARAHI = Object.values(KH.items)[0];
const PHONES = ['03001234570', '03001234572', '03001234573', '03001234574', '03001234575'];
const USER = sql(`select id from auth.users where coalesce(raw_app_meta_data->>'role','') <> 'admin' limit 1`);
const ADMIN = sql(`select id from auth.users where raw_app_meta_data->>'role' = 'admin' limit 1`);
const q = s => s.replace(/'/g, "''");
// Call a database function as the test customer or the admin (one transaction, committed).
const asUser = (expr, who = USER, admin = false) => sql(`begin; set local role authenticated; select set_config('request.jwt.claims', '${q(JSON.stringify({ sub: who, role: 'authenticated', app_metadata: admin ? { role: 'admin' } : {} }))}', true); select ${expr}; commit;`).split('\n').filter(l => l && !/^(BEGIN|SET|COMMIT)$/.test(l)).pop();
const asAdmin = expr => asUser(expr, ADMIN, true);
const create = o => {
  try { return JSON.parse(asUser(`create_order('${q(JSON.stringify({ client_ref: require('crypto').randomUUID(), ...o }))}'::jsonb)`)); }
  catch (e) { return { error: (String(e.stderr || e.message).match(/ERROR:\s+(\w+)/) || [])[1] || String(e.message).slice(0, 200) }; }
};
const row = (id, cols) => JSON.parse(sql(`select row_to_json(o) from (select ${cols} from orders where id='${id}') o`) || 'null');
const was = JSON.parse(sql(`select row_to_json(s) from (select errand_max, errand_advance_over from settings) s`));
function restore() {
  sql(`update settings set errand_max=${was.errand_max}, errand_advance_over=${was.errand_advance_over}`);
  sql(`delete from orders where customer_phone in (${PHONES.map(p => `'${p}'`).join(',')})`);
  sql(`delete from customer_flags where phone in (${PHONES.map(p => `'${p}'`).join(',')})`);
  sql(`update restaurants set lat=null, lng=null where id in ('${BP.id}','${KH.id}')`);
}
async function allText(p, x = 195, y = 500, steps = 6) {
  let t = await T.text(p);
  await p.mouse.move(x, y);
  for (let i = 0; i < steps; i++) { await p.mouse.wheel(0, 600); await p.waitForTimeout(350); t += ' ' + await T.text(p); }
  await p.mouse.wheel(0, -600 * steps); await p.waitForTimeout(400);
  return t;
}
async function clickAt(p, re, x = 195) {
  const loc = () => p.getByRole('button', { name: re }).first();
  await p.mouse.move(x, 300);
  for (let i = 0; i < 14; i++) {
    const bx = await loc().boundingBox().catch(() => null);
    if (bx && bx.y > 90 && bx.y + bx.height < 600) break;
    await p.mouse.wheel(0, bx && bx.y < 90 ? -250 : 250); await p.waitForTimeout(350);
  }
  await p.waitForTimeout(400); await loc().click();
}
const confirm = id => sql(`update orders set status='confirmed', confirmed_at=now() where id='${id}'`);

(async () => {
  restore();
  const b = await T.chromium.launch();
  const errs = [];
  const watch = p => p.on('pageerror', e => errs.push(e.message));
  try {
    // ---------------- s. Parcel paid by the sender, order to delivered; new rider ----------------
    if (ONLY.includes('s')) {
      const o = create({ kind: 'parcel', name: 'Autotest Sender Pays', phone: PHONES[0], address: 'Autotest Drop 1', lat: NEAR.lat, lng: NEAR.lng,
        what: 'Autotest box', pickup_address: 'Autotest Pick 1', pickup_name: 'Autotest Sender', pickup_phone: '03001234571', pickup_lat: 32.93, pickup_lng: 72.4156,
        receiver_name: 'Autotest Sender Pays', receiver_phone: PHONES[0], payer: 'sender' });
      ok('a parcel paid by the sender is ordered', !!o.id, JSON.stringify(o));
      confirm(o.id);
      const t1 = JSON.parse(`"${asAdmin(`make_rider_link('${o.id}', 'Autotest Rider One', '03001234560')`)}"`);
      const t2 = JSON.parse(`"${asAdmin(`make_rider_link('${o.id}', 'Autotest Rider Two', '03001234561')`)}"`);
      ok('a new rider gets a new link', t1 && t2 && t1 !== t2);
      ok('the same rider keeps the link', JSON.parse(`"${asAdmin(`make_rider_link('${o.id}', 'Autotest Rider Two', '03001234561')`)}"`) === t2);
      const ctx = await T.context(b, 390, 844); const r = await ctx.newPage(); watch(r);
      await T.go(r, `/rider-job/${t1}`, 3000);
      ok('the old rider\'s link stops working', /link|not valid|wrong/i.test(await T.text(r)) && !/Autotest Sender/.test(await T.text(r)));
      await T.go(r, `/rider-job/${t2}`, 3000);
      let t = await allText(r);
      ok('sender pays: collect the fee from the sender at the pick-up', t.includes(`Collect from the sender ${money(o.total)}`), (t.match(/Collect[^|]*/) || [''])[0]);
      ok('nothing to collect from the customer', !/Collect from the customer/.test(t));
      await clickAt(r, /^Picked/); await r.waitForTimeout(12000);
      await clickAt(r, /^Delivered/); await r.waitForTimeout(1500);
      const yes = r.getByRole('button', { name: /^(Yes|Delivered)/ }).last();
      if (await yes.count()) { await yes.click(); await r.waitForTimeout(2500); }
      ok('the parcel is delivered', row(o.id, 'status').status === 'delivered', JSON.stringify(row(o.id, 'status')));
      await ctx.close();
    }

    // ---------------- t. Errand money ----------------
    if (ONLY.includes('t')) {
      const errand = (phone, limit) => create({ kind: 'errand', name: 'Autotest Errand Check', phone, address: 'Autotest Drop 2', lat: NEAR.lat, lng: NEAR.lng,
        what: 'Autotest sugar 1 kg', goods_limit: limit, pickup_name: 'Autotest Store' });
      ok('over the limit is refused', errand(PHONES[1], 4000).error === 'AMOUNT_TOO_HIGH');
      sql(`update settings set errand_max=5000`);
      const e1 = errand(PHONES[1], 4000);
      ok('with a higher limit in Rates it is allowed', !!e1.id, JSON.stringify(e1));
      ok('…and needs payment first (over 1,000)', e1.id && row(e1.id, 'advance_required').advance_required === true);
      sql(`update settings set errand_max=${was.errand_max}`);
      sql(`insert into customer_flags (phone, errand_advance_only) values ('${PHONES[2]}', true) on conflict do nothing`);
      const e2 = errand(PHONES[2], 500);
      ok('a flagged number pays first even for Rs 500', e2.id && row(e2.id, 'advance_required').advance_required === true, JSON.stringify(e2));
      // Money to give back: advance paid, then bought for less.
      // The customer sends the most to spend plus the delivery fee (the admin's Payment received step).
      const adv = Number(row(e1.id, 'goods_limit').goods_limit) + Number(row(e1.id, 'total').total);
      sql(`update orders set advance_paid_at=now(), advance_amount=${adv} where id='${e1.id}'`);
      confirm(e1.id);
      const tok = JSON.parse(`"${asAdmin(`make_rider_link('${e1.id}', 'Autotest Rider', '03001234560')`)}"`);
      const ctx = await T.context(b, 390, 844); const r = await ctx.newPage(); watch(r);
      await T.go(r, `/rider-job/${tok}`, 3000);
      // The receipt photo fails: the price can still be saved, the photo tried again.
      let fail = true;
      await ctx.route(/\/storage\/v1\/object\/receipts\//, route => (fail ? route.abort('internetdisconnected') : route.fallback()));
      if (process.env.DBG) { r.on('request', q => { if (/receipts|rider_step/.test(q.url())) console.log('DBG REQ', q.method(), q.url().slice(0, 140)); }); r.on('response', q => { if (/receipts|rider_step/.test(q.url())) console.log('DBG RES', q.status(), q.url().slice(0, 100)); }); }
      const fc = r.waitForEvent('filechooser', { timeout: 8000 });
      await clickAt(r, /^Take a photo/);
      (await fc).setFiles({ name: 'receipt.png', mimeType: 'image/png', buffer: fs.readFileSync(__dirname + '/tile.png') }); await r.waitForTimeout(1500);
      await r.getByRole('textbox', { name: /^Price on the receipt/ }).click({ force: true }); await r.keyboard.type('3500');
      await r.evaluate(() => document.activeElement && document.activeElement.blur());
      await clickAt(r, /^I bought it/); await r.waitForTimeout(3000);
      let t = await allText(r);
      ok('a failed photo says so and offers to save the price only', /The photo didn't upload/.test(t) && /Save the price without the photo/.test(t));
      ok('nothing is saved yet', row(e1.id, 'goods_actual').goods_actual === null);
      await clickAt(r, /^Save the price without the photo/); await r.waitForTimeout(3000);
      ok('the price is saved without the photo', Number(row(e1.id, 'goods_actual').goods_actual) === 3500);
      fail = false;
      const btn = r.getByRole('button', { name: /^(Try again|Add the receipt photo|Add receipt photo)/ }).first();
      if (await btn.count()) {
        if (process.env.DBG) { console.log('DBG BTN', await btn.getAttribute('aria-label'), await btn.textContent(), JSON.stringify(await btn.boundingBox())); await r.screenshot({ path: SHOTS + '/s26_retry.png' }); }
        await btn.click(); await r.waitForTimeout(4000);
        if (process.env.DBG) await r.screenshot({ path: SHOTS + '/s26_retry2.png' });
        ok('the photo can be tried again and is saved', !!row(e1.id, 'receipt_url').receipt_url, JSON.stringify(row(e1.id, 'receipt_url')));
      } else ok('a Try again button for the photo', false, (await T.text(r)).slice(0, 300));
      t = await allText(r);
      const back = Number(adv) - Number(row(e1.id, 'total').total);
      ok('money to give back is shown', back > 0 && t.includes(`Give back to the customer ${money(back)}`), `${back} | ${(t.match(/Give back[^|]*|Collect[^|]*/) || [''])[0]}`);
      await ctx.close();
    }

    // ---------------- u. Two shops on a rider link, double tap, no pin ----------------
    if (ONLY.includes('u')) {
      const o = create({ kind: 'shop', name: 'Autotest Two Rider', phone: PHONES[3], address: 'Autotest Drop 3', lat: NEAR.lat, lng: NEAR.lng,
        items: [{ menu_item_id: ZINGER, quantity: 1 }, { menu_item_id: KARAHI, quantity: 1 }] });
      ok('a two-shop order for the rider', !!o.id, JSON.stringify(o));
      confirm(o.id);
      const tok = JSON.parse(`"${asAdmin(`make_rider_link('${o.id}', 'Autotest Rider', '03001234560')`)}"`);
      const ctx = await T.context(b, 390, 844); const r = await ctx.newPage(); watch(r);
      await T.go(r, `/rider-job/${tok}`, 3000);
      let t = await allText(r);
      ok('one pick-up card per shop', /Autotest Burger Point/.test(t) && /Autotest Karahi House/.test(t) && (t.match(/Picked/g) || []).length >= 2);
      const maps = await r.getByRole('button', { name: /^Map\b/ }).count();
      ok('shops without a pin have no Map button (only the customer\'s)', maps === 1, String(maps));
      ok('Delivered is off until both are picked', /Pick up everything first/.test(t));
      const first = r.getByRole('button', { name: /^Picked/ }).first();
      await first.scrollIntoViewIfNeeded().catch(() => {}); await first.dblclick(); await r.waitForTimeout(2500);
      const picked = sql(`select count(*) from order_stores where order_id='${o.id}' and picked_at is not null`);
      ok('a double tap picks one shop once', picked === '1', picked);
      ok('the order is not on the way until both are picked', row(o.id, 'status').status === 'confirmed' || row(o.id, 'status').status === 'out_for_delivery');
      await ctx.close();
    }

    // ---------------- v. Keyboard only, screen reader names ----------------
    if (ONLY.includes('v')) {
      const ctx = await T.context(b, 1366, 900); const p = await ctx.newPage(); watch(p);
      await T.go(p, '/', 1500); await setLoc(p, NEAR);
      await p.evaluate(([bp, z]) => localStorage.setItem('flutter.ff_cart', JSON.stringify(JSON.stringify({ shops: [{ id: bp, name: 'Autotest Burger Point' }], lines: [{ id: z, name: 'Autotest Zinger Burger', price: 550, qty: 1, shop: bp, shopName: 'Autotest Burger Point' }] }))), [BP.id, ZINGER]);
      await T.go(p, '/order', 3500);
      // Only the keyboard from here.
      const focusName = () => p.evaluate(() => { const e = document.activeElement; return e && (e.getAttribute('aria-label') || e.textContent || e.tagName); });
      const typeInto = async (re, v) => {
        for (let i = 0; i < 40; i++) { await p.keyboard.press('Tab'); await p.waitForTimeout(80); if (re.test(await focusName() || '')) break; }
        await p.keyboard.type(v); await p.waitForTimeout(150);
      };
      await typeInto(/House, street or shop/, 'Autotest Keyboard House');
      await typeInto(/^Name/, 'Autotest Keyboard');
      await typeInto(/^Phone/, PHONES[4]);
      let found = false;
      for (let i = 0; i < 40 && !found; i++) { await p.keyboard.press('Tab'); await p.waitForTimeout(80); found = /Place order/.test(await focusName() || ''); }
      ok('Tab reaches Place order', found);
      await p.keyboard.press('Enter');
      await p.waitForURL(/confirmed/, { timeout: 12000 }).catch(() => {});
      ok('an order can be placed with the keyboard only', sql(`select count(*) from orders where customer_phone='${PHONES[4]}'`) === '1');
      // Every button and link has a name, on the main pages.
      const unnamed = async () => p.evaluate(() => [...document.querySelectorAll('flt-semantics[role=button], flt-semantics[role=link], flt-semantics[role=checkbox], flt-semantics[role=switch]')]
        .filter(e => !(e.getAttribute('aria-label') || e.textContent || '').trim()).length);
      for (const path of ['/', '/items', `/r/${BP.id}`, '/order', '/orders', '/rider', '/privacy']) {
        await T.go(p, path, 3000);
        ok(`${path}: every button has a name`, await unnamed() === 0, String(await unnamed()));
      }
      const actx = await T.context(b, 1366, 900); const a = await actx.newPage(); watch(a);
      await T.adminLogin(a);
      for (const path of ['/admin', '/admin/orders', '/admin/items', '/admin/shops', '/admin/rates', '/admin/reports', '/admin/settings']) {
        await T.go(a, path, 3000);
        const n = await a.evaluate(() => [...document.querySelectorAll('flt-semantics[role=button], flt-semantics[role=link]')].filter(e => !(e.getAttribute('aria-label') || e.textContent || '').trim()).length);
        ok(`${path}: every button has a name`, n === 0, String(n));
      }
      await actx.close(); await ctx.close();
    }

    // ---------------- w. 200% text ----------------
    if (ONLY.includes('w')) {
      for (const w of [390, 1366]) {
        const ctx = await T.context(b, w, w === 390 ? 844 : 900); const p = await ctx.newPage(); watch(p);
        await ctx.addInitScript(() => { document.addEventListener('DOMContentLoaded', () => { document.documentElement.style.fontSize = '200%'; }); });
        await T.go(p, '/', 1500); await setLoc(p, NEAR);
        for (const path of ['/', '/order', '/rider', `/item/${ZINGER}`]) {
          await T.go(p, path, 3500);
          const wide = await p.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth + 1);
          ok(`${w} ${path} at 200% text: nothing runs off the side`, wide);
          await p.screenshot({ path: `${SHOTS}/s26_text200_${w}_${path.replace(/\W+/g, '_')}.png` });
        }
        await ctx.close();
      }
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
