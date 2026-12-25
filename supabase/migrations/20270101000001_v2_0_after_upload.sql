-- FattaFat v2.0.0, part 2. Run right after the v2.0.0 zip is live. The v1.5 site can't place orders after it.
select backfill_order_stores();
drop function place_order(uuid,uuid,text,text,text,text,text,double precision,double precision,text,jsonb,numeric,text,text);
drop function delivery_quote(double precision, double precision);
