import 'dart:async';

import 'package:natively/natively.dart';
import 'package:natively_engine/natively_engine.dart' show ProductionDirtyQueue;
import 'package:natively_layout/natively_layout.dart' show LayoutOwner;
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart'
    show NativeControlRoot, NativeControlRootElement;
import 'package:test/test.dart';

const _scroll = SingleChildScrollView(
  primary: false,

  child: SizedBox(height: 600),
);

void main() {
  test(
    'native and controller starts share one Future and retained viewport',
    () async {
      final controller = RefreshController();
      final work = Completer<void>();
      var calls = 0;
      final harness = _Harness(
        RefreshIndicator(
          controller: controller,
          onRefresh: () {
            calls++;
            return work.future;
          },

          child: _scroll,
        ),
      );
      final original = harness.refresh;
      final scroll = harness.snapshot[original.children.single]!;
      expect(scroll.viewType, const NativeViewType('UIScrollView'));
      expect(original.frame, const Rect.fromLTWH(0, 0, 300, 200));
      expect(scroll.frame, original.frame);

      harness.activate(original.id);
      final first = controller.refresh();
      expect(controller.refresh(), same(first));
      expect(calls, 1);
      harness.flush();
      expect(harness.refresh.id, original.id);
      expect(harness.refresh.children.single, scroll.id);
      expect(harness.refreshing, isTrue);

      work.complete();
      await first;
      harness.flush();
      expect(harness.refreshing, isFalse);
      expect(harness.refresh.children.single, scroll.id);
    },
  );

  test('native fast completion still corrects observed indicator', () async {
    final controller = RefreshController();
    final harness = _Harness(
      RefreshIndicator(
        controller: controller,
        onRefresh: () async {},

        child: _scroll,
      ),
    );
    final original = harness.snapshot;
    final id = harness.refresh.id;
    harness.activate(id);
    await controller.refresh();
    final observed = harness.root.captureNativeObservations(original);
    expect(
      observed.snapshot[id]!.properties['refreshing'],
      const NativeValue.bool(true),
    );
    harness.flush();
    expect(harness.refreshing, isFalse);
    observed.acknowledge();
  });

  test(
    'failed and superseded operations leave the current attachment usable',
    () async {
      final controller = RefreshController();
      final retiredWork = Completer<void>();
      final replacementWork = Completer<void>();
      final harness = _Harness(
        RefreshIndicator(
          controller: controller,
          onRefresh: () => retiredWork.future,

          child: _scroll,
        ),
      );
      final retired = controller.refresh();
      final previous = harness.refresh.id;
      final failure = StateError('refresh failed');
      final reported = expectLater(retired, throwsA(same(failure)));
      harness.update(
        RefreshIndicator(
          controller: controller,
          onRefresh: () => replacementWork.future,

          child: const SingleChildScrollView(
            key: ValueKey('replacement'),
            primary: false,
          ),
        ),
      );
      expect(harness.refresh.id, isNot(previous));
      expect(harness.refreshing, isFalse);

      final current = controller.refresh();
      retiredWork.completeError(failure);
      await reported;
      harness.flush();
      expect(harness.refreshing, isTrue);

      harness.update(const SizedBox());
      expect(controller.isAttached, isFalse);
      expect(controller.refresh, throwsStateError);
      replacementWork.complete();
      await current;
      harness.flush();
    },
  );

  test(
    'failed native callbacks are reported once and the spinner ends',
    () async {
      final controller = RefreshController();
      final failure = StateError('native refresh failed');
      final errors = <Object>[];
      setFrameworkErrorObserver((details) => errors.add(details.exception));
      addTearDown(() => setFrameworkErrorObserver(null));
      final harness = _Harness(
        RefreshIndicator(
          controller: controller,
          onRefresh: () => throw failure,

          child: ListView(
            primary: false,
            itemExtent: 40,
            children: const [SizedBox()],
          ),
        ),
      );
      harness.activate(harness.refresh.id);
      await expectLater(controller.refresh(), throwsA(same(failure)));
      harness.flush();
      expect(errors, [failure]);
      expect(harness.refreshing, isFalse);
    },
  );
}

class _Harness {
  _Harness(Widget child) {
    root = _configuration(child).createElement()
      ..assignScheduler(_builds)
      ..mount(null, null);
    _layout.rootNode = root.layoutNode;
    _layout.stageRootConstraints(
      const BoxConstraints.tightFor(width: 300, height: 200),
    );
    flush();
    addTearDown(() {
      root.deactivate();
      root.unmount();
    });
  }

  late final NativeControlRootElement root;
  late NativeTreeSnapshot snapshot;
  final _builds = ProductionDirtyQueue();
  final _layout = LayoutOwner();

  NativeNode get refresh => snapshot.nodes.values.singleWhere(
    (node) => node.viewType == const NativeViewType('NativeRefreshIndicator'),
  );

  bool get refreshing =>
      refresh.properties['refreshing'] == const NativeValue.bool(true);

  NativeControlRoot _configuration(Widget child) =>
      NativeControlRoot(refreshIndicatorVersion: 1, child: child);

  void activate(NativeNodeId id) => root.dispatchEvent(
    NativeEventDescriptor(nodeId: id, eventType: 'refreshRequested'),
  );

  void update(Widget child) {
    root.update(_configuration(child));
    flush();
  }

  void flush() {
    _builds.flush();
    _layout.flushLayout();
    snapshot = root.materialise(root);
  }
}
