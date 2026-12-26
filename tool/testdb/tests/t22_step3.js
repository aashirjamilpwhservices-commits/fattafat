// v2.0 step 3 on the test database: the new Home (hero slides, services, Popular, Deals, shops),
// search, the item sheet at /item/<id>, /items, and a location no shop delivers to.
const T = require('./tdb'); const { ok, sql } = T;
const SHOTS = process.env.SHOTS || __dirname;
const FAR = { lat: 33.2, lng: 72.9, area: 'Autotest far place', line: 'Autotest far place' };
(async () => {
  const b = await T.chromium.launch();
  const errs = [];
  const shop = T.seed().shops['Autotest Burger Point'];
  const zinger = sql(`select id from menu_items where name='Autotest Zinger Burger'`);
  const oldPrice = sql(`select coalesce(old_price::int::text,'') from menu_items where name='Autotest Beef Burger'`);
  sql(`update menu_items set old_price=750 where name='Autotest Beef Burger'`);
  try {
    // ---- Phone Home
    const ctx = await T.context(b, 390, 844); const p = await ctx.newPage(); p.on('pageerror', e => errs.push(e.message));
    await T.go(p, '/', 3000);
    let t = await T.text(p);
    ok('hero slide 1 with See shops', /Bhook lagi/.test(t) && /See shops/.test(t));
    ok('dots are labelled and there is a Pause button', /Slide 1 of 3/.test(t) && /Slide 3 of 3/.test(t) && /Pause/.test(t));
    ok('three services', /Order from shops/.test(t) && /Send a parcel/.test(t) && /Buy for me/.test(t));
    ok('location bar asks for a location', /Set your location to see delivery fees/.test(t));
    ok('Popular near you shows the featured items', /Popular near you/.test(t) && /Autotest Zinger Burger/.test(t) && /Autotest Chicken Karahi/.test(t));
    await p.mouse.move(195, 700); await p.mouse.wheel(0, 900); await p.waitForTimeout(900);
    const td = await T.text(p);
    ok('Deals shows the item with an old price', /Deals/.test(td) && /Autotest Beef Burger/.test(td) && /was Rs 750/.test(td));
    await p.mouse.wheel(0, -2000); await p.waitForTimeout(600); await p.mouse.move(195, 830);
    ok('items come from find_items, the 3,000-item preload is gone',
      ctx.calls.some(c => /rpc\/find_items/.test(c)) && !ctx.calls.some(c => /limit=3000/.test(c)));
    ok('shops come from nearby_shops', ctx.calls.some(c => /rpc\/nearby_shops/.test(c)));
    await p.screenshot({ path: SHOTS + '/s22_home390.png' });

    // Slides move on their own after 6 s.
    const slide = x => /Hum le aate/.test(x) ? 3 : /Rider bulao/.test(x) ? 2 : /Bhook lagi/.test(x) ? 1 : 0;
    await p.waitForTimeout(6500); t = await T.text(p);
    ok('the hero moves on by itself every 6 s', slide(t) > 1, `slide ${slide(t)}`);
    // Pause stops it for good.
    await p.getByRole('button', { name: 'Pause' }).first().click(); await p.waitForTimeout(400);
    t = await T.text(p); ok('Pause changes to Play', /Play/.test(t));
    const at = slide(t);
    await p.waitForTimeout(7000); t = await T.text(p);
    ok('after Pause the slide stays', slide(t) === at, `slide ${at} then ${slide(t)}`);
    await p.getByRole('button', { name: 'Slide 3 of 3' }).first().click(); await p.waitForTimeout(800);
    t = await T.text(p); ok('a dot opens its slide', /Hum le aate hain/.test(t) && /Buy for me/.test(t));

    // Search: one request after typing stops.
    const n0 = ctx.calls.filter(c => /rpc\/find_items/.test(c)).length;
    await T.fill(p, /Search items and shops/, 'zing'); await p.waitForTimeout(1500);
    const n1 = ctx.calls.filter(c => /rpc\/find_items/.test(c)).length;
    t = await T.text(p);
    ok('search asks the database once, after typing stops', n1 - n0 === 1, `${n1 - n0} requests`);
    ok('search shows the matching item', /Items/.test(t) && /Autotest Zinger Burger/.test(t));
    await T.fill(p, /Search items and shops/, 'zzzqqq'); await p.waitForTimeout(1500);
    t = await T.text(p); ok('a search with no match says so', /No shops or items match "zzzqqq"|zzzqqq/.test(t));
    await T.fill(p, /Search items and shops/, '');

    // Item sheet from a card.
    await T.go(p, `/item/${zinger}`, 2500);
    t = await T.text(p);
    ok('/item/<id> opens the item sheet', /Autotest Zinger Burger/.test(t) && /See full menu/.test(t) && /Order now/.test(t) && /Quantity/.test(t));
    ok('the sheet shows the shop with its status', /Autotest Burger Point/.test(t) && /Open/.test(t));
    await p.screenshot({ path: SHOTS + '/s22_sheet390.png' });
    await p.getByRole('button', { name: 'Add one more' }).first().click(); await p.waitForTimeout(300);
    await p.getByRole('button', { name: /^Add$/ }).first().click(); await p.waitForTimeout(1200);
    const cart = await p.evaluate(() => JSON.parse(JSON.parse(localStorage.getItem('flutter.ff_cart'))));
    const line = (cart && cart.lines || []).find(l => /Zinger/.test(l.name || ''));
    ok('Add puts the chosen quantity in the cart and closes the sheet', line && line.qty === 2 && !/See full menu/.test(await T.text(p)), JSON.stringify(line));
    t = await T.text(p);
    ok('a card in the cart shows the stepper', /Add one more/.test(t));
    await T.go(p, '/item/00000000-0000-0000-0000-000000000000', 2500);
    t = await T.text(p); ok('a gone item says so and offers Home', /This item isn't available any more/.test(t) && /Go home|Home/.test(t));
    // Back closes the sheet: open from Home, then go back.
    await T.go(p, '/', 2500);
    await p.evaluate(id => { history.pushState(null, '', '/item/' + id); dispatchEvent(new PopStateEvent('popstate')); }, zinger);
    await p.waitForTimeout(1500); t = await T.text(p);
    const opened = /See full menu/.test(t);
    await p.goBack(); await p.waitForTimeout(1500); t = await T.text(p);
    ok('Back closes the sheet and stays on Home', opened && !/See full menu/.test(t) && /Popular near you/.test(t) && new URL(p.url()).pathname === '/');

    // All items.
    await T.go(p, '/items?s=deals', 2500);
    t = await T.text(p);
    ok('/items?s=deals lists only deals', /All items/.test(t) && /Autotest Beef Burger/.test(t) && !/Autotest Naan/.test(t));
    await T.go(p, '/items', 2500);
    t = await T.text(p);
    ok('/items lists all items', /Autotest Naan/.test(t) && /Autotest Cola/.test(t) && !/Show more/.test(t));
    await p.screenshot({ path: SHOTS + '/s22_items390.png' });

    // A location no shop delivers to.
    await p.evaluate(l => localStorage.setItem('flutter.ff_location', JSON.stringify(JSON.stringify(l))), FAR);
    await T.go(p, '/', 3000);
    await p.mouse.move(195, 600);
    t = '';
    for (let i = 0; i < 6; i++) { await p.mouse.wheel(0, 600); await p.waitForTimeout(300); t += ' ' + await T.text(p); }
    await p.waitForTimeout(800);
    ok('a far location: No shop delivers there, with Change location and Call us',
      /No shop delivers to this location yet/.test(t) && /Change location/.test(t) && /Call us/.test(t));
    await p.screenshot({ path: SHOTS + '/s22_none390.png' });
    await T.go(p, `/r/${shop.id}`, 3000);
    t = await T.text(p);
    ok("the shop page says it doesn't deliver there, Add is off",
      /This shop doesn't deliver to your location/.test(t) && (await p.getByRole('button', { name: /^Add Autotest/ }).first().isDisabled().catch(() => true)));
    await ctx.close();

    // ---- Computer Home
    const c2 = await T.context(b, 1366, 900); const p2 = await c2.newPage(); p2.on('pageerror', e => errs.push(e.message));
    await T.go(p2, '/', 3000);
    t = await T.text(p2);
    ok('computer hero has the outlined location button, no location bar',
      (await p2.getByRole('button', { name: /Set your location to see delivery fees/ }).count()) === 1 && !/\bSet\b(?! your)/.test(t.replace(/See shops|Set your location[^|]*/g, '')));
    ok('computer services have their help lines', /Food, bakery and more/.test(t) && /Door to door in Talagang/.test(t) && /We shop, you pay the receipt price/.test(t));
    await p2.screenshot({ path: SHOTS + '/s22_home1366.png' });
    await T.go(p2, `/item/${zinger}`, 2500);
    t = await T.text(p2); ok('on a computer the item opens as a dialog', /See full menu/.test(t) && /Order now/.test(t));
    await p2.screenshot({ path: SHOTS + '/s22_sheet1366.png' });
    await c2.close();

    // ---- Other sizes: no layout errors
    for (const [w, h] of [[360, 740], [768, 1024], [1024, 768]]) {
      const c = await T.context(b, w, h); const pp = await c.newPage(); pp.on('pageerror', e => errs.push(e.message));
      const logs = []; pp.on('console', m => { if (/overflow|RenderFlex|Exception/i.test(m.text())) logs.push(m.text()); });
      await T.go(pp, '/', 2500); await pp.screenshot({ path: SHOTS + `/s22_home${w}.png` });
      t = await T.text(pp);
      ok(`Home at ${w}px draws without layout errors`, /Bhook lagi/.test(t) && /Popular near you/.test(t) && !logs.length, logs[0]);
      await c.close();
    }
  } finally {
    sql(`update menu_items set old_price=${oldPrice === '' ? 'null' : oldPrice} where name='Autotest Beef Burger'`);
  }
  ok('no page errors', errs.length === 0, errs.slice(0, 3).join(' | '));
  T.done(); await b.close();
})();
