-- FattaFat v1.5.0, after 20261231000000_v1_5.sql. Keeps all existing data.
-- The admin-alert Edge Function reads the order and the saved devices with
-- the service role, and removes devices the push service no longer knows.
-- This project gives the service role no table access by default.
grant select on orders, order_items to service_role;
grant select, delete on push_devices to service_role;
