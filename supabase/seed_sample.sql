-- Sample data for testing only. Every name starts with "Sample".
insert into areas (name, delivery_fee, sort_order) values
  ('Sample Area 1', 100, 1), ('Sample Area 2', 100, 2);

with r as (
  insert into restaurants (name, opens_at, closes_at, eta_minutes, sort_order) values
    ('Sample Karahi House', '12:00', '23:30', 45, 1),
    ('Sample Pizza Point', '12:00', '23:30', 40, 2),
    ('Sample Bakery', '09:00', '22:00', 30, 3)
  returning id, name
), c as (
  insert into categories (restaurant_id, name, sort_order)
  select r.id, v.cat, v.ord from r join (values
    ('Sample Karahi House', 'Karahi', 1), ('Sample Karahi House', 'Naan & Roti', 2),
    ('Sample Pizza Point', 'Pizza', 1), ('Sample Bakery', 'Cakes', 1)
  ) v(rest, cat, ord) on v.rest = r.name
  returning id, name
)
insert into menu_items (category_id, name, description, price, is_available, sort_order)
select c.id, v.item, v.descr, v.price, v.avail, v.ord from c join (values
  ('Karahi', 'Chicken Karahi (Half)', 'Serves 2', 900, true, 1),
  ('Karahi', 'Chicken Karahi (Full)', 'Serves 4', 1700, true, 2),
  ('Naan & Roti', 'Roghni Naan', null, 60, true, 1),
  ('Pizza', 'Chicken Tikka Pizza (Small)', '7 inch', 550, true, 1),
  ('Pizza', 'Chicken Tikka Pizza (Large)', '12 inch', 1350, true, 2),
  ('Cakes', 'Chocolate Cake (1 lb)', null, 800, false, 1)
) v(cat, item, descr, price, avail, ord) on v.cat = c.name;
