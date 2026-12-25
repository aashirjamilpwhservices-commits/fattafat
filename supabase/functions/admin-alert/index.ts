// FattaFat v1.5: order alerts for the admin, also when the admin page is closed.
//
// Called only by the database (send_admin_alert, through pg_net) with the
// x-alert-key header. Reads the order with the service role, then sends one
// web push to every saved device (or only the test to one device). Devices
// the push service no longer knows (404, 410) are removed.
//
// Function secrets (never in the repo): VAPID_KEYS (the JSON key pair) and
// ADMIN_ALERT_KEY. SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are set by Supabase.
import * as webpush from "jsr:@negrel/webpush@0.5.0";

type Device = { id: string; endpoint: string; p256dh: string; auth: string; admin_url: string };
type Alert = { title: string; body: string; tag: string; path: string };

const env = (k: string) => Deno.env.get(k) ?? "";
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

/** Compares without leaking where the strings differ. */
function sameKey(a: string, b: string): boolean {
  const x = new TextEncoder().encode(a), y = new TextEncoder().encode(b);
  let diff = x.length ^ y.length;
  for (let i = 0; i < Math.max(x.length, y.length); i++) diff |= (x[i] ?? 0) ^ (y[i] ?? 0);
  return diff === 0 && a.length > 0;
}

/** The service role key: the classic one, or the default of the newer secret keys. */
function serviceKey(): string {
  const classic = env("SUPABASE_SERVICE_ROLE_KEY");
  if (classic) return classic;
  try {
    const keys = JSON.parse(env("SUPABASE_SECRET_KEYS") || "{}");
    return keys.default ?? Object.values(keys)[0] ?? "";
  } catch {
    return "";
  }
}

async function rest(path: string, init: RequestInit = {}) {
  const key = serviceKey();
  // A newer secret key (sb_secret_...) is sent only as apikey; a classic one also as the bearer.
  const auth: Record<string, string> = key.startsWith("sb_") ? { apikey: key } : { apikey: key, Authorization: `Bearer ${key}` };
  const res = await fetch(`${env("SUPABASE_URL")}/rest/v1/${path}`, {
    ...init,
    headers: { ...auth, "Content-Type": "application/json", ...(init.headers ?? {}) },
  });
  if (!res.ok) throw new Error(`database ${res.status}`);
  return res.status === 204 ? null : res.json();
}

const rs = (n: number) => `Rs ${Math.round(n).toLocaleString("en-US")}`;

/** The text of each alert. No name, phone or address: it can show on a locked screen. */
async function alertFor(event: string, orderId: string | null): Promise<Alert | null> {
  if (event === "test") {
    return { title: "Test alert", body: "Order alerts work on this device.", tag: "fattafat-test", path: "/settings" };
  }
  if (!orderId) return null;
  const rows = await rest(
    `orders?id=eq.${encodeURIComponent(orderId)}&select=id,order_number,restaurant_name,total,kind,order_items(quantity)`,
  );
  const o = rows?.[0];
  if (!o) return null;
  const path = `/orders/${o.id}`;
  const tag = `order-${o.id}`;
  switch (event) {
    case "new_order": {
      const n = (o.order_items ?? []).reduce((s: number, i: { quantity: number }) => s + (i.quantity ?? 0), 0);
      const items = n === 1 ? "1 item" : `${n} items`;
      // v2.0: a parcel or an errand says so; no name, phone or address on a locked screen.
      if (o.kind === "parcel") return { title: `New parcel ${o.order_number}`, body: `Rider fee ${rs(Number(o.total))}`, tag, path };
      if (o.kind === "errand") return { title: `New errand ${o.order_number}`, body: "Buy for me", tag, path };
      return { title: `New order ${o.order_number}`, body: `${o.restaurant_name}, ${items}, ${rs(Number(o.total))}`, tag, path };
    }
    case "customer_cancelled":
      return { title: `${o.order_number} was cancelled`, body: "The customer cancelled it", tag, path };
    case "not_received":
      return { title: `${o.order_number}: not received`, body: "The customer says it didn't arrive", tag, path };
  }
  return null;
}

let vapid: CryptoKeyPair | null = null;
/** A new encryption key for every message (RFC 8291); the VAPID keys stay the same. */
async function appServer(contact: string) {
  vapid ??= await webpush.importVapidKeys(JSON.parse(env("VAPID_KEYS")));
  return webpush.ApplicationServer.new({ contactInformation: contact, vapidKeys: vapid });
}

Deno.serve(async (req) => {
  try {
    return await handle(req);
  } catch (e) {
    // Never a key in the answer: only what went wrong.
    console.error("admin-alert", String(e));
    return json({ error: String(e instanceof Error ? e.message : e).slice(0, 200) }, 500);
  }
});

async function handle(req: Request): Promise<Response> {
  if (req.method !== "POST") return json({ error: "method" }, 405);
  if (!sameKey(req.headers.get("x-alert-key") ?? "", env("ADMIN_ALERT_KEY"))) return json({ error: "forbidden" }, 401);
  let input: { event?: string; order_id?: string | null; device_id?: string | null };
  try {
    input = await req.json();
  } catch {
    return json({ error: "body" }, 400);
  }
  const event = String(input.event ?? "");
  const alert = await alertFor(event, input.order_id ?? null);
  if (!alert) return json({ sent: 0, reason: "nothing to send" });

  const filter = event === "test"
    ? (input.device_id ? `&id=eq.${encodeURIComponent(input.device_id)}` : "&id=is.null")
    : "";
  const devices: Device[] = await rest(`push_devices?select=id,endpoint,p256dh,auth,admin_url${filter}`);
  let sent = 0, removed = 0, failed = 0;
  await Promise.all(devices.map(async (d) => {
    const base = d.admin_url.replace(/\/+$/, "");
    const origin = new URL(base).origin;
    const message = JSON.stringify({ ...alert, url: base + alert.path, root: base });
    try {
      const as = await appServer(origin.startsWith("https://") ? origin : "mailto:alerts@fattafat.invalid");
      await as.subscribe({ endpoint: d.endpoint, keys: { p256dh: d.p256dh, auth: d.auth } })
        .pushTextMessage(message, { urgency: webpush.Urgency.High, ttl: 3600 });
      sent++;
    } catch (e) {
      const status = e instanceof webpush.PushMessageError ? e.response.status : 0;
      if (status === 404 || status === 410) {
        await rest(`push_devices?id=eq.${d.id}`, { method: "DELETE" }).catch(() => {});
        removed++;
      } else {
        failed++;
        console.warn("push failed", status || String(e));
      }
    }
  }));
  return json({ sent, removed, failed });
}
