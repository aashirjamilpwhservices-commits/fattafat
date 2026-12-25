// Test only: sends every call a page makes to the Supabase project (REST, auth, storage and the
// realtime socket) to the local test gateway instead, so even a published zip, which has the live
// project address built in, talks only to the test database.
//   await require('./tool/testdb/route').toTestDb(context, supabaseUrl)
'use strict';
const WebSocket = require('./node_modules/ws');

async function toTestDb(context, supabaseUrl, gateway = 'http://127.0.0.1:54321') {
  const host = new URL(supabaseUrl).host;
  const calls = [];
  await context.route(u => new URL(u).host === host, async route => {
    const u = new URL(route.request().url());
    calls.push(`${route.request().method()} ${u.pathname}`);
    try {
      const r = await route.fetch({ url: gateway + u.pathname + u.search });
      await route.fulfill({ response: r });
    } catch (e) {
      await route.abort().catch(() => {});
    }
  });
  await context.routeWebSocket(u => new URL(u).host === host, ws => {
    const u = new URL(ws.url());
    const up = new WebSocket(gateway.replace(/^http/, 'ws') + u.pathname + u.search);
    const early = [];
    up.on('open', () => { for (const m of early.splice(0)) up.send(m); });
    up.on('message', m => { try { ws.send(m.toString()); } catch (_) {} });
    up.on('close', () => { try { ws.close(); } catch (_) {} });
    up.on('error', () => { try { ws.close(); } catch (_) {} });
    ws.onMessage(m => (up.readyState === 1 ? up.send(m) : early.push(m)));
    ws.onClose(() => up.close());
  });
  return calls;
}

module.exports = { toTestDb };
