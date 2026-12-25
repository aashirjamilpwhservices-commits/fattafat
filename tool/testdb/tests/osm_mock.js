// Stand-ins for OpenStreetMap tiles and Nominatim, which this container can't reach.
const fs = require('fs');
const tile = fs.readFileSync(__dirname + '/tile.png');
const HUB = { lat: 32.9277, lng: 72.4156 };
const places = {
  near: { lat: 32.9300, lon: 72.4180, name: 'Jamia Masjid', address: { road: 'Main Bazaar Road', neighbourhood: 'Main Bazaar' } },
  two: { lat: 32.9457, lon: 72.4156, name: '', address: { road: 'College Road', suburb: 'Mohalla Eidgah' } },
  far: { lat: 33.1000, lon: 72.4156, name: 'Far Village', address: { village: 'Far Village' } },
};
async function install(ctx, log = []) {
  await ctx.route('https://tile.openstreetmap.org/**', r => { log.push('tile'); r.fulfill({ status: 200, contentType: 'image/png', body: tile, headers: { 'access-control-allow-origin': '*' } }); });
  await ctx.route('https://nominatim.openstreetmap.org/**', r => {
    const u = new URL(r.request().url()); log.push('nominatim ' + u.pathname + ' ' + (u.searchParams.get('q') || u.searchParams.get('lat')));
    const hdr = { 'access-control-allow-origin': '*' };
    if (u.pathname === '/search') {
      const p = places[u.searchParams.get('q')];
      const out = p ? [{ ...p, display_name: (p.name || p.address.road || '') + ', Talagang' }] : [];
      return r.fulfill({ status: 200, contentType: 'application/json', body: JSON.stringify(out), headers: hdr });
    }
    const lat = +u.searchParams.get('lat');
    const p = Object.values(places).sort((a, b) => Math.abs(a.lat - lat) - Math.abs(b.lat - lat))[0];
    r.fulfill({ status: 200, contentType: 'application/json', headers: hdr,
      body: JSON.stringify({ lat: u.searchParams.get('lat'), lon: u.searchParams.get('lon'), name: p.name, display_name: 'x', address: p.address }) });
  });
}
module.exports = { install, HUB, places };
