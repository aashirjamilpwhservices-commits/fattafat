// v2.0 review: the contact number comes only from the database, remembered for when settings can't load.
const T = require('/home/user/fattafat/tool/testdb/tests/tdb'); const { ok, done } = T;
(async () => {
  const b = await T.chromium.launch(); const ctx = await T.context(b, 390, 844); const p = await ctx.newPage();
  const down = r => r.fulfill({ status: 503, contentType: 'application/json', body: '{"message":"down"}' });
  await p.route(/\/rest\/v1\/store_status/, down);
  await T.go(p, '/', 4000); await T.ff.enable(p);
  let t = await T.text(p);
  const fab = await p.getByRole('button', { name: 'Call or WhatsApp us' }).count();
  ok('first visit with settings down: no number and no Call button', !/0308|5162578/.test(t) && fab === 0, `fab=${fab}`);
  await p.unroute(/\/rest\/v1\/store_status/);
  await T.go(p, '/', 4000); await T.ff.enable(p);
  ok('settings load: the number shows', /0308 5162578/.test(await T.text(p)) || await p.getByRole('button', { name: 'Call or WhatsApp us' }).count() > 0);
  ok('the number is remembered', (await p.evaluate(() => localStorage.getItem('flutter.ff_contact'))) === '"03085162578"' || /03085162578/.test(await p.evaluate(() => localStorage.getItem('flutter.ff_contact')) || ''));
  await p.route(/\/rest\/v1\/store_status/, down);
  await T.go(p, '/', 4000); await T.ff.enable(p);
  const fab2 = await p.getByRole('button', { name: 'Call or WhatsApp us' }).count();
  ok('settings down later: the remembered number still gives a Call button', fab2 > 0, `fab=${fab2}`);
  await b.close(); done();
})();
