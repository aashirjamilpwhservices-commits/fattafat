{{flutter_js}}
{{flutter_build_config}}

// If the app can't start, or isn't ready after 30 seconds, say so and offer
// Try again. index.html draws the message (ffShowFail) over its first screen.
(function () {
  var failed = false;
  function fail() {
    if (failed || window.ffUsable) return;
    failed = true;
    if (window.ffShowFail) window.ffShowFail();
  }
  // A load that went wrong: index.html switches to the plain files once
  // (ffFallBack), then shows Try again if those fail too.
  function broken(why) {
    if (window.ffUsable) return;
    if (window.ffFallBack) window.ffFallBack(why); else fail();
  }
  window.ffLoadFailed = function () { broken('start'); };
  // Too slow is not broken: Try again, without switching files.
  setTimeout(fail, 30000);
  window.addEventListener('unhandledrejection', function () { broken('start'); });
  // Keep the plain files for this version once they have worked.
  if (window.ffPlain) {
    var keep = setInterval(function () {
      if (!window.ffUsable) return;
      clearInterval(keep);
      try { localStorage.setItem('ff_plain', "APP_DIR"); } catch (e) {}
    }, 500);
  }

  // The app's files live in a folder named after the version (made by
  // tool/slim_build.sh, which fills in its name). A new release has a new
  // folder, so browsers keep each one for a year and never mix old and new
  // files. CanvasKit loads from this site, not a CDN.
  try {
    var dir = window.ffDir || "APP_DIR";
    var started = _flutter.loader.load({
      config: {
        entrypointBaseUrl: dir + "/",
        assetBase: dir + "/",
        canvasKitBaseUrl: dir + "/canvaskit/",
      },
    });
    if (started && started.catch) started.catch(function () { broken('start'); });
  } catch (e) {
    broken('start');
  }
})();
