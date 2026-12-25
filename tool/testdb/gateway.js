// FattaFat test gateway. Test only: never used with the live project.
//
// Serves the Supabase addresses the app uses, in front of the local test database:
//   /rest/v1      -> PostgREST (started here), so every table, view, policy and function is the real one
//   /auth/v1      -> anonymous sign-in, email + password sign-in, refresh, user, sign-out
//   /realtime/v1  -> postgres_changes over the Phoenix socket, each change checked against the
//                    subscriber's row-level security, like Supabase Realtime
//   /storage/v1   -> upload, public read and delete, checked by the storage.objects policies
//
// Usage: node tool/testdb/gateway.js [work dir, default /var/lib/ff-testdb]
// Env: GW_PORT (54321), PGPORT (54329), PGRST_PORT (54330)
'use strict';
const http = require('http');
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const { spawn } = require('child_process');
const { Pool, Client } = require('./node_modules/pg');
const { WebSocketServer } = require('./node_modules/ws');

const work = process.argv[2] || '/var/lib/ff-testdb';
const GW_PORT = +(process.env.GW_PORT || 54321);
const PG_PORT = +(process.env.PGPORT || 54329);
const PGRST_PORT = +(process.env.PGRST_PORT || 54330);
const pgConf = { host: path.join(work, 'sock'), port: PG_PORT, user: 'postgres', database: 'fattafat' };

// ---------- Keys: made on first start, test only ----------
const secretFile = path.join(work, 'jwt_secret');
if (!fs.existsSync(secretFile)) fs.writeFileSync(secretFile, crypto.randomBytes(32).toString('hex'), { mode: 0o600 });
const SECRET = fs.readFileSync(secretFile, 'utf8').trim();
const b64 = b => Buffer.from(b).toString('base64url');
function sign(claims) {
  const head = b64(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
  const body = b64(JSON.stringify(claims));
  const sig = crypto.createHmac('sha256', SECRET).update(`${head}.${body}`).digest('base64url');
  return `${head}.${body}.${sig}`;
}
function verify(tok) {
  if (!tok) return null;
  const [h, b, s] = tok.split('.');
  if (!s) return null;
  const want = crypto.createHmac('sha256', SECRET).update(`${h}.${b}`).digest('base64url');
  if (want.length !== s.length || !crypto.timingSafeEqual(Buffer.from(want), Buffer.from(s))) return null;
  try {
    const c = JSON.parse(Buffer.from(b, 'base64url').toString());
    if (c.exp && c.exp < Date.now() / 1000) return null;
    return c;
  } catch { return null; }
}
const ANON = sign({ role: 'anon', iss: 'fattafat-test', iat: Math.floor(Date.now() / 1000) });
fs.writeFileSync(path.join(work, 'anon_key'), ANON, { mode: 0o644 });
// Any key we didn't sign (such as the live anon key built into a published zip) counts as the anon key.
function claimsOf(req) {
  const a = req.headers.authorization || '';
  return verify(a.startsWith('Bearer ') ? a.slice(7) : '') || { role: 'anon' };
}

// ---------- PostgREST ----------
const pgrstConf = path.join(work, 'postgrest.conf');
fs.writeFileSync(pgrstConf, [
  `db-uri = "postgres://authenticator@/fattafat?host=${pgConf.host}&port=${PG_PORT}"`,
  'db-schemas = "public"', 'db-anon-role = "anon"', 'db-extra-search-path = "public, extensions"',
  `jwt-secret = "${SECRET}"`, `server-port = ${PGRST_PORT}`, 'server-host = "127.0.0.1"',
  'db-channel-enabled = true', 'log-level = "error"', 'db-max-rows = 1000',
].join('\n'), { mode: 0o600 });
const pgrst = spawn(process.env.PGRST_BIN || 'postgrest', [pgrstConf], { stdio: 'inherit' });
pgrst.on('error', () => {});
pgrst.on('exit', c => { if (c) console.error('postgrest exited', c); });

const pool = new Pool({ ...pgConf, max: 8 });

// ---------- helpers ----------
const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': '*',
  'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS, HEAD',
  'Access-Control-Expose-Headers': 'Content-Range, Content-Location, Preference-Applied, X-Total-Count',
  'Access-Control-Max-Age': '600',
};
function send(res, status, body, headers = {}) {
  const isBuf = Buffer.isBuffer(body);
  res.writeHead(status, { ...CORS, ...(isBuf || body === '' ? {} : { 'Content-Type': 'application/json' }), ...headers });
  res.end(isBuf || body === '' ? body : JSON.stringify(body));
}
function readBody(req) {
  return new Promise((ok, bad) => {
    const parts = []; let n = 0;
    req.on('data', c => { n += c.length; if (n > 20 * 1024 * 1024) { bad(new Error('TOO_BIG')); req.destroy(); } else parts.push(c); });
    req.on('end', () => ok(Buffer.concat(parts)));
    req.on('error', bad);
  });
}
// Runs fn(client) inside a transaction as the caller's role with their claims, like PostgREST does.
async function asCaller(claims, fn) {
  const c = await pool.connect();
  try {
    await c.query('begin');
    const role = ['anon', 'authenticated', 'service_role'].includes(claims.role) ? claims.role : 'anon';
    await c.query(`set local role ${role}`);
    await c.query(`select set_config('request.jwt.claims', $1, true), set_config('request.jwt.claim.sub', $2, true)`,
      [JSON.stringify(claims), claims.sub || '']);
    const r = await fn(c);
    await c.query('commit');
    return r;
  } catch (e) {
    await c.query('rollback').catch(() => {});
    throw e;
  } finally { c.release(); }
}

