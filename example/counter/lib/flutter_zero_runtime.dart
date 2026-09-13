import 'dart:async';
import 'dart:developer' as developer;
import 'dart:ui' as ui;

import 'package:natively_runtime/natively_runtime.dart';

/// The pinned Flutter Zero APIs are isolated in this concrete runtime adapter.
class FlutterZeroRuntime implements RuntimeAdapter {
  FlutterZeroRuntime({required this.runsOnPlatformThread});

  @override
  final bool runsOnPlatformThread;

  @override
  void schedule(void Function() callback) {
    Timer.run(callback);
  }

  @override
  void installLifecycleHooks({
    required void Function() reassemble,
    required void Function() restart,
  }) {
    ui.PlatformDispatcher.instance.registerHotRestartListener(restart);
    developer.registerExtension('ext.flutter.reassemble', (_, parameters) async {
      reassemble();
      return developer.ServiceExtensionResponse.result('{}');
    });
  }
}
