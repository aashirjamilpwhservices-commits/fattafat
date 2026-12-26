// v2.0 Checks, admin side and the rest, on the test database: Rates change seen live by a customer,
// refused rates, a shop without pin / outside the city, CSV (Urdu, line break, "Rs 1,200", the same
// file twice, 1,000 rows), phone order (new number, store closed, two shops, no sound, Find my order),
// call number changed in Settings and the button at 360 px, the map (GPS refused, map down,
// keyboard at 740 px), reports against a hand count, and customer + admin + rider together.
const T = require('./tdb'); const { ok, sql } = T;
const SHOTS = process.env.SHOTS || __dirname;
const ONLY = process.env.ONLY || 'klmnopqr';
const NEAR = { lat: 32.935, lng: 72.4156, area: 'Autotest Near Place', line: 'Autotest Near Place' };
const setLoc = (p, l) => p.evaluate(l => localStorage.setItem('flutter.ff_location', JSON.stringify(JSON.stringify(l))), l);
const money = v => 'Rs ' + Math.round(v).toLocaleString('en-US');
const PH = '03001234567'.replace(/7$/, '8');
const S = T.seed().shops; const BP = S['Autotest Burger Point'], KH = S['Autotest Karahi House'];
const ZINGER = BP.items['Autotest Zinger Burger'], KARAHI = Object.values(KH.items)[0];
const was = JSON.parse(sql(`select row_to_json(s) from (select is_open, fee_base, contact_number from settings) s`));
async function allText(p, x = 195, y = 500, steps = 6) {
  let t = await T.text(p);
  await p.mouse.move(x, y);
  for (let i = 0; i < steps; i++) { await p.mouse.wheel(0, 600); await p.waitForTimeout(350); t += ' ' + await T.text(p); }
  await p.mouse.wheel(0, -600 * steps); await p.waitForTimeout(400);
  return t;
}
async function fillBox(p, re, v) {
  const t = p.getByRole('textbox', { name: re }).first();
  await t.scrollIntoViewIfNeeded().catch(() => {});
  await t.click({ force: true }); await p.waitForTimeout(400);
  await p.keyboard.press('Control+A'); await p.keyboard.press('Backspace'); if (v) await p.keyboard.type(v); await p.waitForTimeout(250);
  await p.evaluate(() => document.activeElement && document.activeElement.blur()); await p.waitForTimeout(250);
}
const cartWith = (p, lines) => p.evaluate(l => localStorage.setItem('flutter.ff_cart', JSON.stringify(JSON.stringify({ lines: l }))), lines);
const zLine = { id: ZINGER, name: 'Autotest Zinger Burger', price: 550, qty: 1, shop: BP.id, shopName: 'Autotest Burger Point' };
function restore() {
  sql(`update settings set is_open=${was.is_open}, fee_base=${was.fee_base}, contact_number='${was.contact_number}'`);
  sql(`update restaurants set lat=null, lng=null, radius_km=null, extra_fee=0, is_open=true where id in ('${BP.id}','${KH.id}')`);
  sql(`delete from orders where customer_phone in ('${PH}', '03001234569')`);
  sql(`delete from menu_items where name like 'Autotest CSV%'`);
  sql(`delete from categories where name like 'Autotest CSV%'`);
}

