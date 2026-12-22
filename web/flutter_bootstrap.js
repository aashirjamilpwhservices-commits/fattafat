{{flutter_js}}
{{flutter_build_config}}

// If the app can't start, or isn't ready after 30 seconds, say so and offer
// Try again instead of leaving the loading bar running forever.
(function () {
  var failed = false;
  function fail() {
    var splash = document.getElementById('splash');
    if (failed || !splash) return;
    failed = true;
    splash.classList.add('failed');
    splash.setAttribute('aria-label', 'FattaFat is taking too long to open');
  }
  window.ffLoadFailed = fail;
  setTimeout(fail, 30000);
  window.addEventListener('unhandledrejection', function () {
    if (document.getElementById('splash')) fail();
  });

  // CanvasKit loads from this site, not a CDN, so the app works wherever the
  // site loads. tool/slim_build.sh renames the folder for every release, so a
  // browser never reuses a copy cached before an update.
  try {
    var started = _flutter.loader.load({
      config: { canvasKitBaseUrl: "canvaskit/" },
    });
    if (started && started.catch) started.catch(fail);
  } catch (e) {
    fail();
  }
})();
