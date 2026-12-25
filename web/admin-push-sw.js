// FattaFat order alerts for the admin (v1.5 section 6).
// Only push and notificationclick: no fetch handler and no cache, so it can
// never serve an old version of the app. Registered only after Turn on.
'use strict';

function adminRoot(d) {
  try { return new URL(d.root || d.url, self.location.origin).pathname.replace(/\/+$/, ''); } catch (e) { return ''; }
}

function isAdminTab(client, root) {
  try { var p = new URL(client.url).pathname; return !!root && (p === root || p.indexOf(root + '/') === 0); } catch (e) { return false; }
}

self.addEventListener('install', function () { self.skipWaiting(); });
self.addEventListener('activate', function (e) { e.waitUntil(self.clients.claim()); });

self.addEventListener('push', function (e) {
  var d = {};
  try { d = e.data ? e.data.json() : {}; } catch (err) { d = { title: 'FattaFat', body: e.data ? e.data.text() : '' }; }
  var root = adminRoot(d);
  e.waitUntil(self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then(function (wins) {
    // An admin page that is open and visible on this device plays its own
    // tone and banner: one sound per device, never two. A test always shows.
    var visible = wins.some(function (w) { return w.visibilityState === 'visible' && isAdminTab(w, root); });
    if (visible && d.tag !== 'fattafat-test') return;
    return self.registration.showNotification(d.title || 'FattaFat', {
      body: d.body || '',
      tag: d.tag || 'fattafat',
      renotify: true,
      requireInteraction: true,
      vibrate: [200, 100, 200, 100, 200],
      icon: '/icons/Icon-192.png',
      badge: '/icons/Icon-192.png',
      data: { url: d.url || '/', root: root },
    });
  }));
});

self.addEventListener('notificationclick', function (e) {
  e.notification.close();
  var data = e.notification.data || {};
  var url = data.url || '/';
  e.waitUntil(self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then(function (wins) {
    // Use an admin tab that is already open: it opens the order itself.
    var tab = wins.filter(function (w) { return isAdminTab(w, data.root); })[0];
    if (tab) {
      tab.postMessage({ type: 'ff-open', url: url });
      return tab.focus().catch(function () {});
    }
    // Otherwise a new one (the login first, if needed).
    return self.clients.openWindow(url);
  }));
});
