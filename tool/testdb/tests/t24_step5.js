// v2.0 step 5 on the test database: Rider bulao (Send a parcel, Buy for me), the confirmed page
// and tracking words, the rider's private link (pick up, Undo, bad internet, bought, delivered),
// and in admin the rider link, payment first, "The customer didn't take it" and the advance back.
const T = require('./tdb'); const { ok, sql } = T;
const SHOTS = process.env.SHOTS || __dirname;
const NEAR = { lat: 32.935, lng: 72.4156, area: 'Autotest Near Place', line: 'Autotest Near Place' };
const setLoc = (p, l) => p.evaluate(l => localStorage.setItem('flutter.ff_location', JSON.stringify(JSON.stringify(l))), l);
const money = v => 'Rs ' + Math.round(v).toLocaleString('en-US');
const PHONE = '03001234562';
async function allText(p, x = 195, y = 500, steps = 6) {
  let t = await T.text(p);
  await p.mouse.move(x, y);
  for (let i = 0; i < steps; i++) { await p.mouse.wheel(0, 600); await p.waitForTimeout(350); t += ' ' + await T.text(p); }
  await p.mouse.wheel(0, -600 * steps); await p.waitForTimeout(400);
  return t;
}
// Lower fields sit behind the bottom bar until scrolled to: bring the field into view first.
async function fillAt(p, re, v, x = 195) {
  const box = () => p.getByRole('textbox', { name: re }).first().boundingBox().catch(() => null);
  await p.mouse.move(x, 300);
  for (let i = 0; i < 12; i++) {
    const bx = await box();
    if (bx && bx.y > 90 && bx.y + bx.height < 560) break;
    await p.mouse.wheel(0, bx && bx.y < 90 ? -250 : 250); await p.waitForTimeout(350);
  }
  // Wait until the field stops moving (a scroll animation may still run).
  let last = null;
  for (let i = 0; i < 10; i++) {
    const bx = await box(); if (bx && last && Math.abs(bx.y - last.y) < 1) break; last = bx; await p.waitForTimeout(250);
  }
  // Tap, then give the focus time to move before select-all and typing.
  await p.getByRole('textbox', { name: re }).first().click({ force: true }); await p.waitForTimeout(450);
  await p.keyboard.press('Control+A'); await p.keyboard.press('Backspace'); if (v) await p.keyboard.type(v); await p.waitForTimeout(250);
  // Leave the field: with the accessibility layer on, a focused field scrolled off screen loses its text.
  await p.evaluate(() => document.activeElement && document.activeElement.blur()); await p.waitForTimeout(300);
}
async function clickAt(p, re, x = 195, roles = ['button']) {
  const loc = () => roles.map(r => p.getByRole(r, { name: re })).reduce((a, b) => a.or(b)).first();
  await p.mouse.move(x, 300);
  for (let i = 0; i < 14; i++) {
    const bx = await loc().boundingBox().catch(() => null);
    if (bx && bx.y > 90 && bx.y + bx.height < 600) break;
    await p.mouse.wheel(0, bx && bx.y < 90 ? -250 : 250); await p.waitForTimeout(350);
  }
  await p.waitForTimeout(500);
  await loc().click();
}
const row = (id, cols) => JSON.parse(sql(`select row_to_json(o) from (select ${cols} from orders where id='${id}') o`) || 'null');
const pointQuote = (kind, pick) => JSON.parse(sql(`select point_quote('${kind}', ${pick ? pick.lat : 'null'}, ${pick ? pick.lng : 'null'}, ${NEAR.lat}, ${NEAR.lng})`));
async function placeAndGetId(p) {
  if (process.env.DEBUG) {
    const boxes = p.getByRole('textbox'); const n = await boxes.count();
    for (let i = 0; i < n; i++) console.log('  field', await boxes.nth(i).getAttribute('aria-label'), '=', await boxes.nth(i).inputValue().catch(() => '?'));
    await p.screenshot({ path: SHOTS + '/dbg_before_call' + (++global.nshot || (global.nshot = 1)) + '.png' });
  }
  await p.getByRole('button', { name: /^Call a rider/ }).first().click();
  if (process.env.DEBUG) { await p.waitForTimeout(2500); console.log('  after Call a rider:', (await T.text(p)).slice(0, 1500)); }
  await p.waitForURL(/\/order\/[0-9a-f-]+\/confirmed/, { timeout: 15000 }).catch(() => {});
  return (p.url().match(/\/order\/([0-9a-f-]+)\/confirmed/) || [])[1];
}