// ---------- Auth ----------
const refresh = new Map(); // refresh token -> user id
function userJson(u) {
  return {
    id: u.id, aud: 'authenticated', role: 'authenticated', email: u.email || '', phone: '',
    is_anonymous: u.is_anonymous, app_metadata: u.raw_app_meta_data || {}, user_metadata: u.raw_user_meta_data || {},
    identities: [], created_at: u.created_at, updated_at: u.created_at, last_sign_in_at: new Date().toISOString(),
  };
}
function session(u) {
  const now = Math.floor(Date.now() / 1000);
  const access = sign({
    sub: u.id, role: 'authenticated', aud: 'authenticated', email: u.email || '', phone: '',
    is_anonymous: u.is_anonymous, app_metadata: u.raw_app_meta_data || {}, user_metadata: u.raw_user_meta_data || {},
    session_id: crypto.randomUUID(), iat: now, exp: now + 3600,
  });
  const rt = crypto.randomBytes(24).toString('hex');
  refresh.set(rt, u.id);
  return { access_token: access, token_type: 'bearer', expires_in: 3600, expires_at: now + 3600, refresh_token: rt, user: userJson(u) };
}
const authErr = (res, status, code, msg) => send(res, status, { code: status, error_code: code, msg, error: code, error_description: msg });
async function userById(id) {
  const r = await pool.query('select * from auth.users where id = $1', [id]);
  return r.rows[0];
}
async function auth(req, res, url) {
  const p = url.pathname.replace('/auth/v1', '');
  const body = req.method === 'GET' ? {} : JSON.parse((await readBody(req)).toString() || '{}');
  if (p === '/signup' && req.method === 'POST') {
    if (body.email) return authErr(res, 422, 'signup_disabled', 'Signups not allowed for this instance');
    const r = await pool.query(`insert into auth.users (is_anonymous, raw_app_meta_data, raw_user_meta_data)
      values (true, '{"provider":"anonymous","providers":["anonymous"]}', $1) returning *`, [body.data || {}]);
    return send(res, 200, session(r.rows[0]));
  }
  if (p === '/token' && req.method === 'POST') {
    const grant = url.searchParams.get('grant_type');
    if (grant === 'password') {
      const r = await pool.query(`select * from auth.users where email = lower($1) and encrypted_password is not null
        and encrypted_password = extensions.crypt($2, encrypted_password)`, [body.email || '', body.password || '']);
      if (!r.rows[0]) return authErr(res, 400, 'invalid_credentials', 'Invalid login credentials');
      await pool.query('update auth.users set last_sign_in_at = now() where id = $1', [r.rows[0].id]);
      return send(res, 200, session(r.rows[0]));
    }
    if (grant === 'refresh_token') {
      const id = refresh.get(body.refresh_token);
      const u = id && await userById(id);
      if (!u) return authErr(res, 400, 'refresh_token_not_found', 'Invalid Refresh Token: Refresh Token Not Found');
      refresh.delete(body.refresh_token);
      return send(res, 200, session(u));
    }
    return authErr(res, 400, 'unsupported_grant_type', 'unsupported grant');
  }
  const c = claimsOf(req);
  if (p === '/user' && (req.method === 'GET' || req.method === 'PUT')) {
    const u = c.sub && await userById(c.sub);
    if (!u) return authErr(res, 401, 'bad_jwt', 'invalid JWT');
    return send(res, 200, userJson(u));
  }
  if (p === '/logout') return send(res, 204, '');
  return authErr(res, 404, 'not_found', 'Not found');
}

