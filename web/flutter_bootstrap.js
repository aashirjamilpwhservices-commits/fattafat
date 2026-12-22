{{flutter_js}}
{{flutter_build_config}}

// Load CanvasKit from this site instead of a CDN, so the app works
// wherever the site itself loads.
_flutter.loader.load({
  config: { canvasKitBaseUrl: "canvaskit/" },
});
