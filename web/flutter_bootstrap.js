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
  window.ffLoadFailed = fail;
  setTimeout(fail, 30000);
  window.addEventListener('unhandledrejection', function () {
    if (!window.ffUsable) fail();
  });

  // The app's files live in a folder named after the version (made by
  // tool/slim_build.sh, which fills in its name). A new release has a new
  // folder, so browsers keep each one for a year and never mix old and new
  // files. CanvasKit loads from this site, not a CDN.
  try {
    var started = _flutter.loader.load({
      config: {
        entrypointBaseUrl: "APP_DIR/",
        assetBase: "APP_DIR/",
        canvasKitBaseUrl: "APP_DIR/canvaskit/",
      },
    });
    if (started && started.catch) started.catch(fail);
  } catch (e) {
    fail();
  }
})();
