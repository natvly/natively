import 'dart:async';
import 'dart:convert';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _Consumer implements MutationConsumer {
  final mutations = <NativeMutation>[];

  @override
  void consume(MutationBatch batch) => mutations.addAll(batch.mutations);
}

class _Opener extends StatelessWidget {
  const _Opener(this.capture);

  final void Function(BuildContext) capture;

  @override
  Widget build(BuildContext context) {
    capture(context);
    return const SizedBox.shrink();
  }
}

ThemeData _theme(int primary) => ThemeData(
  brightness: Brightness.light,
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xff123d65),
  ).copyWith(primary: Color(primary)),
);

void main() {
  const first = AlertDialogAction<void>(child: Text('First'));
  const second = AlertDialogAction<void>(child: Text('Second'));
  const third = AlertDialogAction<void>(child: Text('Third'));
  const cancel = AlertDialogAction<void>(style: .cancel, child: Text('Stop'));
  const explicit = AlertDialogAction<void>(
    androidButton: .positive,
    child: Text('First'),
  );

  for (final (description, version, local, actions, slots) in [
    (
      'inherits and updates the root theme on the detached stock root',
      3,
      false,
      const <AlertDialogAction<void>>[],
      const <int>[],
    ),
    (
      'projects the captured nearest local theme',
      3,
      true,
      [first, second],
      [2, 1],
    ),
    (
      'omits the paint property on a capability 2 host',
      2,
      false,
      [first, second, third],
      [3, 2, 1],
    ),
    ('version five native binding', 5, false, [first], [1]),
    ('version four updates a live action', 4, false, [first], [1]),
    ('single positive on legacy host', 1, false, [first], [1]),
    ('explicit positive wins', 3, false, [explicit, second], [1, 2]),
    ('cancel wins regardless of index', 3, false, [first, cancel], [1, 2]),
    (
      'neutral uses remaining slot',
      3,
      false,
      [explicit, second, cancel],
      [1, 3, 2],
    ),
  ]) {
    test(description, () async {
      const rootPrimary = 0xff184249;
      const localPrimary = 0xff762543;
      const newerPrimary = 0xff23529c;

      final theme = ValueNotifier(_theme(rootPrimary));
      late BuildContext opener;
      final leaf = _Opener((context) => opener = context);
      final app = NativeControlRoot(
        stockDialogVersion: version,
        navigationSessionEpoch: 8,

        child: MediaQuery(
          data: const MediaQueryData(size: Size(400, 800)),

          child: ValueListenableBuilder<ThemeData>(
            valueListenable: theme,

            builder: (_, data, child) => Theme(data: data, child: child!),

            child: Navigator(
              onGenerateInitialRoutes: (_, _) => [
                NativePageRoute<void>(
                  builder: (_) => local
                      ? Theme(data: _theme(localPrimary), child: leaf)
                      : leaf,
                ),
              ],
            ),
          ),
        ),
      );
      final root = app.createElement()
        ..updateMeasurementContext(
          const ConfiguredButtonMeasurementContext(
            platform: 2,
            mappingVersion: 1,
            metricContextSerial: 1,
            density: 2,
            locale: 'en',
            resourceIdentity: 'alert-palette',
            nativeThemeVersion: 1,
          ),
        );
      final layout = LayoutOwner();
      final consumer = _Consumer();
      final engine = NativelyEngine(layoutOwner: layout, consumer: consumer)
        ..rootElement = root
        ..materializer = DelegateNativeTreeMaterializer(
          root.materialise,
          hasPendingNativeChanges: () => root.hasPendingNativeChanges,
          materialiseIncrementalCallback: (_, previous) {
            final snapshot = root.materialiseIncremental(previous);
            return NativeMaterializationResult(
              snapshot: snapshot,
              changeSet: root.changeSet,
              additionalMutations: root.stagePendingMutations(),
              onCommitSuccess: () =>
                  root.acknowledgePendingMutations(snapshot: snapshot),
              onCommitFailure: root.rollbackPendingMutations,
            );
          },
        );
      root.mount(null, null);
      root.layoutNode.attach(layout);
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      addTearDown(() {
        root.deactivate();
        root.unmount();
        theme.dispose();
      });

      Future<void> flush() async {
        await Future<void>.delayed(Duration.zero);
        engine.flush();
      }

      NativeNavigationCommand preparation() => consumer.mutations
          .whereType<NavigationMutation>()
          .lastWhere(
            (mutation) =>
                mutation.command.action == NativeNavigationAction.prepare,
          )
          .command;

      engine.flush();
      root.didMountNativeContentRoot();
      await flush();

      final initial = preparation();
      final initialPage = initial.edits.last.incoming!;
      final event = NativeEventDescriptor(
        nodeId: NativeNodeId(initial.identity.navigatorId),
        eventType: 'navigation',
      );
      root.dispatchEvent(
        event,
        NativeNavigationEvent.metrics(
          initial.identity,
          initialPage.presentationId,
          1,
          _environment,
        ),
      );
      await flush();
      root.dispatchEvent(event, NativeNavigationEvent.began(initial.identity));
      root.dispatchEvent(
        event,
        NativeNavigationEvent.settled(
          initial.identity,
          NavigationOutcome.committed,
          1,
          0,
          [initialPage],
        ),
      );
      engine.flush();
      root.dispatchEvent(
        event,
        NativeNavigationEvent.released(initial.identity, []),
      );
      engine.flush();
      consumer.mutations.clear();

      expect(AlertDialog.isSupported(opener), isTrue);
      expect(
        AlertDialog.isSupported(opener, requireActionless: true),
        version >= 2,
      );
      expect(AlertDialog.isSupported(opener, requireTheme: true), version >= 3);

      expect(
        AlertDialog.isSupported(opener, requireNativeInput: true),
        version >= 4,
      );
      expect(
        AlertDialog.isSupported(opener, requireAndroidOptions: true),
        version >= 4,
      );
      expect(
        AlertDialog.isSupported(opener, requireAndroidBinding: true),
        version >= 5,
      );
      final controller = version == 4 ? AlertDialogController() : null;
      unawaited(
        showDialog<void>(
          context: opener,
          builder: (_) => AlertDialog<void>(
            controller: controller,
            android: version == 5
                ? const AndroidAlertDialogOptions(binding: 'keys')
                : null,
            content: const Text('Theme'),
            actions: actions,
          ),
        ),
      );
      await flush();
      final pending = preparation();
      final alert = pending.edits.last.incoming!;
      if (version == 5) {
        expect(
          alert.kind.stockDialog!.configuration,
          contains('"binding":"keys"'),
        );
      }
      final nativeActions = alert.kind.stockDialog!.actions;
      expect(nativeActions.map((a) => a.androidButton), slots);
      expect(
        nativeActions.map((a) => a.label),
        actions.map((a) => a.child.data),
      );
      final rootId = NativeNodeId(alert.rootNodeId);
      List<SetPropertyMutation> paint() => consumer.mutations
          .whereType<SetPropertyMutation>()
          .where(
            (mutation) =>
                mutation.id == rootId && mutation.name == 'nativeTheme',
          )
          .toList();

      int primary(SetPropertyMutation mutation) {
        final encoded = (mutation.value as NativeStringValue).value;
        final payload = jsonDecode(encoded) as List<Object?>;
        return (payload[3] as Map<String, Object?>)['primary']! as int;
      }

      if (version >= 3) {
        final initialPaint = paint().single;
        expect(primary(initialPaint), local ? localPrimary : rootPrimary);
        expect(
          consumer.mutations.indexOf(initialPaint),
          lessThan(
            consumer.mutations.indexWhere(
              (mutation) =>
                  mutation is NavigationMutation && mutation.command == pending,
            ),
          ),
        );
      } else {
        expect(paint(), isEmpty);
      }

      root.dispatchEvent(event, NativeNavigationEvent.began(pending.identity));
      root.dispatchEvent(
        event,
        NativeNavigationEvent.settled(
          pending.identity,
          NavigationOutcome.committed,
          2,
          0,
          [initialPage, alert],
        ),
      );
      engine.flush();
      root.dispatchEvent(
        event,
        NativeNavigationEvent.released(pending.identity, []),
      );
      engine.flush();

      consumer.mutations.clear();
      if (controller != null) {
        expect(controller.isAttached, isTrue);
        expect(() => controller.updateText(title: 'Missing'), throwsStateError);
        expect(() => controller.setActionEnabled(2, false), throwsRangeError);
        controller.updateText(content: 'Changed');
        controller.setActionEnabled(0, false);
        await flush();
        final change = consumer.mutations
            .whereType<SetPropertyMutation>()
            .singleWhere((m) => m.name == 'stockDialogUpdate');
        expect(change.id, rootId);
        expect(jsonDecode((change.value as NativeStringValue).value), {
          'message': 'Changed',
          'enabled': {'0': false},
        });
        expect(consumer.mutations.whereType<NavigationMutation>(), isEmpty);
        consumer.mutations.clear();
      }
      theme.value = _theme(newerPrimary);
      await flush();
      if (version >= 3 && !local) {
        expect(primary(paint().single), newerPrimary);
      } else {
        expect(paint(), isEmpty);
      }
      expect(consumer.mutations.whereType<NavigationMutation>(), isEmpty);

      consumer.mutations.clear();
      theme.value = const ThemeData(brightness: Brightness.light);
      await flush();
      if (version >= 3 && !local) {
        expect(paint().single.value, const NativeValue.nullValue());
      } else {
        expect(paint(), isEmpty);
      }
    });
  }
}

const _environment = NativeEnvironmentSnapshot(
  logicalWidth: 400,
  logicalHeight: 800,
  devicePixelRatio: 2,
  paddingLeft: 0,
  paddingTop: 0,
  paddingRight: 0,
  paddingBottom: 0,
  viewPaddingLeft: 0,
  viewPaddingTop: 0,
  viewPaddingRight: 0,
  viewPaddingBottom: 0,
  viewInsetsLeft: 0,
  viewInsetsTop: 0,
  viewInsetsRight: 0,
  viewInsetsBottom: 0,
  orientation: 1,
  textDirection: 1,
);
