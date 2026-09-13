import 'dart:developer' as developer;
import 'dart:ffi';
import 'dart:io';
import 'dart:ui';

import 'package:ffi/ffi.dart';

// FFI Typedefs
typedef SetTextNative = Void Function(Pointer<Utf8>);
typedef SetTextDart = void Function(Pointer<Utf8>);

typedef RegisterCallbackNative =
    Void Function(Pointer<NativeFunction<Void Function()>>);
typedef RegisterCallbackDart =
    void Function(Pointer<NativeFunction<Void Function()>>);

typedef ResetNative = Void Function();
typedef ResetDart = void Function();

typedef GetThreadIdNative = Uint64 Function();
typedef GetThreadIdDart = int Function();

typedef IsMainThreadNative = Bool Function();
typedef IsMainThreadDart = bool Function();

typedef TestReentrancyNative = Void Function();
typedef TestReentrancyDart = void Function();

late final DynamicLibrary _nativeLib;
late final SetTextDart _setText;
late final RegisterCallbackDart _registerCallback;
late final ResetDart _reset;
late final GetThreadIdDart _getThreadId;
late final IsMainThreadDart _isMainThread;
late final TestReentrancyDart _testReentrancy;

// Counter state
int _counter = 0;
int _callbackCount = 0;

// Hot reload label prefix - modifying this proves hot reload updates live behavior!
String get counterPrefix => 'Counter';

void updateNativeText(String text) {
  final ptr = text.toNativeUtf8();
  _setText(ptr);
  calloc.free(ptr);
}

// Native -> Dart callback
void onNativeButtonClicked() {
  _callbackCount++;
  _counter++;
  final tid = _getThreadId();
  final isMain = _isMainThread();
  print(
    '[Dart Callback] Invoked from native UI! callCount=$_callbackCount, counter=$_counter, threadId=$tid, isMain=$isMain',
  );

  // Synchronously update native text control via Dart -> native FFI
  final newText = '$counterPrefix: $_counter';
  updateNativeText(newText);
  print('[Dart Callback] Synchronously updated native text to: "$newText"');
}

void initFfi() {
  if (Platform.isIOS || Platform.isMacOS) {
    _nativeLib = DynamicLibrary.process();
  } else if (Platform.isAndroid) {
    _nativeLib = DynamicLibrary.open('libnatively_spike.so');
  } else {
    throw UnsupportedError('Unsupported platform: ${Platform.operatingSystem}');
  }

  _setText = _nativeLib
      .lookup<NativeFunction<SetTextNative>>('natively_spike_set_text')
      .asFunction<SetTextDart>();

  _registerCallback = _nativeLib
      .lookup<NativeFunction<RegisterCallbackNative>>(
        'natively_spike_register_click_callback',
      )
      .asFunction<RegisterCallbackDart>();

  _reset = _nativeLib
      .lookup<NativeFunction<ResetNative>>('natively_spike_reset')
      .asFunction<ResetDart>();

  _getThreadId = _nativeLib
      .lookup<NativeFunction<GetThreadIdNative>>('natively_spike_get_thread_id')
      .asFunction<GetThreadIdDart>();

  _isMainThread = _nativeLib
      .lookup<NativeFunction<IsMainThreadNative>>(
        'natively_spike_is_main_thread',
      )
      .asFunction<IsMainThreadDart>();

  _testReentrancy = _nativeLib
      .lookup<NativeFunction<TestReentrancyNative>>(
        'natively_spike_test_reentrancy',
      )
      .asFunction<TestReentrancyDart>();
}

void main() {
  print('========================================');
  print('[Dart main] Bootstrapping Natively Flutter Zero spike...');
  print('========================================');

  initFfi();

  final dartTid = _getThreadId();
  final isMain = _isMainThread();
  print(
    '[Dart main] Execution thread: threadId=$dartTid, isMainThread=$isMain',
  );

  // Register hot restart listener using Flutter Zero runtime API
  PlatformDispatcher.instance.registerHotRestartListener(() {
    print(
      '[Dart Hot Restart] Listener invoked! Resetting native host state...',
    );
    _reset();
    _counter = 0;
    _callbackCount = 0;
    print('[Dart Hot Restart] Host state reset complete.');
  });

  // Register hot reload reassemble extension (called by Flutter tooling on 'r')
  developer.registerExtension('ext.flutter.reassemble', (
    method,
    parameters,
  ) async {
    print(
      '[Dart Reassemble] Hot reload triggered reassemble! Updating native UI with current state...',
    );
    updateNativeText('$counterPrefix: $_counter');
    return developer.ServiceExtensionResponse.result('{}');
  });

  // Register the Dart callback pointer with native host
  final callbackPointer = Pointer.fromFunction<Void Function()>(
    onNativeButtonClicked,
  );
  _registerCallback(callbackPointer);
  print('[Dart main] Registered Dart callback pointer with native host.');

  // Set initial text on native control
  updateNativeText('$counterPrefix: 0');
  print('[Dart main] Initialized native control with "$counterPrefix: 0"');

  // Test synchronous reentrancy: native -> Dart callback -> native set_text
  print('[Dart main] Testing synchronous reentrancy...');
  _testReentrancy();
  print(
    '[Dart main] Synchronous reentrancy test finished successfully! Counter is now $_counter',
  );

  print('========================================');
  print(
    '[Dart main] Spike application initialized and ready for interactive taps!',
  );
  print('========================================');
}