(async () => {
  const b = await T.chromium.launch();
  const errs = [];
  const made = [];
  try {
    const ctx = await T.context(b, 390, 844); const p = await ctx.newPage(); p.on('pageerror', e => errs.push(e.message));
    if (process.env.DEBUG) {
      p.on('request', q => { if (/rpc\/create_order/.test(q.url())) console.log('  create_order', (q.postData() || '').slice(0, 500)); });
      p.on('response', async q => { if (/rpc\/create_order/.test(q.url())) console.log('  reply', q.status(), (await q.text()).slice(0, 200)); });
    }
    await T.go(p, '/', 1500); await setLoc(p, NEAR);

    // ---- Buy for me
    await T.go(p, '/rider?for=errand', 3000);
    let t = await allText(p);
    ok('/rider?for=errand opens Buy for me', /What should we buy\?/.test(t) && /From which shop\?/.test(t));
    ok('both tabs are there', /Send a parcel/.test(t) && /Buy for me/.test(t));
    ok('the amount helper uses the Rates numbers', /Up to Rs 3,000\. Above Rs 1,000 you pay for the items first\./.test(t));
    ok('the receipt sentence is above the button', /You see the shop'{1,2}s receipt before you pay/.test(t) && /you still owe its price/.test(t), (t.match(/You see[^|]{0,140}/) || [''])[0]);
    ok('what is not allowed is said', /prescription medicine, cigarettes/.test(t));
    ok('Need help? Call us under the button', /Need help\?/.test(t) && /Call us/.test(t));
    ok('no order bar on Rider bulao', !/View order/.test(t));

    await fillAt(p, /^What should we buy/, 'Autotest 2 kg sugar, 1 dozen eggs');
    // Switching tabs keeps what was typed
    await p.getByRole('button', { name: /Send a parcel/ }).first().click(); await p.waitForTimeout(900);
    t = await T.text(p);
    ok('the parcel tab opens with its own fields', /What is it\?/.test(t));
    await p.getByRole('button', { name: /Buy for me/ }).first().click(); await p.waitForTimeout(900);
    const kept = await p.getByRole('textbox', { name: /^What should we buy/ }).first().inputValue().catch(() => '');
    ok('switching tabs keeps what was typed', /Autotest 2 kg sugar/.test(kept), kept);

    await fillAt(p, /^Don't spend more than/, '800');
    const qe = pointQuote('errand', null);
    await p.waitForTimeout(1500);
    t = await allText(p);
    ok('payment shows Items "Price on the receipt"', /Price on the receipt/.test(t));
    ok('rider fee with km from point_quote', t.includes(money(qe.fee)) && /Rider fee, [\d.]+ km/.test(t), `${qe.fee} ${qe.trip_km}`);
    ok('You pay at most = limit + fee', t.includes(money(800 + qe.fee)), money(800 + qe.fee));
    ok('no payment-first note at Rs 800', !/We call you to confirm and tell you where to send/.test(t));
    await p.screenshot({ path: SHOTS + '/s24_errand390.png' });

    // Missing details: the first missing field
    await p.getByRole('button', { name: /^Call a rider/ }).first().click(); await p.waitForTimeout(1200);
    t = await T.text(p);
    ok('Call a rider with missing details says what is needed', /Enter your address|Enter your name/.test(t));
    await fillAt(p, /^House, street or shop/, 'Autotest House 5');
    await fillAt(p, /^Name/, 'Autotest Errand');
    await fillAt(p, /^Phone/, PHONE);
    const e1 = await placeAndGetId(p);
    ok('Buy for me is ordered and the confirmation opens', !!e1, p.url());
    if (e1) {
      made.push(e1);
      const r = row(e1, 'kind, goods_limit, advance_required, delivery_fee, total, what, restaurant_name, status');
      ok('kind errand, limit 800, no payment first', r.kind === 'errand' && +r.goods_limit === 800 && !r.advance_required, JSON.stringify(r));
      ok('the fee is point_quote\'s', +r.delivery_fee === qe.fee && +r.total === qe.fee, `${r.delivery_fee}`);
      await p.waitForTimeout(1200);
      t = await T.text(p);
      ok('the confirmed page shows You pay at most', /You pay at most/.test(t) && t.includes(money(800 + qe.fee)));
    }

    // ---- Buy for me over Rs 1,000: payment first
    await T.go(p, '/rider?for=errand', 2500);
    await fillAt(p, /^What should we buy/, 'Autotest a new kettle');
    await fillAt(p, /^Don't spend more than/, '1500');
    await p.waitForTimeout(800);
    t = await allText(p);
    ok('over Rs 1,000 says payment first before ordering', /We call you to confirm and tell you where to send Rs 1,500\. The rider shops after it arrives\./.test(t));
    await fillAt(p, /^Don't spend more than/, '5000');
    await p.getByRole('button', { name: /^Call a rider/ }).first().click(); await p.waitForTimeout(1000);
    t = await T.text(p);
    ok('more than Rs 3,000 is refused at the field', /The most is Rs 3,000/.test(t));
    await fillAt(p, /^Don't spend more than/, '1500');
    const e2 = await placeAndGetId(p);
    ok('the payment-first errand is ordered', !!e2);
    if (e2) {
      made.push(e2);
      ok('advance_required is set by the database', row(e2, 'advance_required').advance_required === true);
      await p.waitForTimeout(1200);
      t = await T.text(p);
      ok('the confirmed page says where to send the money', /tell you where to send Rs 1,500/.test(t));
    }

    // ---- Send a parcel
    await T.go(p, '/rider?for=parcel', 2500);
    t = await allText(p);
    ok('the parcel rules line is shown', /It must fit on a motorbike\. No passengers, cash, jewellery, weapons or anything illegal\./.test(t));
    await fillAt(p, /^What is it/, 'Autotest documents');
    await clickAt(p, /^Set the pick-up point/); await p.waitForTimeout(2500);
    t = await T.text(p);
    ok('the pick-up map opens with its own title', /Pick-up point/.test(t));
    await p.getByRole('button', { name: /^Confirm location/ }).first().click(); await p.waitForTimeout(1500);
    await fillAt(p, /^Pick-up address/, 'Autotest Pickup Shop 7');
    await fillAt(p, /^Sender's name/, 'Autotest Sender');
    await fillAt(p, /^Sender's phone/, '03001234563');
    await fillAt(p, /^House, street or shop/, 'Autotest Drop House');
    await clickAt(p, /^I am the receiver/); await p.waitForTimeout(500);
    await p.getByRole('button', { name: /^Call a rider/ }).first().click(); await p.waitForTimeout(1000);
    t = await T.text(p);
    ok('who pays must be chosen', /Choose who pays/.test(t));
    await clickAt(p, /Receiver, at delivery/, 195, ['button', 'checkbox', 'radio']); await p.waitForTimeout(400);
    const qp = pointQuote('parcel', NEAR);
    const p1 = await placeAndGetId(p);
    ok('the parcel is ordered', !!p1, p.url());
    if (p1) {
      made.push(p1);
      const r = row(p1, 'kind, parcel_payer, pickup_name, pickup_phone, receiver_name, receiver_phone, delivery_fee, restaurant_name');
      ok('"I am the receiver" filled in my own details', r.receiver_name === 'Autotest Errand' && r.receiver_phone === '' + PHONE, r.receiver_name);
      ok('kind parcel with the sender and payer', r.kind === 'parcel' && r.parcel_payer === 'receiver' && r.pickup_phone === '03001234563' && r.receiver_name === 'Autotest Errand', JSON.stringify(r));
      ok('the parcel fee is point_quote\'s', +r.delivery_fee === qp.fee, `${r.delivery_fee} ${qp.fee}`);
    }

    // ---- Tracking words
    if (p1) {
      sql(`update orders set status='confirmed' where id='${p1}'`);
      const tok = sql(`select tracking_token from orders where id='${p1}'`);
      await T.go(p, `/track/${tok}`, 3000);
      t = await allText(p);
      ok('a parcel says Rider confirmed, then Picked up', /Rider confirmed/.test(t) && /Picked up/.test(t));
      ok('no Preparing for a parcel', !/Preparing/.test(t));
    }
    if (e2) {
      const tok = sql(`select tracking_token from orders where id='${e2}'`);
      await T.go(p, `/track/${tok}`, 3000);
      t = await allText(p);
      ok('a payment-first errand shows Waiting for payment and Most to spend', /Waiting for payment/.test(t) && /Most to spend/.test(t));
      ok('an errand says Items bought', /Items bought/.test(t));
    }
    await ctx.close();

    // ---- Admin: the rider link for the errand
    if (e1) sql(`update orders set status='confirmed', confirmed_at=now() where id='${e1}'`);
    const actx = await T.context(b, 1366, 900); const a = await actx.newPage(); a.on('pageerror', e => errs.push(e.message));
    await a.context().route(/wa\.me|api\.whatsapp/, r => r.abort());
    await T.adminLogin(a);
    let token = null;
    if (e1) {
      await T.go(a, `/admin/orders/${e1}`, 3500);
      t = await allText(a, 1040, 500);
      ok('admin shows the errand with the most to spend', /Most to spend/.test(t) && /Rs 800/.test(t) && /Autotest 2 kg sugar/.test(t));
      ok('admin shows the Rider card', /Send the rider link/.test(t));
      await fillAt(a, /^Rider's name/, 'Autotest Rider', 1040);
      await fillAt(a, /^Rider's phone/, '03001234564', 1040);
      await clickAt(a, /^Send the rider link/, 1040); await a.waitForTimeout(2500);
      token = sql(`select token from rider_links where order_id='${e1}'`);
      ok('make_rider_link saved a link', token.length > 30);
      t = await allText(a, 1040, 500);
      ok('the card shows the rider with WhatsApp, Copy link and Change rider', /Autotest Rider/.test(t) && /Copy link/.test(t) && /Change rider/.test(t));
    }

    // ---- The rider's link: Buy for me
    const rctx = await T.context(b, 390, 844); const r = await rctx.newPage(); r.on('pageerror', e => errs.push(e.message));
    if (token) {
      await T.go(r, `/rider-job/${token}`, 3000);
      t = await allText(r);
      const meta = await r.evaluate(() => [document.querySelector('meta[name=robots]')?.content, document.querySelector('meta[name=referrer]')?.content]);
      ok('the rider page is noindex and no-referrer', /noindex/.test(meta[0] || '') && meta[1] === 'no-referrer', JSON.stringify(meta));
      ok('it shows the list and the most to spend', /Autotest 2 kg sugar/.test(t) && /Spend at most Rs 800/.test(t));
      ok('Delivered waits for buying', /Buy the items first/.test(t));
      ok('the rider sees their pay in a small line', /Your pay for this order/.test(t));
      const adminJs = await r.evaluate(() => performance.getEntriesByType('resource').map(e => e.name).filter(n => /admin/.test(n)));
      ok('no admin code is loaded on the rider page', adminJs.length === 0, adminJs.join(' '));
      await fillAt(r, /^Price on the receipt/, '900');
      await clickAt(r, /^I bought it/); await r.waitForTimeout(1200);
      t = await T.text(r);
      ok('more than the most to spend is refused', /more than the most to spend/.test(t));
      await fillAt(r, /^Price on the receipt/, '700');
      await clickAt(r, /^I bought it/); await r.waitForTimeout(2500);
      const x = row(e1, 'goods_actual, total, status');
      ok('bought saves the real price and the new total', +x.goods_actual === 700 && +x.total === 700 + qe.fee && x.status === 'out_for_delivery', JSON.stringify(x));
      t = await allText(r);
      ok('the cash box says what to collect', t.includes(money(700 + qe.fee)) && /Collect/.test(t));
      await r.getByRole('button', { name: /^Delivered/ }).first().click(); await r.waitForTimeout(800);
      t = await T.text(r);
      ok('Delivered asks once if the cash was collected', t.includes(`Did you collect ${money(700 + qe.fee)}?`));
      await r.getByRole('button', { name: /^Yes, delivered/ }).first().click(); await r.waitForTimeout(2500);
      t = await T.text(r);
      ok('the order is delivered', row(e1, 'status').status === 'delivered');
      ok('after delivery: "Delivered. Thank you." and nothing about the customer', /Delivered\. Thank you\./.test(t) && !/Autotest House 5/.test(t) && !/Autotest Errand/.test(t));
    }

    // ---- The rider's link: a parcel, Picked, Undo and bad internet
    if (p1) {
      sql(`insert into rider_links (order_id, rider_name, rider_phone) values ('${p1}', 'Autotest Rider', '03001234564') on conflict do nothing`);
      const ptok = sql(`select token from rider_links where order_id='${p1}'`);
      await T.go(r, `/rider-job/${ptok}`, 3000);
      t = await allText(r);
      ok('the parcel link shows the pick-up and the deliver-to', /1\. Pick up/.test(t) && /Autotest Sender/.test(t) && /Autotest Pickup Shop 7/.test(t) && /2\. Deliver/.test(t) && /Autotest Drop House/.test(t));
      ok('Delivered is off until picked up', /Pick up everything first/.test(t));
      ok('a pin gives a Map button', /\bMap\b/.test(t));
      await clickAt(r, /^Picked/); await r.waitForTimeout(2000);
      let x = row(p1, 'picked_at, status');
      ok('Picked saves the pick-up and starts the delivery', !!x.picked_at && x.status === 'out_for_delivery', JSON.stringify(x));
      t = await T.text(r);
      ok('Undo is offered for a short time', /Undo/.test(t));
      // No internet: the tap stays and is sent later
      // The test sends requests through its own router, so block rider_step there.
      await rctx.route(/rpc\/rider_step/, q => q.abort('internetdisconnected'));
      await clickAt(r, /^Undo/); await r.waitForTimeout(1500);
      t = await T.text(r);
      ok('without internet the tap is kept as "Not sent yet"', /Not sent yet|No internet/.test(t));
      ok('nothing reached the database yet', !!row(p1, 'picked_at').picked_at);
      await rctx.unroute(/rpc\/rider_step/);
      await r.evaluate(() => window.dispatchEvent(new Event('online'))); await r.waitForTimeout(3000);
      x = row(p1, 'picked_at, status');
      ok('back online, the tap is sent', x.picked_at === null && x.status === 'confirmed', JSON.stringify(x));
      await clickAt(r, /^Picked/); await r.waitForTimeout(2000);
      await r.waitForTimeout(10500);
      t = await T.text(r);
      ok('after 10 s the card keeps a small "Not picked"', /Not picked/.test(t) && !/\bUndo\b/.test(t));
      t = await allText(r);
      ok('receiver pays: collect the fee from the customer', t.includes(`Collect from the customer ${money(qp.fee)}`));
      await r.screenshot({ path: SHOTS + '/s24_riderjob390.png' });
      // A step twice is safe
      sql(`select rider_step('${ptok}', 'picked')`);
      ok('doing a step twice changes nothing', row(p1, 'status').status === 'out_for_delivery');
      // Cancelled and wrong links
      sql(`update orders set status='cancelled', cancel_reason='Autotest' where id='${p1}'`);
      await T.go(r, `/rider-job/${ptok}`, 2500);
      t = await T.text(r);
      ok('a cancelled order has its own page', /was cancelled/.test(t));
      await T.go(r, '/rider-job/autotest-wrong-token', 2500);
      t = await T.text(r);
      ok('a wrong link has its own page', /This link isn't working/.test(t));
    }
    await rctx.close();

    // ---- Admin: payment first, didn't take it, advance back
    if (e2) {
      sql(`update orders set status='confirmed', confirmed_at=now() where id='${e2}'`);
      await T.go(a, `/admin/orders/${e2}`, 3500);
      t = await allText(a, 1040, 500);
      ok('admin shows Waiting for payment', /Waiting for payment of Rs 1,500/.test(t));
      await clickAt(a, /^Received$/, 1040); await a.waitForTimeout(800);
      await a.getByRole('button', { name: /^Received$/ }).last().click(); await a.waitForTimeout(2500);
      let x = row(e2, 'advance_paid_at, advance_amount');
      ok('Received saves the advance', !!x.advance_paid_at && +x.advance_amount === 1500, JSON.stringify(x));
      sql(`select set_goods_private('${e2}', 1200, null)`);
      await T.go(a, `/admin/orders/${e2}`, 3500);
      t = await allText(a, 1040, 500);
      ok('admin shows the receipt price', /Rs 1,200/.test(t) && /Price on the receipt/.test(t));
      await clickAt(a, /The customer didn't take it/, 1040); await a.waitForTimeout(800);
      t = await T.text(a);
      ok('the loss is item price + rider pay, editable', /Loss/.test(t) && /Payment first next time for this number/.test(t));
      await a.getByRole('button', { name: /^Cancel order$/ }).last().click(); await a.waitForTimeout(3000);
      x = JSON.parse(sql(`select row_to_json(z) from (select o.status, a.loss from orders o left join order_admin a on a.order_id=o.id where o.id='${e2}') z`));
      ok('the order is cancelled with the loss saved', x.status === 'cancelled' && +x.loss >= 1200, JSON.stringify(x));
      ok('the number now pays first next time', sql(`select errand_advance_only from customer_flags where phone='${PHONE}'`) === 't');
      await T.go(a, `/admin/orders/${e2}`, 3500);
      t = await allText(a, 1040, 500);
      ok('a cancelled order with an advance says Return Rs 1,500 to the customer', /Return Rs 1,500 to the customer/.test(t));
      await clickAt(a, /^Returned$/, 1040); await a.waitForTimeout(2500);
      ok('Returned saves when it was given back', sql(`select advance_returned_at is not null from order_admin where order_id='${e2}'`) === 't');
    }

    // ---- Orders list: kind labels and filter
    await T.go(a, '/admin/orders?kind=parcel', 5000);
    await T.ff.enable(a); await a.waitForTimeout(800);
    t = await allText(a, 490, 400, 1);
    await a.screenshot({ path: SHOTS + '/s24_kind_filter.png' });
    ok('the kind filter shows parcels only', /Autotest Errand, Rs 80, Parcel/.test(t) && !/, Buy for me/.test(t), (t.match(/[^|]{0,60}Autotest[^|]{0,60}/g) || []).slice(0, 4).join(' / ') || t.slice(0, 300));
    await actx.close();

    // ---- The public key can't read private things
    const deny = q => { try { return sql(`set role anon; ${q}`); } catch (e) { return 'DENIED'; } };
    ok('anon cannot read rider links', deny('select count(*) from rider_links') === 'DENIED');
    ok('anon cannot read customer flags', deny('select count(*) from customer_flags') === 'DENIED');
    ok('anon cannot read order_admin (rider pay)', /DENIED|^0$/.test(deny('select count(*) from order_admin')));
    ok('anon cannot call set_goods_cost', /DENIED/.test(deny(`select set_goods_cost('${e1 || '00000000-0000-0000-0000-000000000000'}', 1)`)));
    ok('anon cannot make a rider link', /DENIED/.test(deny(`select make_rider_link('${e1 || '00000000-0000-0000-0000-000000000000'}', 'x', '03001234567')`)));
    ok('no page errors', errs.length === 0, errs.slice(0, 3).join(' / '));
  } catch (e) {
    ok('test ran to the end', false, e.stack);
  } finally {
    // Only what this test made: Autotest orders and the test number's flag
    for (const id of made) sql(`delete from orders where id='${id}'`);
    sql(`delete from customer_flags where phone='${PHONE}'`);
    await b.close();
    T.done();
  }
})();
