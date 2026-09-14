/// The standalone Dart VM does not provide Flutter Zero lifecycle hooks.
bool registerPlatformHotRestart(void Function() onRestart) => false;
void unregisterPlatformHotRestart(void Function() onRestart) {}
