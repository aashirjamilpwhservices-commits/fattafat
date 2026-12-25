// v2.0 step 6 on the test database: the call strip, the floating Call button and its sheet,
// call taps, the number in the computer top bar, tab titles, the footer links, the item form
// (Old price, Live/Draft), Drafts filter and Publish, items from a CSV file, phone orders,
// and the reports for losses, kinds and call taps.
const T = require('./tdb'); const { ok, sql } = T;
const fs = require('fs');
const SHOTS = process.env.SHOTS || __dirname;
const NEAR = { lat: 32.935, lng: 72.4156, area: 'Autotest Near Place', line: 'Autotest Near Place' };
const setLoc = (p, l) => p.evaluate(l => localStorage.setItem('flutter.ff_location', JSON.stringify(JSON.stringify(l))), l);
const PHONE = '03001234565';
const taps = (screen, way) => Number(sql(`select coalesce(sum(taps),0) from call_taps where screen='${screen}' and way='${way}'`));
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
const shop = T.seed().shops['Autotest Burger Point'];
const zingerPrice = sql(`select price from menu_items where id='${shop.items['Autotest Zinger Burger']}'`);
function cleanup() {
  sql(`delete from orders where customer_phone='${PHONE}'`);
  sql(`delete from menu_items where name like 'Autotest File%' or name like 'Autotest Form%'`);
  sql(`delete from categories where name='Autotest Sides'`);
  sql(`update menu_items set price=${zingerPrice} where id='${shop.items['Autotest Zinger Burger']}'`);
}

