// Flutter's loader, plus removing the loading screen in index.html once the engine is ready.
{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load({
  onEntrypointLoaded: async function (engineInitializer) {
    const appRunner = await engineInitializer.initializeEngine();
    document.getElementById('splash')?.remove();
    await appRunner.runApp();
  },
});
