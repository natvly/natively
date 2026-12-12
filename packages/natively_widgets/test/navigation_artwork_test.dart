import 'dart:convert';
import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart'
    show Brightness, Color, ValueKey;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _BarMeasurement extends FakeIntrinsicMeasurementService {
  @override
  double measureNavigationBar({
    required double width,
    required double maxHeight,
    required String configuration,
  }) => 56;
}

const _stockIcon = Icon.adaptive(
  material: Icons.home,
  sfSymbol: SFSymbols.house,
);
const _red = Color(0xffff0000);
const _green = Color(0xff00ff00);

class _Artwork extends StatefulWidget {
  const _Artwork({required this.color, required this.mounts});

  final Color color;
  final List<State<_Artwork>> mounts;

  @override
  State<_Artwork> createState() => _ArtworkState();
}

class _ArtworkState extends State<_Artwork> {
  @override
  void initState() {
    super.initState();
    widget.mounts.add(this);
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(decoration: BoxDecoration(color: widget.color));
  }
}

class _ThemedArtwork extends StatelessWidget {
  const _ThemedArtwork();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(decoration: BoxDecoration(color: dark ? _green : _red));
  }
}

class _Scaffold extends StatelessWidget {
  const _Scaffold({
    required this.selectedIndex,
    required this.icon,
    this.selectedIcon,
    this.shell,
    this.onDestinationSelected,
    this.fallback = false,
  });

  final int selectedIndex;
  final Widget icon;
  final Widget? selectedIcon;
  final NavigationShell? shell;
  final void Function(int)? onDestinationSelected;
  final bool fallback;

  @override
  Widget build(BuildContext context) {
    final backed =
        !fallback || NavigationBar.supportsComposedDestinationIcons(context);
    return Scaffold(
      body: shell ?? const SizedBox.expand(),

      bottomNavigationBar: NavigationBar(
        selectedIndex: shell?.currentIndex ?? selectedIndex,
        onDestinationSelected: onDestinationSelected,

        destinations: [
          NavigationDestination(
            icon: backed ? icon : _stockIcon,
            selectedIcon: backed ? selectedIcon : null,
            label: 'Artwork',
          ),

          const NavigationDestination(icon: _stockIcon, label: 'Saved'),
        ],
      ),
    );
  }
}

class _Paired extends StatelessWidget {
  const _Paired({required this.icon});

  final Widget icon;

  @override
  Widget build(BuildContext context) {
    return NavigationShell.builder(
      branches: const [
        NavigationBranch(key: ValueKey('art'), body: SizedBox()),

        NavigationBranch(key: ValueKey('saved'), body: SizedBox()),
      ],

      builder: (_, shell) {
        return _Scaffold(selectedIndex: 0, icon: icon, shell: shell);
      },
    );
  }
}

NativeControlRoot _app(Widget child) {
  return NativeControlRoot(measurementService: _BarMeasurement(), child: child);
}

class _Mounted {
  _Mounted(Widget configuration, {required int platform, int capability = 1})
    : root = _app(configuration).createElement() {
    root.assignScheduler(scheduler);
    root.updateMeasurementContext(
      ConfiguredButtonMeasurementContext(
        platform: platform,
        mappingVersion: 9,
        metricContextSerial: 1,
        density: 2,
        locale: 'en',
        resourceIdentity: 'test',
        nativeThemeVersion: 1,
        navigationBarOptionsVersion: 5,
        navigationArtworkVersion: capability,
      ),
    );
    root.mount(null, null);
    root.layoutNode.attach(layout);
  }

  final NativeControlRootElement root;
  final layout = LayoutOwner();
  final scheduler = DeterministicScheduler();

  NativeTreeSnapshot snapshot() {
    scheduler.flush();
    root.layoutNode.layout(
      const BoxConstraints.tightFor(width: 320, height: 640),
    );
    layout.flushLayout();
    return root.materialise(root);
  }

  void dispose() {
    root.deactivate();
    root.unmount();
  }
}

NativeNode _bar(NativeTreeSnapshot snapshot, {bool paired = false}) =>
    snapshot.nodes.values.singleWhere(
      (node) =>
          node.viewType.value == (paired ? 'NavigationShell' : 'NavigationBar'),
    );

NativeNode _artwork(NativeTreeSnapshot snapshot, NativeNode bar) {
  final wire = bar.properties['navigationArtwork']! as NativeStringValue;
  final decoded = jsonDecode(wire.value) as List;
  expect(decoded.first, 1);
  final entries = (decoded.last as List).cast<List<Object?>>();
  expect(entries.single.first, 0);
  return snapshot[NativeNodeId(entries.single.last as int)]!;
}

