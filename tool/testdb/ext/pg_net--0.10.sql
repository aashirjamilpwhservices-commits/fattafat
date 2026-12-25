create schema if not exists net;
create table net.http_request_queue (
  id bigserial primary key, method text not null default 'POST', url text not null,
  headers jsonb, body jsonb, timeout_milliseconds int, created timestamptz not null default now());
create table net._http_response (
  id bigint, status_code int, content_type text, headers jsonb, content text,
  timed_out boolean, error_msg text, created timestamptz not null default now());
create function net.http_post(url text, body jsonb default '{}'::jsonb, params jsonb default '{}'::jsonb,
  headers jsonb default '{"Content-Type": "application/json"}'::jsonb, timeout_milliseconds int default 5000)
returns bigint language sql as $$
  insert into net.http_request_queue (url, headers, body, timeout_milliseconds)
  values (url, headers, body, timeout_milliseconds) returning id
$$;
