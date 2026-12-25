-- FattaFat v1.5.0. Run once, after the v1.4 migration. Keeps all existing data.
create extension if not exists pg_net;

-- ---------- Devices that get order alerts, also when the admin page is closed ----------
create table push_devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  endpoint text not null unique check (endpoint ~ '^https://' and length(endpoint) <= 2000),
  p256dh text not null check (length(p256dh) <= 300),
  auth text not null check (length(auth) <= 100),
  label text not null check (length(label) between 1 and 60),   -- "Chrome on Windows"
  admin_url text not null check (admin_url ~ '^https?://' and length(admin_url) <= 300),
  created_at timestamptz not null default now()
);
alter table push_devices enable row level security;
revoke all on push_devices from anon, authenticated;
grant select, delete on push_devices to authenticated;
create policy push_devices_admin on push_devices for all to authenticated
  using (is_admin()) with check (is_admin());

create function save_push_device(p_endpoint text, p_p256dh text, p_auth text, p_label text, p_admin_url text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'NOT_ALLOWED'; end if;
  insert into push_devices (user_id, endpoint, p256dh, auth, label, admin_url)
  values (auth.uid(), p_endpoint, p_p256dh, p_auth, p_label, p_admin_url)
  on conflict (endpoint) do update set user_id = excluded.user_id, p256dh = excluded.p256dh,
    auth = excluded.auth, label = excluded.label, admin_url = excluded.admin_url;
end $$;

-- ---------- Tell the Edge Function, once per event ----------
-- The address and key come from Vault. Without them nothing is sent, and an
-- alert that fails must never stop an order.
create function send_admin_alert(p_event text, p_order_id uuid, p_device_id uuid default null) returns void
language plpgsql security definer set search_path = public as $$
declare v_url text; v_key text;
begin
  select decrypted_secret into v_url from vault.decrypted_secrets where name = 'admin_alert_url';
  select decrypted_secret into v_key from vault.decrypted_secrets where name = 'admin_alert_key';
  if v_url is null or v_key is null then return; end if;
  perform net.http_post(
    url := v_url,
    body := jsonb_build_object('event', p_event, 'order_id', p_order_id, 'device_id', p_device_id),
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-alert-key', v_key));
exception when others then
  raise warning 'Admin alert not sent: %', sqlerrm;
end $$;
revoke execute on function send_admin_alert(text, uuid, uuid) from public, anon, authenticated;

create function order_alert() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    perform send_admin_alert('new_order', new.id);
  elsif new.status = 'cancelled' and old.status <> 'cancelled' and new.cancelled_by = 'customer' then
    perform send_admin_alert('customer_cancelled', new.id);
  elsif new.not_received_at is not null and old.not_received_at is null then
    perform send_admin_alert('not_received', new.id);
  end if;
  return null;
end $$;
create trigger trg_order_alert after insert or update on orders
for each row execute function order_alert();

create function test_push_device(p_device_id uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'NOT_ALLOWED'; end if;
  perform send_admin_alert('test', null, p_device_id);
end $$;

revoke execute on function save_push_device(text, text, text, text, text), test_push_device(uuid), order_alert() from public, anon;
grant execute on function save_push_device(text, text, text, text, text), test_push_device(uuid) to authenticated;