// ---------- Storage ----------
const store = path.join(work, 'storage');
function safePath(bucket, name) {
  const full = path.resolve(store, bucket, name);
  if (!full.startsWith(path.resolve(store, bucket) + path.sep)) throw new Error('BAD_PATH');
  return full;
}
async function storage(req, res, url) {
  const p = decodeURIComponent(url.pathname.replace('/storage/v1/object/', ''));
  const c = claimsOf(req);
  if (req.method === 'GET' && p.startsWith('public/')) {
    const [, bucket, ...rest] = p.split('/');
    const b = (await pool.query('select public from storage.buckets where id = $1', [bucket])).rows[0];
    const file = b && b.public && safePath(bucket, rest.join('/'));
    if (!file || !fs.existsSync(file)) return send(res, 400, { statusCode: '404', error: 'not_found', message: 'Object not found' });
    const meta = (await pool.query('select metadata from storage.objects where bucket_id = $1 and name = $2', [bucket, rest.join('/')])).rows[0];
    return send(res, 200, fs.readFileSync(file), { 'Content-Type': (meta && meta.metadata && meta.metadata.mimetype) || 'application/octet-stream' });
  }
  if (req.method === 'POST' || req.method === 'PUT') {
    const [bucket, ...rest] = p.split('/');
    const name = rest.join('/');
    let data = await readBody(req);
    let type = (req.headers['content-type'] || 'application/octet-stream').split(';')[0].trim();
    if (type === 'multipart/form-data') {
      const m = /boundary=(.+)$/.exec(req.headers['content-type']);
      const s = data.toString('latin1'); const parts = s.split('--' + m[1]);
      const part = parts.find(x => /filename=/.test(x)) || parts[1];
      const i = part.indexOf('\r\n\r\n');
      const ct = /Content-Type:\s*([^\r\n]+)/i.exec(part.slice(0, i));
      if (ct) type = ct[1].trim();
      data = Buffer.from(part.slice(i + 4, part.lastIndexOf('\r\n')), 'latin1');
    }
    const b = (await pool.query('select * from storage.buckets where id = $1', [bucket])).rows[0];
    if (!b) return send(res, 400, { statusCode: '404', error: 'Bucket not found', message: 'Bucket not found' });
    if (b.file_size_limit && data.length > b.file_size_limit)
      return send(res, 413, { statusCode: '413', error: 'Payload too large', message: 'The object exceeded the maximum allowed size' });
    if (b.allowed_mime_types && !b.allowed_mime_types.includes(type))
      return send(res, 400, { statusCode: '415', error: 'invalid_mime_type', message: `mime type ${type} is not supported` });
    try {
      await asCaller(c, cl => cl.query(`insert into storage.objects (bucket_id, name, owner, metadata) values ($1, $2, $3, $4)`,
        [bucket, name, c.sub || null, { mimetype: type, size: data.length }]));
    } catch (e) {
      if (e.code === '23505') return send(res, 400, { statusCode: '409', error: 'Duplicate', message: 'The resource already exists' });
      return send(res, 400, { statusCode: '403', error: 'Unauthorized', message: 'new row violates row-level security policy' });
    }
    const file = safePath(bucket, name);
    fs.mkdirSync(path.dirname(file), { recursive: true });
    fs.writeFileSync(file, data);
    return send(res, 200, { Key: `${bucket}/${name}`, Id: crypto.randomUUID() });
  }
  if (req.method === 'DELETE') {
    const bucket = p.split('/')[0];
    const body = JSON.parse((await readBody(req)).toString() || '{}');
    const names = body.prefixes || [];
    const gone = await asCaller(c, cl => cl.query('delete from storage.objects where bucket_id = $1 and name = any($2) returning name', [bucket, names]));
    for (const r of gone.rows) try { fs.unlinkSync(safePath(bucket, r.name)); } catch (_) {}
    return send(res, 200, gone.rows.map(r => ({ name: r.name, bucket_id: bucket })));
  }
  return send(res, 404, { message: 'Not found' });
}

// ---------- REST: straight to PostgREST ----------
function rest(req, res, url) {
  const c = claimsOf(req);
  const headers = { ...req.headers, host: `127.0.0.1:${PGRST_PORT}` };
  delete headers.apikey;
  headers.authorization = 'Bearer ' + (c.role === 'anon' ? ANON : req.headers.authorization.slice(7));
  const up = http.request({ host: '127.0.0.1', port: PGRST_PORT, method: req.method,
    path: url.pathname.replace('/rest/v1', '') + url.search, headers }, r => {
    const h = {};
    for (const [k, v] of Object.entries(r.headers)) if (!/^(access-control-|transfer-encoding$|connection$)/.test(k)) h[k] = v;
    Object.assign(h, CORS);
    res.writeHead(r.statusCode, h);
    r.pipe(res);
  });
  up.on('error', () => send(res, 503, { message: 'PostgREST not ready' }));
  req.pipe(up);
}

