// FattaFat test database: Autotest data. Test only: never used with the live project.
// Makes a test admin (password kept in <work>/admin.json, never printed), opens the store all day,
// and adds Autotest shops and items. Run again to reset only these rows.
'use strict';
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const { Client } = require('./node_modules/pg');

const work = process.argv[2] || '/var/lib/ff-testdb';
const c = new Client({ host: path.join(work, 'sock'), port: +(process.env.PGPORT || 54329), user: 'postgres', database: 'fattafat' });

(async () => {
  await c.connect();
  const adminFile = path.join(work, 'admin.json');
  let admin = fs.existsSync(adminFile) ? JSON.parse(fs.readFileSync(adminFile, 'utf8')) : null;
  if (!admin) {
    admin = { email: 'autotest-admin@example.test', password: crypto.randomBytes(18).toString('base64url') };
    fs.writeFileSync(adminFile, JSON.stringify(admin), { mode: 0o600 });
  }
  await c.query('begin');
  await c.query(`insert into auth.users (email, encrypted_password, raw_app_meta_data)
    values ($1, extensions.crypt($2, extensions.gen_salt('bf')), '{"role":"admin","provider":"email"}')
    on conflict (email) do update set encrypted_password = excluded.encrypted_password, raw_app_meta_data = excluded.raw_app_meta_data`,
  [admin.email, admin.password]);
  // The store is open all day so tests can order at any hour
  await c.query(`update settings set is_open = true, opens_at = '00:00', closes_at = '00:00', rider_available = true where id = 1`);

  await c.query(`delete from restaurants where name like 'Autotest%'`);
  await c.query(`delete from store_types where name like 'Autotest%'`);
  const t = (await c.query(`insert into store_types (name, icon, sort_order) values ('Autotest food', 'restaurant', 9) returning id`)).rows[0].id;
  const shops = [
    ['Autotest Burger Point', '03001234567', [['Burgers', [['Autotest Zinger Burger', 550, 'Crispy chicken burger', true], ['Autotest Beef Burger', 650, null, false]]],
      ['Drinks', [['Autotest Cola', 120, '500 ml', false]]]]],
    ['Autotest Karahi House', '03007654321', [['Karahi', [['Autotest Chicken Karahi', 1400, 'Half kg', true], ['Autotest Naan', 30, null, false]]]]],
  ];
  const ids = {};
  for (const [i, [name, phone, cats]] of shops.entries()) {
    const r = (await c.query(`insert into restaurants (name, phone, opens_at, closes_at, eta_minutes, is_open, is_active, sort_order, store_type_id)
      values ($1, $2, '00:00', '00:00', 30, true, true, $3, $4) returning id`, [name, phone, i + 1, t])).rows[0].id;
    ids[name] = { id: r, items: {} };
    for (const [j, [cat, items]] of cats.entries()) {
      const k = (await c.query(`insert into categories (restaurant_id, name, sort_order) values ($1, $2, $3) returning id`, [r, cat, j + 1])).rows[0].id;
      for (const [n, [item, price, desc, featured]] of items.entries()) {
        const m = (await c.query(`insert into menu_items (category_id, name, description, price, is_available, sort_order, is_featured)
          values ($1, $2, $3, $4, true, $5, $6) returning id`, [k, item, desc, price, n + 1, featured])).rows[0].id;
        ids[name].items[item] = m;
      }
    }
  }
  await c.query('commit');
  fs.writeFileSync(path.join(work, 'seed.json'), JSON.stringify({ store_type: t, shops: ids }, null, 1));
  console.log('Autotest data ready:', Object.keys(ids).join(', '));
  await c.end();
})().catch(async e => { console.error(e.message); await c.query('rollback').catch(() => {}); process.exit(1); });