(async () => {
  cleanup();
  const b = await T.chromium.launch();
  const errors = [];
  try {
    // ---------- Customer on a phone ----------
    const ctx = await T.context(b, 390, 844); const p = await ctx.newPage();
    p.on('pageerror', e => errors.push(String(e)));
    await T.go(p, '/', 300); await setLoc(p, NEAR); await T.go(p, '/', 4000);
    let t = await allText(p);
    ok('Home has the call strip "Call karke order karein"', /Call karke order karein/.test(t));
    ok('the phone top bar has no Call or WhatsApp icons', await p.getByRole('button', { name: /^(Call us|WhatsApp us)$/ }).count() === 0);
    const fab = p.getByRole('button', { name: 'Call or WhatsApp us' });
    ok('the floating Call button is there', await fab.count() === 1);
    const fb = await fab.boundingBox(); const nav = await p.getByRole('tab', { name: /My orders/ }).or(p.getByText('My orders')).last().boundingBox().catch(() => null);
    ok('it sits at the right, above the bottom menu', fb && fb.x > 250 && (!nav || fb.y + fb.height <= nav.y), JSON.stringify(fb));
    const before = taps('home', 'call');
    await fab.click(); await p.waitForTimeout(800);
    t = await T.text(p);
    ok('the sheet offers Call and WhatsApp', /Call karke order karein/.test(t) && await p.getByRole('button', { name: /^Call$/ }).count() > 0 && await p.getByRole('button', { name: /^WhatsApp$/ }).count() > 0);
    await p.screenshot({ path: SHOTS + '/s25_call_sheet.png' });
    await p.getByRole('button', { name: /^Call$/ }).last().click(); await p.waitForTimeout(1500);
    ok('a Call tap is counted for Home', taps('home', 'call') === before + 1, `${before} -> ${taps('home', 'call')}`);
    await T.go(p, '/', 3000);
    const stripBefore = taps('home', 'call');
    const stripCall = p.getByRole('button', { name: /^Call 03/ });
    await p.mouse.move(195, 400);
    for (let i = 0; i < 20 && !(await stripCall.count()); i++) { await p.mouse.wheel(0, 300); await p.waitForTimeout(300); }
    await p.waitForTimeout(600);
    await p.screenshot({ path: SHOTS + '/s25_strip390.png' });
    await stripCall.click(); await p.waitForTimeout(1500);
    ok('the strip Call is counted too', taps('home', 'call') === stripBefore + 1);
    await p.screenshot({ path: SHOTS + '/s25_home390.png' });

    await T.go(p, '/rider', 3500);
    ok('no floating button on Rider bulao', await p.getByRole('button', { name: 'Call or WhatsApp us' }).count() === 0);
    ok('Rider bulao has "Need help? Call us"', /Need help\?/.test(await T.text(p)));
    ok('the tab title says Rider bulao', (await p.title()) === 'Rider bulao · FattaFat', await p.title());
    await T.go(p, '/order', 3000);
    ok('no floating button on Your order', await p.getByRole('button', { name: 'Call or WhatsApp us' }).count() === 0);
    await T.go(p, '/orders', 3000);
    ok('My orders has the floating button', await p.getByRole('button', { name: 'Call or WhatsApp us' }).count() === 1);
    ok('the tab title says My orders', (await p.title()) === 'My orders · FattaFat', await p.title());
    await ctx.close();

    // ---------- Customer on a computer ----------
    const wctx = await T.context(b, 1366, 900); const w = await wctx.newPage();
    w.on('pageerror', e => errors.push(String(e)));
    await T.go(w, '/', 300); await setLoc(w, NEAR); await T.go(w, '/', 4000);
    ok('the computer top bar shows the number', await w.getByRole('button', { name: /^Call us 03/ }).count() + await w.getByText(/^03\d{2} \d{7}$/).count() > 0);
    ok('no floating button on a computer', await w.getByRole('button', { name: 'Call or WhatsApp us' }).count() === 0);
    t = await allText(w, 600, 500, 10);
    ok('the footer links Send a parcel and Buy for me', /Send a parcel/.test(t) && /Buy for me/.test(t));
    await wctx.close();

    // ---------- What the public key can't read ----------
    const deny = q => { try { return sql(`set role anon; ${q}`).replace(/^SET\s*/, ''); } catch (e) { return 'DENIED'; } };
    ok('anon cannot read call taps', /DENIED|^0$/.test(deny('select count(*) from call_taps')));
    ok('anon cannot read kind_report', deny('select count(*) from kind_report') === 'DENIED');
    ok('anon cannot import or publish items', /DENIED/.test(deny(`select import_items('${shop.id}', '[]', false)`)) && /DENIED/.test(deny(`select publish_items('{}')`)));
    ok('anon cannot place a phone order', /NOT_ALLOWED|DENIED|NOT_SIGNED_IN/.test(deny(`select create_order('{"client_ref":"${'00000000-0000-0000-0000-00000000000a'}","source":"phone"}')`)));
    ok('anon does not see drafts', /DENIED|^0$/.test(deny(`select count(*) from menu_items where is_draft`)));

    // ---------- Admin ----------
    const actx = await T.context(b, 1366, 900); const a = await actx.newPage();
    a.on('pageerror', e => errors.push(String(e)));
    await T.adminLogin(a);

    // Item form: Old price must be above the price; Live off saves a draft.
    const burgers = sql(`select id from categories where restaurant_id='${shop.id}' and name='Burgers'`);
    await T.go(a, `/admin/items?shop=${shop.id}&cat=${burgers}`, 3500); await T.ff.enable(a); await a.waitForTimeout(500);
    await a.getByRole('button', { name: /^Add item$/ }).first().click(); await a.waitForTimeout(1200);
    await a.getByRole('button', { name: /^Continue$/ }).click().catch(() => {}); await a.waitForTimeout(1500);
    await fillBox(a, /^Item name/, 'Autotest Form Deal');
    await fillBox(a, /^Price/, '300');
    await fillBox(a, /^Old price/, '250');
    await a.getByRole('button', { name: /^Save$/ }).last().click(); await a.waitForTimeout(1200);
    t = await T.text(a);
    ok('an old price below the price is refused', /The old price must be more than the price/.test(t));
    await fillBox(a, /^Old price/, '400');
    await a.getByRole('switch', { name: /^Live/ }).or(a.getByRole('checkbox', { name: /^Live/ })).first().click(); await a.waitForTimeout(400);
    await a.getByRole('button', { name: /^Save$/ }).last().click(); await a.waitForTimeout(2500);
    const formRow = sql(`select old_price||'|'||is_draft from menu_items where name='Autotest Form Deal'`);
    ok('the item is saved with its old price, as a draft', /^400\.00\|t(rue)?$/.test(formRow), formRow);

    // Drafts filter, select and Publish.
    await T.go(a, `/admin/items?shop=${shop.id}&avail=draft`, 3500); await T.ff.enable(a); await a.waitForTimeout(600);
    t = await T.text(a);
    ok('the Drafts filter shows the draft only', /Autotest Form Deal/.test(t) && !/Autotest Zinger Burger/.test(t));
    await a.getByRole('button', { name: /^Select$/ }).click(); await a.waitForTimeout(500);
    await a.getByRole('checkbox', { name: /Select Autotest Form Deal/ }).click(); await a.waitForTimeout(400);
    await a.getByRole('button', { name: /^Publish 1 item/ }).click(); await a.waitForTimeout(2500);
    ok('Publish makes it live', sql(`select is_draft from menu_items where name='Autotest Form Deal'`) === 'f');
    const deals = JSON.parse(sql(`select coalesce(json_agg(name),'[]') from find_items('deals', null, null, null, null, 0, 50)`));
    ok('with an old price above the price it is in Deals', deals.includes('Autotest Form Deal'), JSON.stringify(deals));

    // Items from a file.
    await T.go(a, `/admin/items?shop=${shop.id}`, 3500); await T.ff.enable(a); await a.waitForTimeout(500);
    await a.getByRole('button', { name: /^Add from a file/ }).first().click(); await a.waitForTimeout(1500);
    ok('the file dialog explains the headings', /category, name and price/.test(await T.text(a)));
    let dl = a.waitForEvent('download', { timeout: 8000 }).catch(() => null);
    await a.getByRole('button', { name: /^Download sample/ }).click();
    let d = await dl; let body = d ? fs.readFileSync(await d.path()) : Buffer.alloc(0);
    ok('the sample starts with a BOM and the five headings', body.slice(0, 3).toString('hex') === 'efbbbf' && body.toString('utf8').includes('category,name,price,unit,description'));
    ok('the sample has 3 rows', body.toString('utf8').trim().split(/\r?\n/).length === 4);

    async function upload(name, buf) {
      const fc = a.waitForEvent('filechooser', { timeout: 8000 });
      await a.getByRole('button', { name: /^(Choose a CSV file|Choose another file)/ }).click();
      const chooser = await fc; await chooser.setFiles({ name, mimeType: 'text/csv', buffer: buf }); await a.waitForTimeout(3000);
    }
    await upload('items.xlsx', Buffer.from([0x50, 0x4b, 3, 4, 0, 0]));
    ok('an Excel file says "Save it as CSV first" with the steps', /Save it as CSV first/.test(await T.text(a)) && /File, then Save As/.test(await T.text(a)));
    await upload('items.csv', Buffer.from('name,price\nAutotest File X,10\n'));
    ok('a missing heading is named', /The heading "category" is missing/.test(await T.text(a)));
    const csv = '\ufeffCategory;Name;Price;Unit\r\n' +
      'Burgers;Autotest Zinger Burger;580;\r\n' +
      'Burgers;Autotest File Burger;"1,200";\r\n' +
      'Autotest Sides;Autotest File Fries;250;1 plate\r\n' +
      '\r\n' +
      'Burgers;Autotest Beef Burger;650;\r\n' +
      'Burgers;Autotest File Bad;abc;\r\n';
    await upload('items.csv', Buffer.from(csv, 'utf8'));
    t = await T.text(a);
    await a.screenshot({ path: SHOTS + '/s25_import_preview.png' });
    ok('the preview chips count each kind', /All 5/.test(t) && /New 2/.test(t) && /New price 1/.test(t) && /Same 1/.test(t) && /Mistakes 1/.test(t), t.slice(0, 400));
    ok('the button says exactly what will happen', await a.getByRole('button', { name: 'Add 2 items, change 1 price' }).count() === 1);
    ok('rows say what happens', /New price/.test(t) && /New item, saved as a draft/.test(t) && /New item, new category/.test(t) && /No change/.test(t));
    ok('the wrong row has its own sentence and file line', /The price must be a number, like 250/.test(t) && /\b7\b/.test(t));
    ok('nothing is saved by the preview', sql(`select count(*) from menu_items where name like 'Autotest File%'`) === '0' && sql(`select price from menu_items where id='${shop.items['Autotest Zinger Burger']}'`) === zingerPrice);
    await a.getByRole('button', { name: /^Mistakes 1/ }).or(a.getByRole('checkbox', { name: /^Mistakes 1/ })).or(a.getByRole('radio', { name: /^Mistakes 1/ })).first().click(); await a.waitForTimeout(500);
    t = await T.text(a);
    ok('the Mistakes filter shows only the wrong row', /Autotest File Bad/.test(t) && !/Autotest File Fries/.test(t));
    dl = a.waitForEvent('download', { timeout: 8000 }).catch(() => null);
    await a.getByRole('button', { name: /^Download mistakes/ }).click();
    d = await dl; body = d ? fs.readFileSync(await d.path(), 'utf8') : '';
    ok('Download mistakes gives the row back with the reason', /Autotest File Bad/.test(body) && /The price must be a number, like 250/.test(body), body.slice(0, 200));
    await a.getByRole('button', { name: 'Add 2 items, change 1 price' }).click(); await a.waitForTimeout(3500);
    t = await T.text(a);
    ok('"2 items saved as drafts" with Publish all and Check them first', /2 items saved as drafts/.test(t) && /Publish all/.test(t) && /Check them first/.test(t));
    ok('the new items are drafts, with a new category', sql(`select count(*) from menu_items where name in ('Autotest File Burger','Autotest File Fries') and is_draft`) === '2' && sql(`select count(*) from categories where name='Autotest Sides' and restaurant_id='${shop.id}'`) === '1');
    ok('"1,200" is read as 1200', sql(`select price from menu_items where name='Autotest File Burger'`) === '1200.00');
    ok('the same category and name changes only the price', sql(`select price||'|'||is_draft from menu_items where id='${shop.items['Autotest Zinger Burger']}'`) === '580.00|false' || sql(`select price||'|'||is_draft from menu_items where id='${shop.items['Autotest Zinger Burger']}'`) === '580.00|f');
    ok('the wrong row was skipped', sql(`select count(*) from menu_items where name='Autotest File Bad'`) === '0');
    await a.getByRole('button', { name: /^Check them first/ }).click(); await a.waitForTimeout(3000);
    ok('Check them first opens the drafts of that shop', /avail=draft/.test(a.url()) && /Autotest File Fries/.test(await T.text(a)));

    // Phone order: known number fills in, items from any shop, fee by hand.
    sql(`insert into orders (client_ref, user_id, kind, source, status, restaurant_name, eta_minutes, area_name, customer_name, customer_phone, address, landmark, subtotal, delivery_fee, total)
         values (gen_random_uuid(), (select id from auth.users limit 1), 'shop', 'app', 'delivered', 'Autotest Burger Point', 30, 'Autotest Near Place', 'Autotest Caller', '${PHONE}', 'Autotest House 9', 'Autotest Masjid', 100, 50, 150)`);
    await T.go(a, '/admin/orders', 3500); await T.ff.enable(a); await a.waitForTimeout(500);
    await a.getByRole('button', { name: /^Phone order/ }).first().click(); await a.waitForTimeout(2500);
    ok('the phone order form opens with the types', /Shop items/.test(await T.text(a)) && /Buy for me/.test(await T.text(a)));
    await fillBox(a, /^Customer's phone/, PHONE); await a.waitForTimeout(2500);
    t = await T.text(a);
    ok('a known number fills in the last name and address', /Known number/.test(t));
    await fillBox(a, /^Search items from any shop/, 'Autotest Cola'); await a.waitForTimeout(800);
    await a.getByText(/^Autotest Cola$/).first().click().catch(() => a.getByRole('button', { name: /Autotest Cola/ }).first().click()); await a.waitForTimeout(600);
    await a.getByRole('switch', { name: /No pin, set the fee by hand/ }).or(a.getByRole('checkbox', { name: /No pin, set the fee by hand/ })).first().click(); await a.waitForTimeout(500);
    await fillBox(a, /^Delivery fee/, '90');
    await a.screenshot({ path: SHOTS + '/s25_phone_order.png' });
    await a.getByRole('button', { name: /^Save order/ }).click(); await a.waitForTimeout(4000);
    const po = JSON.parse(sql(`select row_to_json(o) from (select source, status, delivery_fee, subtotal, total, customer_name, address, landmark from orders where customer_phone='${PHONE}' and source='phone') o`) || 'null');
    ok('the phone order is saved as source phone, Confirmed', po && po.source === 'phone' && po.status === 'confirmed', JSON.stringify(po));
    ok('with the fee set by hand and the item price from the database', po && Number(po.delivery_fee) === 90 && Number(po.subtotal) === 120 && Number(po.total) === 210);
    ok('the known name and address were used', po && po.customer_name === 'Autotest Caller' && po.address === 'Autotest House 9' && po.landmark === 'Autotest Masjid', JSON.stringify(po));
    ok('it opens the saved order', /\/admin\/orders\/[0-9a-f-]+/.test(a.url()));
    ok('the order shows the Phone label', /Phone/.test(await T.text(a)));

    // Reports: kinds and call taps.
    await T.go(a, '/admin/reports', 4000); await T.ff.enable(a); await a.waitForTimeout(600);
    t = await allText(a, 700, 500, 10);
    ok('Reports show orders by kind with Phone', /Orders by kind/.test(t) && /Phone/.test(t));
    ok('Reports show call taps by screen, saying they are taps', /Call and WhatsApp taps/.test(t) && /not real calls/.test(t) && /Home/.test(t));
    await a.screenshot({ path: SHOTS + '/s25_reports.png', fullPage: true });
    ok('no page errors', errors.length === 0, errors.join(' / ').slice(0, 300));
  } catch (e) {
    ok('run without a crash', false, e.stack);
  } finally {
    cleanup();
    await b.close();
    T.done();
  }
})();
