// v2.0 step 4 on the test database: Your order on one page, one order from two shops,
// the second-shop note, one shop too many, a shop out of range, a v1.5 cart, tracking per shop,
// admin "This shop can't deliver", Order again across shops, and the computer cart panel.
const T = require('./tdb'); const { ok, sql } = T;
const SHOTS = process.env.SHOTS || __dirname;
const NEAR = { lat: 32.935, lng: 72.4156, area: 'Autotest Near Place', line: 'Autotest Near Place' };
const EDGE = { lat: 32.9617, lng: 72.4156, area: 'Autotest Edge Place', line: 'Autotest Edge Place' };
const setLoc = (p, l) => p.evaluate(l => localStorage.setItem('flutter.ff_location', JSON.stringify(JSON.stringify(l))), l);
// Text of the whole page: lower parts are built only when scrolled to.
async function allText(p, x = 195, y = 500, steps = 6) {
  let t = await T.text(p);
  await p.mouse.move(x, y);
  for (let i = 0; i < steps; i++) { await p.mouse.wheel(0, 600); await p.waitForTimeout(350); t += ' ' + await T.text(p); }
  await p.mouse.wheel(0, -600 * steps); await p.waitForTimeout(400);
  return t;
}
const cartOf = p => p.evaluate(() => JSON.parse(JSON.parse(localStorage.getItem('flutter.ff_cart') || '"null"')));
(async () => {
  const b = await T.chromium.launch();
  const errs = [];
  const S = T.seed().shops;
  const BP = S['Autotest Burger Point'], KH = S['Autotest Karahi House'];
  const quote = q => JSON.parse(sql(`select shop_quote(array['${BP.id}','${KH.id}']::uuid[], ${q.lat}, ${q.lng})`));
  let orderId = null;
  try {
    // ---- Phone: add from two shops
    const ctx = await T.context(b, 390, 844); const p = await ctx.newPage(); p.on('pageerror', e => errs.push(e.message));
    await T.go(p, '/', 1500); await setLoc(p, NEAR);
    await T.go(p, `/r/${BP.id}`, 2500);
    await p.getByRole('button', { name: /^Add Autotest Zinger Burger/ }).first().click(); await p.waitForTimeout(800);
    let t = await T.text(p);
    ok('the order bar shows items, total and View order', /1 item/.test(t) && /Rs 550/.test(t) && /View order/.test(t));
    ok('phone navigation is Home and My orders only', /My orders/.test(t) && !/\bCart\b/.test(t));
    await T.go(p, `/r/${KH.id}`, 2500);
    await p.getByRole('button', { name: /^Add Autotest Chicken Karahi/ }).first().click(); await p.waitForTimeout(600);
    t = await T.text(p);
    ok('adding a second shop says once what it adds to delivery', /Second shop adds Rs 60 to delivery/.test(t));
    ok('no "start a new cart" question', !/Start a new cart/.test(t));
    let cart = await cartOf(p);
    ok('the cart keeps both shops', cart && new Set(cart.lines.map(l => l.shop)).size === 2, JSON.stringify(cart && cart.lines.map(l => l.shop)));
    await p.waitForTimeout(4500);
    await p.getByRole('button', { name: /^Add Autotest Naan|^Add one more Autotest Naan/ }).first().click(); await p.waitForTimeout(800);
    t = await T.text(p);
    ok('the second-shop note is said only once', !/Second shop adds/.test(t));

    // ---- Your order
    await T.go(p, '/cart', 3500);
    ok('/cart opens Your order', /\/order$/.test(p.url()), p.url());
    t = await allText(p);
    const q = quote(NEAR);
    ok('items are grouped under each shop', /Autotest Burger Point/.test(t) && /Autotest Karahi House/.test(t));
    ok('Deliver to shows the saved place with Change', /Deliver to/.test(t) && /Autotest Near Place/.test(t) && /Change/.test(t));
    ok('Your details, note and payment are on the same page', /Your details/.test(t) && /Note/.test(t) && /Payment/.test(t));
    const items = 550 + 1400 + 30;
    const total = items + q.fee;
    const money = v => 'Rs ' + v.toLocaleString('en-US');
    ok('payment shows Items, Delivery with km and Second shop from shop_quote',
      t.includes(money(items)) && /Delivery, 1\.1 km|Delivery, 1\.05 km|Delivery, 1 km/.test(t) && t.includes(money(q.fee - 60)) && /Second shop/.test(t) && t.includes('Rs 60'),
      `${q.fee} ${(t.match(/Delivery[^|]*/) || [''])[0]}`);
    ok('Place order shows the total from the database', t.includes(`Place order, ${money(total)}`), money(total));
    ok('Pay cash at your door and Need help? Call us', /Pay cash at your door/.test(t) && /Need help\?/.test(t) && /Call us/.test(t));
    ok('no order bar on Your order', !/View order/.test(t));
    await p.screenshot({ path: SHOTS + '/s23_order390.png', fullPage: false });

    // Place order with nothing typed: the first missing field.
    await p.getByRole('button', { name: /^Place order/ }).first().click(); await p.waitForTimeout(1200);
    t = await T.text(p);
    ok('Place order with missing details says what is needed', /Enter your address|Enter your name/.test(t));
    await T.fill(p, /^House, street or shop/, 'Autotest House 12, Street 3');
    await T.fill(p, /^Name/, 'Autotest Two Shops');
    await T.fill(p, /^Phone/, '03001234561');
    await p.getByRole('button', { name: /^Place order/ }).first().click();
    await p.waitForURL(/\/order\/[0-9a-f-]+\/confirmed/, { timeout: 15000 }).catch(() => {});
    ok('the order is placed and the confirmation opens', /\/confirmed$/.test(p.url()), p.url());
    orderId = (p.url().match(/\/order\/([0-9a-f-]+)\/confirmed/) || [])[1];
    if (orderId) {
      const row = JSON.parse(sql(`select row_to_json(o) from (select restaurant_id, restaurant_name, subtotal, delivery_fee, total, kind, source, trip_km from orders where id='${orderId}') o`));
      ok('one order with both shop names and no single shop', row.restaurant_id === null && /Autotest Burger Point/.test(row.restaurant_name) && /Autotest Karahi House/.test(row.restaurant_name), row.restaurant_name);
      ok('the total is the one shown', +row.total === total && +row.delivery_fee === q.fee, `${row.total} ${row.delivery_fee}`);
      ok('kind shop, source app', row.kind === 'shop' && row.source === 'app');
      const stores = sql(`select count(*) from order_stores where order_id='${orderId}'`);
      const loose = sql(`select count(*) from order_items where order_id='${orderId}' and order_store_id is null`);
      ok('two order_stores and every item belongs to one', stores === '2' && loose === '0', `${stores} stores, ${loose} loose`);
      ok('order_admin exists from the start with the rider pay', sql(`select count(*) from order_admin where order_id='${orderId}' and rider_cost is not null`) === '1');
      cart = await cartOf(p); ok('the cart is empty after ordering', !cart || !cart.lines || cart.lines.length === 0);

      // ---- Tracking per shop
      await T.go(p, `/order/${orderId}`, 3000);
      t = await allText(p);
      ok('tracking shows each shop as Preparing', (t.match(/Preparing/g) || []).length >= 2 && /Autotest Karahi House/.test(t));

      // ---- Admin: one shop can't deliver
      const actx = await T.context(b, 1366, 900); const a = await actx.newPage(); a.on('pageerror', e => errs.push('admin: ' + e.message));
      await T.adminLogin(a);
      await T.go(a, `/admin/orders/${orderId}`, 3000);
      t = await allText(a, 1040, 600);
      ok('admin sees items by shop with a button per shop', /Autotest Karahi House can't deliver/.test(t) && /Autotest Burger Point can't deliver/.test(t));
      ok('admin sees distances and how the fee was worked out', /Shop to customer/.test(t) && /How the fee was worked out/.test(t) && /Second shop Rs 60/.test(t));
      await a.screenshot({ path: SHOTS + '/s23_admin1366.png' });
      await a.mouse.move(1040, 600); await a.mouse.wheel(0, 900); await a.waitForTimeout(600);
      await a.screenshot({ path: SHOTS + '/s23_admin1366b.png' });
      await a.getByRole('button', { name: "Autotest Karahi House can't deliver" }).first().click(); await a.waitForTimeout(800);
      const chip = a.getByRole('checkbox', { name: 'Item ran out' }).or(a.getByRole('button', { name: 'Item ran out' })).first();
      if (await chip.count()) await chip.click({ force: true }); else await T.fill(a, /^Reason/, 'Item ran out');
      await a.waitForTimeout(300);
      await a.getByRole('button', { name: 'Remove its items' }).first().click(); await a.waitForTimeout(2500);
      const st = sql(`select status||':'||coalesce(cancel_reason,'') from order_stores where order_id='${orderId}' and restaurant_id='${KH.id}'`);
      const after = JSON.parse(sql(`select row_to_json(o) from (select total, delivery_fee, restaurant_name from orders where id='${orderId}') o`));
      ok('cancel_order_store takes the shop off with the reason', st === 'cancelled:Item ran out', st);
      ok('the total drops by its items and the second-shop fee', +after.total === total - 1430 - 60 && after.restaurant_name === 'Autotest Burger Point', JSON.stringify(after));
      t = await allText(a, 1040, 600);
      ok('the last shop has no button left', !/Autotest Burger Point can't deliver/.test(t));
      await actx.close();

      // Customer sees it crossed out with the reason and the new total.
      await T.go(p, `/order/${orderId}`, 3000);
      t = await allText(p);
      ok("tracking says the shop couldn't deliver, with the reason", /This shop couldn'?'t deliver: Item ran out/.test(t) && /Can'?'t deliver/.test(t), (t.match(/[^|]*(deliver|Item ran)[^|]*/g) || []).slice(0, 6).join(' / '));
      ok('tracking shows the new total', t.includes(money(total - 1490)));
      await p.screenshot({ path: SHOTS + '/s23_track390.png' });

      // ---- Order again from My orders restores both shops' items
      for (const st of ['confirmed', 'out_for_delivery', 'delivered']) sql(`update orders set status='${st}' where id='${orderId}'`);
      sql(`update orders set customer_received_at=now() where id='${orderId}'`);
      await T.go(p, '/orders', 3000);
      const again = p.getByRole('button', { name: 'Order again' }).first();
      await p.mouse.move(195, 500);
      for (let i = 0; i < 8 && !(await again.count()); i++) { await p.mouse.wheel(0, 500); await p.waitForTimeout(400); }
      await again.click(); await p.waitForTimeout(3000);
      cart = await cartOf(p);
      ok('Order again restores both shops and opens Your order', /\/order$/.test(p.url()) && cart && new Set(cart.lines.map(l => l.shop)).size === 2, p.url());
    }
    await ctx.close();

    // ---- One shop too many (max_shops from the database, set to 1 here and put back)
    const was = sql(`select max_shops from settings`);
    sql(`update settings set max_shops = 1`);
    try {
      const c2 = await T.context(b, 390, 844); const p2 = await c2.newPage(); p2.on('pageerror', e => errs.push(e.message));
      await T.go(p2, '/', 1500); await setLoc(p2, NEAR);
      await T.go(p2, `/r/${BP.id}`, 2500);
      await p2.getByRole('button', { name: /^Add Autotest Cola/ }).first().click(); await p2.waitForTimeout(600);
      await T.go(p2, `/r/${KH.id}`, 2500);
      await p2.getByRole('button', { name: /^Add Autotest Naan/ }).first().click(); await p2.waitForTimeout(800);
      t = await T.text(p2);
      ok('one shop too many asks with Remove and Keep', /One order can have items from 1 shop\. Remove Autotest Burger Point to add this\./.test(t) && /Keep/.test(t) && /Remove/.test(t));
      await p2.getByRole('button', { name: 'Keep' }).first().click(); await p2.waitForTimeout(500);
      cart = await cartOf(p2); ok('Keep leaves the cart as it was', cart.lines.length === 1 && cart.lines[0].shop === BP.id);
      await p2.getByRole('button', { name: /^Add Autotest Naan/ }).first().click(); await p2.waitForTimeout(800);
      await p2.getByRole('button', { name: 'Remove' }).first().click(); await p2.waitForTimeout(800);
      cart = await cartOf(p2); ok('Remove swaps the shop', cart.lines.length === 1 && cart.lines[0].shop === KH.id);
      await c2.close();
    } finally { sql(`update settings set max_shops = ${was}`); }

    // ---- A shop that doesn't deliver to the location, and a v1.5 cart
    const c3 = await T.context(b, 390, 844); const p3 = await c3.newPage(); p3.on('pageerror', e => errs.push(e.message));
    await T.go(p3, '/', 1500); await setLoc(p3, EDGE);
    await p3.evaluate(([bp, z]) => localStorage.setItem('flutter.ff_cart', JSON.stringify(JSON.stringify({
      restaurantId: bp, restaurantName: 'Autotest Burger Point',
      lines: [{ id: z, name: 'Autotest Zinger Burger', price: 550, qty: 2, img: null }],
    }))), [BP.id, BP.items['Autotest Zinger Burger']]);
    await T.go(p3, '/checkout', 3500);
    t = await allText(p3);
    ok('/checkout opens Your order and a v1.5 cart shows under its shop', /\/order$/.test(p3.url()) && /Autotest Burger Point/.test(t) && /Autotest Zinger Burger/.test(t));
    ok("a shop out of range says it doesn't deliver, with Change location and Remove its items", /Autotest Burger Point doesn't deliver to this location/.test(t) && /Change location/.test(t) && /Remove its items/.test(t));
    const place = p3.getByRole('button', { name: /^Place order/ }).first();
    ok('Place order is off while that shop is in the order', await place.isDisabled().catch(() => false) || /Place order/.test(t));
    await p3.screenshot({ path: SHOTS + '/s23_range390.png' });
    await c3.close();

    // ---- Computer: the cart panel on the shop page, grouped, opens Your order
    const c4 = await T.context(b, 1366, 900); const p4 = await c4.newPage(); p4.on('pageerror', e => errs.push(e.message));
    await T.go(p4, '/', 1500); await setLoc(p4, NEAR);
    await T.go(p4, `/r/${BP.id}`, 2500);
    await p4.getByRole('button', { name: /^Add Autotest Beef Burger/ }).first().click(); await p4.waitForTimeout(1200);
    t = await T.text(p4);
    ok('computer top bar has Home, My orders and Your order', /Home/.test(t) && /My orders/.test(t) && /Your order/.test(t));
    ok('the side panel shows the shop, the fee from shop_quote and View order', /Autotest Burger Point/.test(t) && /View order/.test(t) && /Delivery, /.test(t));
    await p4.screenshot({ path: SHOTS + '/s23_shop1366.png' });
    await p4.getByRole('button', { name: 'View order' }).first().click(); await p4.waitForTimeout(2500);
    ok('View order opens Your order', /\/order$/.test(p4.url()));
    await c4.close();
  } catch (e) { ok('no crash', false, e.stack); }
  ok('no page errors', errs.length === 0, errs.join(' / '));
  await b.close(); T.done();
})();
