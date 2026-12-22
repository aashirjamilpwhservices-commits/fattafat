-- FattaFat v1.1.0, part 2. Run right before uploading the v1.1.0 zip.
-- From this moment the v1.0 site can no longer place orders.
-- The old version is removed, so nobody can order around the radius check
drop function place_order(uuid,uuid,uuid,text,text,text,text,double precision,double precision,text,jsonb,numeric);