(async () => {
  restore();
  const b = await T.chromium.launch();
  const errs = [];
  const watch = p => p.on('pageerror', e => errs.push(e.message));
  let admin = null;
  const adminPage = async () => {
    if (admin) return admin;
    const ctx = await T.context(b, 1366, 900); admin = await ctx.newPage(); watch(admin); await T.adminLogin(admin); return admin;
  };
  try {
    // ---------------- k. Rates seen live ----------------
    if (ONLY.includes('k')) {
      sql(`insert into orders (client_ref, user_id, kind, source, status, restaurant_name, eta_minutes, area_name, customer_name, customer_phone, address, subtotal, delivery_fee, total)
           values (gen_random_uuid(), (select id from auth.users limit 1), 'shop', 'app', 'delivered', 'Autotest Burger Point', 30, 'Autotest Near Place', 'Autotest Old', '${PH}', 'Autotest House', 550, 111, 661)`);
      const ctx = await T.context(b, 390, 844); const p = await ctx.newPage(); watch(p);
      await T.go(p, '/', 1500); await setLoc(p, NEAR); await cartWith(p, [zLine]);
      await T.go(p, '/order', 4000);
      const fee0 = JSON.parse(sql(`select shop_quote(array['${BP.id}']::uuid[], ${NEAR.lat}, ${NEAR.lng})`)).fee;
      ok('Your order shows the fee before the change', (await allText(p)).includes(money(fee0)));
      const a = await adminPage();
      await T.go(a, '/admin/rates', 3500);
      await T.fill(a, /^Base fee/, String(Number(was.fee_base) + 20)); await a.waitForTimeout(800);
      await a.getByRole('button', { name: /^Save/ }).first().click(); await a.waitForTimeout(2500);
      const fee1 = JSON.parse(sql(`select shop_quote(array['${BP.id}']::uuid[], ${NEAR.lat}, ${NEAR.lng})`)).fee;
      ok('the database fee went up by 20', fee1 === fee0 + 20, `${fee0} -> ${fee1}`);
      let seen = false;
      for (let i = 0; i < 9 && !seen; i++) { await p.waitForTimeout(5000); seen = (await allText(p, 195, 500, 3)).includes(money(fee1)); }
      ok('the customer sees the new fee without a refresh (within the 20 s check)', seen);
      ok('the old order keeps its fee', sql(`select delivery_fee::int from orders where customer_name='Autotest Old'`) === '111');
      for (const [v, name] of [['', 'empty'], ['99999999', 'very large']]) {
        await T.fill(a, /^Base fee/, v); await a.getByRole('button', { name: /^Save/ }).first().click(); await a.waitForTimeout(1200);
        ok(`a ${name} base fee is refused`, sql(`select fee_base::int from settings`) === String(Number(was.fee_base) + 20), sql(`select fee_base from settings`));
      }
      await T.fill(a, /^Base fee/, '-5');
      const typed = await a.getByRole('textbox', { name: /^Base fee/ }).first().inputValue().catch(() => '');
      ok('a minus sign can\'t be typed in a rate', !typed.includes('-'), typed);
      let refused = false; try { sql(`update settings set fee_base = -5`); } catch (e) { refused = true; }
      ok('the database refuses a negative rate too', refused);
      await T.go(a, '/admin/rates', 3000);
      sql(`update settings set fee_base=${was.fee_base}`);
      await ctx.close();
    }

    // ---------------- l. Shop pin, no pin, outside the city ----------------
    if (ONLY.includes('l')) {
      const q = (lat, lng) => JSON.parse(sql(`select shop_quote(array['${BP.id}']::uuid[], ${lat}, ${lng})`));
      const noPin = q(NEAR.lat, NEAR.lng);
      ok('a shop without pin or radius delivers from the office within the city radius', noPin.ok === true);
      ok('…and not outside the city', q(33.2, 72.4156).ok === false);
      sql(`update restaurants set lat=32.9277, lng=72.4156, radius_km=0.5 where id='${BP.id}'`);
      ok('with a pin and 0.5 km radius, 0.8 km away is refused', q(NEAR.lat, NEAR.lng).ok === false);
      sql(`update restaurants set lat=32.99, lng=72.4156, radius_km=3 where id='${BP.id}'`);
      const a = await adminPage();
      await T.go(a, `/admin/shops/${sql(`select store_type_id from restaurants where id='${BP.id}'`)}/${BP.id}`, 6000);
      const det = a.getByRole('tab', { name: /Details/ }); if (await det.count()) { await det.first().click(); await a.waitForTimeout(3000); }
      // Scroll beside the form, not over the map.
      const t = await allText(a, 1150, 500, 8);
      ok('a shop outside the city circle gets a warning in the form', /outside the city circle/.test(t), (t.match(/[^|]*outside[^|]*/i) || [''])[0]);
      ok('the city circle still decides: a point inside the shop radius but outside the city is refused', q(33.0, 72.4156).ok === false);
      sql(`update restaurants set lat=null, lng=null, radius_km=null where id='${BP.id}'`);
    }

    // ---------------- m. CSV ----------------
    if (ONLY.includes('m')) {
      const a = await adminPage();
      const open = async () => {
        await T.go(a, `/admin/items?shop=${BP.id}`, 3500);
        await a.getByRole('button', { name: /^Add from a file/ }).first().click(); await a.waitForTimeout(1500);
      };
      const upload = async (buf, name = 'items.csv') => {
        const fc = a.waitForEvent('filechooser', { timeout: 8000 });
        await a.getByRole('button', { name: /^(Choose a CSV file|Choose another file)/ }).click();
        (await fc).setFiles({ name, mimeType: 'text/csv', buffer: buf }); await a.waitForTimeout(4000);
      };
      const csv = 'category,name,price,unit,description\r\n' +
        'Autotest CSV Mithai,Autotest CSV گلاب جامن,"Rs 1,200",1 kg,"Fresh, soft ""best"" one\nsecond line"\r\n' +
        'Autotest CSV Mithai,Autotest CSV Barfi,450,,\r\n';
      await open(); await upload(Buffer.from(csv, 'utf8'));
      let t = await T.text(a);
      ok('Urdu name, "Rs 1,200", quotes and a line break read as 2 new items', /New 2/.test(t) && /Rs 1,200/.test(t) && /گلاب جامن/.test(t), t.slice(0, 300));
      await a.getByRole('button', { name: /^Add 2 items/ }).click(); await a.waitForTimeout(3500);
      const row = sql(`select price::int||'|'||description from menu_items where name='Autotest CSV گلاب جامن'`);
      ok('saved with price 1200 and the description with its line break and quotes', row === '1200|Fresh, soft "best" one\nsecond line', JSON.stringify(row));
      await a.keyboard.press('Escape'); await a.waitForTimeout(800);
      await open(); await upload(Buffer.from(csv, 'utf8'));
      t = await T.text(a);
      ok('the same file twice: everything is Same, nothing to add', /Same 2/.test(t) && !/New [1-9]/.test(t));
      ok('…and the main button says there is nothing to change', await a.getByRole('button', { name: /^Add \d+ item/ }).count() === 0);
      await a.keyboard.press('Escape'); await a.waitForTimeout(800);
      let big = 'category,name,price\r\n';
      for (let i = 1; i <= 1000; i++) big += `Autotest CSV Bulk,Autotest CSV Bulk ${i},${100 + i}\r\n`;
      await open(); const t0 = Date.now(); await upload(Buffer.from(big, 'utf8'));
      t = await T.text(a);
      ok('1,000 rows: preview with 1000 new', /New 1,?000/.test(t), `${Date.now() - t0} ms`);
      await a.getByRole('button', { name: /^Add 1,?000 items/ }).click(); await a.waitForTimeout(8000);
      ok('1,000 drafts saved', sql(`select count(*) from menu_items where name like 'Autotest CSV Bulk %' and is_draft`) === '1000');
      await a.getByRole('button', { name: /^Publish all/ }).click(); await a.waitForTimeout(4000);
      ok('Publish all publishes them', sql(`select count(*) from menu_items where name like 'Autotest CSV Bulk %' and not is_draft`) === '1000');
      await a.keyboard.press('Escape').catch(() => {});
      await open(); await upload(Buffer.from(big + 'Autotest CSV Bulk,Autotest CSV Bulk 1001,5\r\n', 'utf8'));
      ok('1,001 rows are refused with a sentence', /1,000|too many/i.test(await T.text(a)));
      await a.keyboard.press('Escape').catch(() => {});
      sql(`delete from menu_items where name like 'Autotest CSV%'`); sql(`delete from categories where name like 'Autotest CSV%'`);
    }

    // ---------------- n. Phone order ----------------
    if (ONLY.includes('n')) {
      const a = await adminPage();
      // The admin page must play nothing for a phone order.
      await a.evaluate(() => { window.__plays = 0; const o = HTMLMediaElement.prototype.play; HTMLMediaElement.prototype.play = function () { window.__plays++; return o.apply(this, arguments); }; });
      sql(`update settings set is_open=false`);
      await T.go(a, '/admin/orders', 3500);
      await a.evaluate(() => { window.__plays = 0; const o = HTMLMediaElement.prototype.play; HTMLMediaElement.prototype.play = function () { window.__plays++; return o.apply(this, arguments); }; });
      await a.getByRole('button', { name: /^Phone order/ }).first().click(); await a.waitForTimeout(2500);
      let t = await T.text(a);
      ok('store closed: a small note, the form still works', /closed for customers/.test(t));
      await fillBox(a, /^Customer's phone/, '03001234569'); await a.waitForTimeout(1500);
      ok('a new number fills nothing in', !/Known number/.test(await T.text(a)));
      await fillBox(a, /^Customer's name/, 'Autotest New Caller');
      for (const name of ['Autotest Zinger Burger', 'Autotest Chicken Karahi']) {
        await fillBox(a, /^Search items from any shop/, name); await a.waitForTimeout(900);
        await a.getByText(new RegExp('^' + name + '$')).first().click({ timeout: 5000 }).catch(() => a.getByRole('button', { name: new RegExp(name) }).first().click()); await a.waitForTimeout(600);
      }
      await fillBox(a, /^House, street or shop/, 'Autotest Caller Street');
      await a.getByRole('switch', { name: /No pin, set the fee by hand/ }).first().click(); await a.waitForTimeout(400);
      await fillBox(a, /^Delivery fee/, '150');
      await a.getByRole('button', { name: /^Save order/ }).click(); await a.waitForTimeout(4500);
      const o = JSON.parse(sql(`select row_to_json(x) from (select id, order_number, status, source, total, (select count(*) from order_stores s where s.order_id=o.id) as shops from orders o where customer_phone='03001234569') x`) || 'null');
      ok('two shops, no pin, store closed: saved Confirmed from the phone', o && o.status === 'confirmed' && o.source === 'phone' && Number(o.shops) === 2, JSON.stringify(o));
      ok('no sound played for it', await a.evaluate(() => window.__plays) === 0);
      // The caller finds it with Find my order.
      const ctx = await T.context(b, 390, 844); const p = await ctx.newPage(); watch(p);
      await T.go(p, '/orders', 3500);
      await T.fill(p, /^Order number/, o ? o.order_number : 'FF-0000');
      await T.fill(p, /^Phone/, '03001234569');
      await p.getByRole('button', { name: /^Find order/ }).click(); await p.waitForTimeout(3500);
      t = await T.text(p);
      ok('the caller finds it with Find my order', o && (t.includes(o.order_number) || /\/order\//.test(p.url())), p.url());
      await ctx.close();
      sql(`update settings set is_open=${was.is_open}`);
    }

    // ---------------- o. Call ----------------
    if (ONLY.includes('o')) {
      const ctx = await T.context(b, 360, 740); const p = await ctx.newPage(); watch(p);
      await T.go(p, '/', 1500); await setLoc(p, NEAR); await T.go(p, '/', 3500);
      sql(`update settings set contact_number='03111234567'`);
      let seen = false;
      for (let i = 0; i < 20 && !seen; i++) { await p.waitForTimeout(1000); seen = /0311 1234567/.test(await allText(p, 180, 400, 10)); }
      ok('a number changed in Settings shows without a refresh', seen);
      sql(`update settings set contact_number='${was.contact_number}'`);
      // The floating button covers nothing at 360 px: at the end of each page nothing tappable sits under it.
      for (const path of ['/', '/items', `/r/${BP.id}`, '/orders', '/privacy']) {
        await T.go(p, path, 3000);
        await p.mouse.move(180, 400); for (let i = 0; i < 30; i++) { await p.mouse.wheel(0, 800); await p.waitForTimeout(120); }
        await p.waitForTimeout(800);
        const fab = await p.getByRole('button', { name: 'Call or WhatsApp us' }).boundingBox().catch(() => null);
        if (!fab) { ok(`${path}: floating button present`, false); continue; }
        const hits = await p.evaluate(f => [...document.querySelectorAll('flt-semantics[role=button], flt-semantics[role=link], flt-semantics input, input, textarea')]
          .map(e => ({ r: e.getBoundingClientRect(), n: e.getAttribute('aria-label') || e.textContent }))
          .filter(x => x.n !== 'Call or WhatsApp us' && x.r.width > 0 && x.r.left < f.x + f.width && x.r.right > f.x && x.r.top < f.y + f.height && x.r.bottom > f.y)
          .map(x => x.n), fab);
        ok(`${path}: at the end of the page the button covers nothing`, hits.length === 0, hits.join(', '));
      }
      await p.screenshot({ path: SHOTS + '/s26_fab360.png' });
      await ctx.close();
    }

    // ---------------- p. Map ----------------
    if (ONLY.includes('p')) {
      const ctx = await T.context(b, 390, 740, { permissions: [] }); const p = await ctx.newPage(); watch(p);
      await T.go(p, '/', 3500);
      await p.getByRole('button', { name: /Set your location/ }).first().click(); await p.waitForTimeout(4000);
      await p.getByRole('button', { name: /^Use my current location/ }).click(); await p.waitForTimeout(3000);
      ok('GPS refused: a sentence, and the map can still be moved', /couldn't get your location/.test(await T.text(p)));
      await ctx.close();
      const g = await T.context(b, 390, 740, { permissions: ['geolocation'], geolocation: { latitude: NEAR.lat, longitude: NEAR.lng } }); const q = await g.newPage(); watch(q);
      await T.go(q, '/', 3500);
      await q.getByRole('button', { name: /Set your location/ }).first().click(); await q.waitForTimeout(4000);
      await q.getByRole('button', { name: /^Use my current location/ }).click(); await q.waitForTimeout(4000);
      ok('GPS allowed: no refusal sentence', !/couldn't get your location/.test(await T.text(q)));
      // Keyboard open at 740 px: the address field stays visible and Confirm is reachable.
      const box = q.getByRole('textbox').first();
      if (await box.count()) {
        await box.click({ force: true }); await q.setViewportSize({ width: 390, height: 440 }); await q.waitForTimeout(1200);
        const r = await box.boundingBox().catch(() => null);
        ok('with the keyboard open the field stays on screen', r && r.y >= 0 && r.y + r.height <= 440, JSON.stringify(r));
        await q.setViewportSize({ width: 390, height: 740 }); await q.waitForTimeout(600);
      }
      await g.close();
      const d = await T.context(b, 390, 740); const m = await d.newPage(); watch(m);
      await m.route(/openfreemap|maplibre|\/assets\/maplibre/, r => r.abort());
      await T.go(m, '/', 3500);
      await m.getByRole('button', { name: /Set your location/ }).first().click(); await m.waitForTimeout(9000);
      const t = await T.text(m);
      ok("the map doesn't load: a sentence with Try again and Call us", /The map didn't load/.test(t) && /Try again/.test(t) && /Call us/.test(t));
      await d.close();
    }

    // ---------------- q. Reports against a hand count ----------------
    if (ONLY.includes('q')) {
      const day = sql(`select to_char((now() at time zone 'Asia/Karachi')::date, 'YYYY-MM-DD')`);
      const hand = JSON.parse(sql(`select row_to_json(x) from (select count(*) as orders, count(*) filter (where status='delivered') as delivered,
        coalesce(sum(total) filter (where status='delivered'), 0) as sales from orders where (created_at at time zone 'Asia/Karachi')::date = '${day}') x`));
      const rep = JSON.parse(sql(`select row_to_json(x) from (select orders, delivered, sales from daily_report where day='${day}') x`) || '{"orders":0,"delivered":0,"sales":0}');
      ok('daily_report matches a hand count of today\'s orders', Number(rep.orders) === Number(hand.orders) && Number(rep.delivered) === Number(hand.delivered) && Number(rep.sales) === Number(hand.sales), JSON.stringify({ hand, rep }));
      const kinds = JSON.parse(sql(`select coalesce(sum(orders),0) as n from kind_report where day='${day}'`));
      ok('kind_report adds up to the same orders', Number(kinds) === Number(hand.orders), `${kinds} vs ${hand.orders}`);
      const old = sql(`select coalesce(sum(orders),0)||'|'||coalesce(sum(sales),0) from daily_report where day < '${day}'`);
      const oldHand = sql(`select count(*)||'|'||coalesce(sum(total) filter (where status='delivered'),0) from orders where (created_at at time zone 'Asia/Karachi')::date < '${day}'`);
      ok('older days are unchanged and still match', old === oldHand, `${old} vs ${oldHand}`);
      const a = await adminPage();
      await T.go(a, '/admin/reports', 4000);
      // The range is a menu chip: open it, then pick Today.
      await a.getByRole('button', { name: /Last 30 days/ }).first().click().catch(() => {}); await a.waitForTimeout(800);
      await a.getByRole('menuitem', { name: /^Today/ }).or(a.getByRole('button', { name: /^Today/ })).or(a.getByText(/^Today$/)).first().click().catch(() => {}); await a.waitForTimeout(2500);
      const t = await T.text(a);
      ok('the Reports page shows the same order count today', t.includes(`Orders: ${hand.orders}`), (t.match(/Orders: \d+/) || [''])[0]);
    }

    // ---------------- r. Customer, admin and rider together ----------------
    if (ONLY.includes('r')) {
      const ctx = await T.context(b, 390, 844); const p = await ctx.newPage(); watch(p);
      await T.go(p, '/', 1500); await setLoc(p, NEAR); await cartWith(p, [zLine]);
      await T.go(p, '/order', 3500);
      await T.fill(p, /^House, street or shop/, 'Autotest Together House');
      await T.fill(p, /^Name/, 'Autotest Together');
      await T.fill(p, /^Phone/, PH);
      await p.evaluate(() => document.activeElement && document.activeElement.blur());
      const a = await adminPage();
      await T.go(a, '/admin/orders', 3500);
      await p.getByRole('button', { name: /^Place order/ }).first().click();
      await p.waitForURL(/confirmed/, { timeout: 12000 }).catch(() => {});
      const id = (p.url().match(/\/order\/([0-9a-f-]+)/) || [])[1];
      let seen = false;
      for (let i = 0; i < 15 && !seen; i++) { await a.waitForTimeout(1000); seen = /Autotest Together/.test(await T.text(a)); }
      ok('the new order shows on admin Orders without a refresh', seen);
      await T.go(p, `/order/${id}`, 3000);
      sql(`update orders set status='confirmed', confirmed_at=now() where id='${id}'`);
      seen = false;
      for (let i = 0; i < 15 && !seen; i++) { await p.waitForTimeout(1000); seen = /Confirmed|Preparing/.test(await T.text(p)); }
      ok('a change by the admin shows on the customer\'s tracking without a refresh', seen);
      sql(`insert into rider_links (order_id, rider_name, rider_phone) values ('${id}', 'Autotest Rider', '03001234560') on conflict do nothing`);
      const token = sql(`select token from rider_links where order_id='${id}'`);
      if (token) {
        const rctx = await T.context(b, 390, 844); const r = await rctx.newPage(); watch(r);
        await T.go(r, `/rider-job/${token}`, 3500);
        await r.getByRole('button', { name: /^Picked/ }).first().click(); await r.waitForTimeout(12000);
        seen = false;
        for (let i = 0; i < 15 && !seen; i++) { await p.waitForTimeout(1000); seen = /Out for delivery, \d|On the way|Picked up/.test(await T.text(p)); }
        ok('a step on the rider link shows on the customer\'s tracking without a refresh', seen, sql(`select status||' '||coalesce((select string_agg(coalesce(picked_at::text,'-'),',') from order_stores where order_id=o.id),'') from orders o where id='${id}'`) + ' | ' + ((await T.text(p)).match(/[^|]{0,60}(Confirmed|Preparing|On the way|Picked)[^|]{0,60}/) || [''])[0]);
        await T.go(a, `/admin/orders/${id}`, 3500);
        ok('…and on the admin order', /Picked up|On the way/.test(await T.text(a)));
        await rctx.close();
      } else ok('rider link could be made for the order', false, 'no token');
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
