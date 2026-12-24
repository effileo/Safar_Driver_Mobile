{{flutter_js}}
{{flutter_build_config}}

// Load the drawing engine from this app's own files, not from the internet.
_flutter.loader.load({
  config: { canvasKitBaseUrl: 'canvaskit/' },
});
