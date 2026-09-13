import 'dart:ffi';
import 'dart:io';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_runtime/natively_runtime.dart';
import 'package:natively_widgets/natively_widgets.dart';

import 'counter.dart';
import 'flutter_zero_runtime.dart';

void main() {
  if (!Platform.isIOS && !Platform.isAndroid) {
    throw UnsupportedError(
      'Canonical Counter acceptance runs on iOS or Android.',
    );
  }

  final library = Platform.isAndroid
      ? DynamicLibrary.open('libnatively_android.so')
      : DynamicLibrary.process();

  final isMain = library.lookupFunction<Bool Function(), bool Function()>(
    Platform.isAndroid
        ? 'natively_android_is_main_thread'
        : 'natively_spike_is_main_thread',
  );
  final report = library.lookupFunction<Void Function(Int64, Int64), void Function(int, int)>(
    Platform.isAndroid ? 'natively_phase5_report' : 'natively_phase4_report',
  );

  final bindings = Platform.isAndroid
      ? NativelyFfiBindings.android(library)
      : NativelyFfiBindings.ios(library);
  if (bindings.abiVersion() != 1) {
    throw StateError('Unsupported host ABI version: ${bindings.abiVersion()}');
  }
  if (bindings.isHostReady != null && bindings.isHostReady!() == 0) {
    throw StateError('Native host is not ready for mutations');
  }
  bindings.reset();

  final consumer = FfiMutationConsumer(bindings: bindings);
  final engine = NativelyEngine(
    consumer: consumer,
    layoutOwner: LayoutOwner(),
  );

  final root = const NativeControlRoot(child: Counter()).createElement();
  engine.rootElement = root;
  root.mount(null, null);

  root.layoutNode.attach(engine.layoutOwner!);
  root.layoutNode.layout(BoxConstraints.tight(const Size(200, 120)));

  engine.materializer = DelegateNativeTreeMaterializer(
    root.materialise,
    hasPendingNativeChanges: () => root.hasPendingNativeChanges,
    materialiseIncrementalCallback: (_, previous) {
      final snapshot = root.materialiseIncremental(previous);
      return NativeMaterializationResult(
        snapshot: snapshot,
        changeSet: root.changeSet,
        materializedNodeCount: root.materializedNodeCount,
      );
    },
  );

  late final RuntimeSession runtime;

  final events = FfiEventBridge(
    bindings: bindings,
    onEvent: (descriptor, [payload]) {
      engine.registerEventCallback(
        descriptor,
        (payload) => root.dispatchEvent(descriptor, payload),
      );
      engine.dispatchEvent(descriptor, payload);
      runtime.requestFlush();
    },
  );

  void teardown(Element element) {
    element.deactivate();
    element.visitChildren(teardown);
    element.unmount();
  }

  void reassemble(Element element) {
    element.markNeedsBuild();
    element.visitChildren(reassemble);
  }

  runtime = RuntimeSession(
    adapter: FlutterZeroRuntime(runsOnPlatformThread: isMain()),
    engine: engine,
    reassembleTree: () => reassemble(root),
    disposeTree: () => teardown(root),
    closeEvents: events.close,
    resetHost: bindings.reset,
    afterFlush: () {
      report(consumer.commitCallCount, root.materializedNodeCount);
    },
  );

  runtime.start();
  final initial = engine.flush();

  if (bindings.mountContentRoot(root.nativeId.value) != 0) {
    throw StateError('Content mount failed for node ${root.nativeId.value}');
  }

  // ignore: avoid_print
  print('Phase4 initial batch: ${initial.mutations}');
  report(consumer.commitCallCount, root.materializedNodeCount);
}