void main() {
  test('standalone iOS artwork follows the native ordinary tab intent', () {
    final mounts = <State<_Artwork>>[];
    final intents = <int>[];
    final app = _Mounted(
      _Scaffold(
        selectedIndex: 1,
        icon: _Artwork(color: _red, mounts: mounts),
        selectedIcon: _Artwork(color: _green, mounts: mounts),
        onDestinationSelected: intents.add,
      ),
      platform: 1,
    );
    addTearDown(app.dispose);

    final initial = app.snapshot();
    final bar = _bar(initial);
    final source = _artwork(initial, bar);
    expect(source.parentId, isNull);
    expect(source.dartFrame!.size, const Size(24, 24));
    expect(source.properties['navigationArtwork'], const NativeBoolValue(true));
    expect(
      initial[source.children.single]!.properties['backgroundColor'],
      NativeColorValue(_red.value),
    );

    app.root.dispatchEvent(
      NativeEventDescriptor(nodeId: bar.id, eventType: 'tabIntent'),
      Uint8List.fromList([0]),
    );

    final selected = app.snapshot();
    final updated = _artwork(selected, _bar(selected));
    expect(intents, [0]);
    expect(updated.id, source.id);
    expect(mounts, hasLength(1));
    expect(
      selected[updated.children.single]!.properties['backgroundColor'],
      NativeColorValue(_green.value),
    );

    app.root.update(_app(const _Scaffold(selectedIndex: 0, icon: _stockIcon)));
    final cleared = app.snapshot();
    expect(_bar(cleared).id, bar.id);
    expect(_bar(cleared).properties['navigationArtwork'], isNull);
    expect(cleared[source.id], isNull);
  });

  test(
    'paired artwork is detached from the pane and uses the Material offer',
    () {
      const graphics = DecoratedBox(decoration: BoxDecoration(color: _red));
      final app = _Mounted(
        const NavigationBarTheme(
          data: NavigationBarThemeData(
            android: AndroidNavigationBarAppearance(iconSize: 30),
          ),

          child: _Paired(icon: graphics),
        ),
        platform: 2,
      );
      addTearDown(app.dispose);

      final snapshot = app.snapshot();
      final bar = _bar(snapshot, paired: true);
      final source = _artwork(snapshot, bar);
      expect(source.dartFrame!.size, const Size(30, 30));
      expect(bar.children, isEmpty);
      final descriptor =
          bar.properties['navigationShell']! as NativeStringValue;
      final panes = (jsonDecode(descriptor.value) as List)[1] as List;
      expect(
        panes.cast<List<Object?>>().map((pane) => pane.first),
        isNot(contains(source.id.value)),
      );
    },
  );

  test(
    'missing and unknown capability let the app choose an adaptive icon',
    () {
      for (final version in [0, 2]) {
        final app = _Mounted(
          const _Scaffold(selectedIndex: 0, icon: SizedBox(), fallback: true),
          platform: 2,
          capability: version,
        );
        try {
          expect(_bar(app.snapshot()).properties['navigationArtwork'], isNull);
        } finally {
          app.dispose();
        }
      }
    },
  );

  test('a disabled editor reports the destination and artwork slot', () {
    expect(
      () => _Mounted(
        const _Scaffold(
          selectedIndex: 0,
          icon: _stockIcon,
          selectedIcon: TextField(enabled: false, canRequestFocus: false),
        ),
        platform: 2,
      ),
      throwsA(
        isA<UnsupportedError>().having(
          (error) => error.message,
          'diagnostic',
          contains(
            'NavigationDestination "Artwork" selectedIcon must be passive',
          ),
        ),
      ),
    );
  });
  test('theme dependencies update the composition on its retained source', () {
    const placement = _Scaffold(selectedIndex: 0, icon: _ThemedArtwork());
    final app = _Mounted(
      const Theme(
        data: ThemeData(brightness: Brightness.light),
        child: placement,
      ),
      platform: 2,
    );
    addTearDown(app.dispose);

    final initial = app.snapshot();
    final first = _artwork(initial, _bar(initial));
    expect(
      initial[first.children.single]!.properties['backgroundColor'],
      NativeColorValue(_red.value),
    );

    app.root.update(
      _app(
        const Theme(
          data: ThemeData(brightness: Brightness.dark),
          child: placement,
        ),
      ),
    );
    final updated = app.snapshot();
    final second = _artwork(updated, _bar(updated));
    expect(second.id, first.id);
    expect(
      updated[second.children.single]!.properties['backgroundColor'],
      NativeColorValue(_green.value),
    );
  });
}
