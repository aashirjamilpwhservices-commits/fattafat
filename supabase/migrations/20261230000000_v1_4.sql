-- FattaFat v1.4.0. Run once, after the v1.3 migration. Keeps all existing data.

-- ---------- Find my order: the person who ordered and the receiver ----------
create or replace function find_order(p_order_number text, p_phone text) returns json
language plpgsql volatile security definer set search_path = public as $$
declare v_phone text := normalize_phone(p_phone); v_no text; v_token text;
begin
  if v_phone !~ '^03[0-9]{9}$' then return json_build_object('ok', false, 'reason', 'BAD_PHONE'); end if;
  delete from find_order_tries where tried_at < now() - interval '1 day';
  if (select count(*) from find_order_tries
      where phone = v_phone and tried_at > now() - interval '1 hour') >= 10 then
    return json_build_object('ok', false, 'reason', 'TOO_MANY_TRIES');
  end if;
  insert into find_order_tries (phone) values (v_phone);
  v_no := regexp_replace(coalesce(p_order_number, ''), '[^0-9]', '', 'g');   -- "ff 14", "FF-0014", "14"
  if v_no <> '' and length(v_no) <= 9 then
    select tracking_token into v_token from orders
    where order_number = 'FF-' || lpad(ltrim(v_no, '0'), greatest(4, length(ltrim(v_no, '0'))), '0')
      and (customer_phone = v_phone or receiver_phone = v_phone);
  end if;
  if v_token is null then return json_build_object('ok', false, 'reason', 'NOT_FOUND'); end if;
  return json_build_object('ok', true, 'tracking_token', v_token);
end $$;
