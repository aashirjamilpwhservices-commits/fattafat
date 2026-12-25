-- Test only: every table in the supabase_realtime publication tells the test gateway about its changes,
-- which passes them to open pages the way Supabase Realtime does.
create schema if not exists testshim;
create or replace function testshim.notify_change() returns trigger language plpgsql as $$
begin
  perform pg_notify('ff_rt', json_build_object('schema', tg_table_schema, 'table', tg_table_name, 'type', tg_op,
    'record', case when tg_op = 'DELETE' then null else row_to_json(new) end,
    'old_record', case when tg_op = 'UPDATE' or tg_op = 'DELETE' then row_to_json(old) end)::text);
  return null;
end $$;
do $$ declare t record; begin
  for t in select schemaname, tablename from pg_publication_tables where pubname = 'supabase_realtime' loop
    execute format('drop trigger if exists zz_testshim_rt on %I.%I', t.schemaname, t.tablename);
    execute format('create trigger zz_testshim_rt after insert or update or delete on %I.%I for each row execute function testshim.notify_change()', t.schemaname, t.tablename);
  end loop;
end $$;
