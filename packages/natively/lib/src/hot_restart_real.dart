import 'dart:ui' as ui;

/// Registers Natively for Flutter Zero hot-restart notifications.
///
/// Returns `false` when the runtime does not expose the expected
/// Flutter Zero hot-restart hook.
bool registerPlatformHotRestart(void Function() onRestart) {
  final dispatcher = ui.PlatformDispatcher.instance;

  try {
    // Flutter Zero-specific API that is not part of the standard
    // PlatformDispatcher static interface.
    dispatcher.registerHotRestartListener(onRestart);
    return true;
  } on NoSuchMethodError {
    return false;
  }
}

/// Releases the exact listener owned by a bootstrap attempt.
void unregisterPlatformHotRestart(void Function() onRestart) {
  final dispatcher = ui.PlatformDispatcher.instance;
  // Flutter Zero-specific API, verified against the pinned runtime source.
  dispatcher.unregisterHotRestartListener(onRestart);
}