// ---------- HTTP ----------
const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://x');
  try {
    if (req.method === 'OPTIONS') return send(res, 204, '');
    if (url.pathname === '/health') return send(res, 200, { ok: true });
    if (url.pathname.startsWith('/rest/v1/')) return rest(req, res, url);
    if (url.pathname.startsWith('/auth/v1/')) return await auth(req, res, url);
    if (url.pathname.startsWith('/storage/v1/object/')) return await storage(req, res, url);
    return send(res, 404, { message: 'Not found' });
  } catch (e) {
    console.error('gateway error', e.message);
    if (!res.headersSent) send(res, 500, { message: 'gateway error' });
  }
});

// ---------- Realtime ----------
const sockets = new Set();
const wss = new WebSocketServer({ noServer: true });
server.on('upgrade', (req, sock, head) => {
  if (!req.url.startsWith('/realtime/v1/websocket')) return sock.destroy();
  wss.handleUpgrade(req, sock, head, ws => wss.emit('connection', ws, req));
});
wss.on('connection', (ws, req) => {
  const url = new URL(req.url, 'http://x');
  const s = { ws, topics: {}, arr: (url.searchParams.get('vsn') || '1.0.0') === '2.0.0', claims: verify(url.searchParams.get('apikey')) || { role: 'anon' } };
  s.send = (topic, event, payload, ref, joinRef = null) => {
    if (ws.readyState !== 1) return;
    ws.send(JSON.stringify(s.arr ? [joinRef, ref, topic, event, payload] : { topic, event, payload, ref, join_ref: joinRef }));
  };
  sockets.add(s);
  let nextId = 1000;
  ws.on('close', () => sockets.delete(s));
  ws.on('message', raw => {
    let msg; try { msg = JSON.parse(raw); } catch { return; }
    let joinRef, ref, topic, event, payload;
    if (Array.isArray(msg)) { s.arr = true; [joinRef, ref, topic, event, payload] = msg; }
    else ({ join_ref: joinRef, ref, topic, event, payload } = msg);
    let response = {};
    if (event === 'phx_join') {
      const tok = payload && (payload.access_token || (payload.config && payload.config.access_token));
      s.topics[topic] = { claims: verify(tok) || s.claims, binds: [] };
      const pc = (payload && payload.config && payload.config.postgres_changes) || [];
      s.topics[topic].binds = pc.map(f => ({ ...f, id: nextId++ }));
      response = { postgres_changes: s.topics[topic].binds };
    }
    if (event === 'access_token' && s.topics[topic]) s.topics[topic].claims = verify(payload.access_token) || { role: 'anon' };
    if (event === 'phx_leave') delete s.topics[topic];
    if (['phx_join', 'heartbeat', 'access_token', 'phx_leave'].includes(event))
      s.send(topic, 'phx_reply', { status: 'ok', response }, ref, joinRef);
  });
});
function matches(filter, rec) {
  if (!filter) return true;
  const m = /^([a-z_]+)=eq\.(.*)$/.exec(filter);
  return !m || (rec && String(rec[m[1]]) === m[2]);
}
async function canSee(claims, table, rec) {
  if (!rec || rec.id === undefined) return true;
  try {
    const r = await asCaller(claims, cl => cl.query(`select exists (select 1 from public.${table.replace(/[^a-z_]/g, '')} where id = $1) as ok`, [rec.id]));
    return r.rows[0].ok;
  } catch { return false; }
}
async function listen() {
  const c = new Client(pgConf);
  await c.connect();
  await c.query('listen ff_rt');
  c.on('notification', async n => {
    const ch = JSON.parse(n.payload);
    for (const s of sockets) for (const [topic, t] of Object.entries(s.topics)) {
      const ids = t.binds.filter(b => (b.schema || 'public') === ch.schema && b.table === ch.table
        && (b.event === '*' || b.event === ch.type) && matches(b.filter, ch.record || ch.old_record)).map(b => b.id);
      if (!ids.length) continue;
      // Like Supabase: deletes carry only the old key, others only reach those allowed to read the row
      if (ch.type !== 'DELETE' && !(await canSee(t.claims, ch.table, ch.record))) continue;
      const old = ch.type === 'DELETE' ? { id: ch.old_record && ch.old_record.id } : {};
      s.send(topic, 'postgres_changes', { ids, data: { type: ch.type, schema: ch.schema, table: ch.table,
        commit_timestamp: new Date().toISOString(), columns: [], errors: null, record: ch.record || {}, old_record: old } }, null);
    }
  });
  c.on('error', e => console.error('listen error', e.message));
}

listen().then(() => server.listen(GW_PORT, '127.0.0.1', () => console.log(`test gateway on http://127.0.0.1:${GW_PORT}`)));
for (const sig of ['SIGINT', 'SIGTERM']) process.on(sig, () => { pgrst.kill(); process.exit(0); });
