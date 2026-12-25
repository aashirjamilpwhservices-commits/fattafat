# Test database

A local copy of the FattaFat database structure for tests. It never talks to the live project and holds
only Autotest data.

- `setup.sh <dir> [last migration]` builds PostgreSQL 16 in `<dir>` (use `/var/lib/ff-testdb`) on port 54329,
  adds the parts of Supabase the migrations use (`supabase_shim.sql`, a `pg_net` stand-in that only queues
  requests), and runs every migration in `supabase/migrations` in order. Table and function rights for
  `anon`, `authenticated` and `service_role` match the live project exactly (compared with a catalog query).
- `seed.js <dir>` adds Autotest shops and items, opens the store all day, and makes a test admin whose password
  is kept only in `<dir>/admin.json`.
- `gateway.js <dir>` serves the Supabase addresses on http://127.0.0.1:54321: REST through PostgREST 12
  (`postgrest` on the PATH), anonymous and password sign-in, realtime changes checked against each
  subscriber's row-level security, and storage checked by the storage policies.
- `route.js` sends a Playwright page's Supabase calls to the gateway, so a published zip can be tested
  without touching live data.

Setup: `cd tool/testdb && npm install`, then the three commands above.

## Browser tests

`tests/` holds the browser tests that run against this database through the gateway
(Playwright, with every Supabase call routed by `route.js`). Start the gateway first, then:

    cd tool/testdb/tests
    node t21_step2.js          # v2.0 step 2: Rates, shop pin, the map (app on :8080)
    BASE=http://localhost:8090 node t20_zip.js run   # a published zip orders on the test database

They use only Autotest data and put back what they change.
