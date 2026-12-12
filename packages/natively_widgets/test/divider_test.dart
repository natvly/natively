import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  test('defaults reserve 16 and paint the Material 3 outline variant', () {
    final fixture = _Fixture(const Divider());
    final line = fixture.line;

    expect(fixture.size, const Size(100, 16));
    expect(line.frame, const Rect.fromLTWH(0, 7.5, 100, 1));
    expect(
      line.properties['backgroundColor'],
      const NativeColorValue(0xffcac4d0),
    );

    fixture.update(
      const Theme(
        data: ThemeData(brightness: Brightness.dark),

        child: Divider(),
      ),
    );
    expect(
      fixture.line.properties['backgroundColor'],
      const NativeColorValue(0xff49454f),
    );
  });

  test('horizontal logical indents reverse with ambient direction', () {
    const line = Divider(
      height: 18,
      thickness: 4,
      indent: 12,
      endIndent: 28,
      radius: BorderRadius.all(Radius.circular(2)),
      color: Color(0xff315ddb),
    );
    final fixture = _Fixture(line);
    expect(fixture.line.frame, const Rect.fromLTWH(12, 7, 60, 4));
    expect(
      fixture.line.properties['borderRadius'],
      const NativeValue.double(2),
    );

    fixture.update(line, direction: TextDirection.rtl);
    expect(fixture.line.frame, const Rect.fromLTWH(28, 7, 60, 4));
  });

  test('vertical indents use top and bottom even in RTL', () {
    final fixture = _Fixture(
      const VerticalDivider(width: 18, thickness: 4, indent: 12, endIndent: 28),
      direction: TextDirection.rtl,
    );
    expect(fixture.size, const Size(18, 100));
    expect(fixture.line.frame, const Rect.fromLTWH(7, 12, 4, 60));
  });

  for (final ratio in [1.0, 1.5, 3.0]) {
    test('a zero thickness uses one physical pixel at density $ratio', () {
      final horizontal = _Fixture(const Divider(thickness: 0), ratio: ratio);
      final vertical = _Fixture(
        const VerticalDivider(thickness: 0),
        ratio: ratio,
      );
      expect(horizontal.size, const Size(100, 16));
      expect(horizontal.line.frame.height * ratio, closeTo(1, 1e-9));
      expect(vertical.size, const Size(16, 100));
      expect(vertical.line.frame.width * ratio, closeTo(1, 1e-9));
    });
  }

  test(
    'the exact Rule replacement reserves and paints a full logical pixel',
    () {
      final fixture = _Fixture(
        const Divider(
          height: 1,
          thickness: 1,
          indent: 0,
          endIndent: 0,
          color: Color(0xff353535),
        ),
      );
      expect(fixture.size, const Size(100, 1));
      expect(fixture.line.frame, const Rect.fromLTWH(0, 0, 100, 1));
      expect(
        fixture.line.properties['backgroundColor'],
        const NativeColorValue(0xff353535),
      );
    },
  );

  test(
    'the parent bounds the line, including collapsed and unbounded axes',
    () {
      final clipped = _Fixture(
        const Divider(height: 3, thickness: 9, indent: 80, endIndent: 80),
      );
      expect(clipped.size, const Size(100, 3));
      expect(clipped.line.frame.width, 0);
      expect(clipped.line.frame.height, 3);

      final collapsed = _Fixture(const Divider(height: 0, thickness: 0));
      expect(collapsed.size, const Size(100, 0));
      expect(collapsed.line.frame.height, 0);

      final unbounded = _Fixture(
        const VerticalDivider(),
        constraints: const BoxConstraints(),
      );
      expect(unbounded.size, const Size(16, 0));
    },
  );

  test(
    'mounted dividers respond to theme changes and keep local precedence',
    () {
      const local = DividerThemeData(color: Color(0xff225544), thickness: 3);
      const outer = DividerThemeData(color: Color(0xff00ff00));
      const global = DividerThemeData(
        color: Color(0xff315ddb),
        space: 19,
        thickness: 5,
      );
      const override = Color(0xff242424);

      const panel = Column(
        children: [
          Divider(),

          DividerTheme(
            data: outer,

            child: DividerTheme(data: local, child: Divider()),
          ),

          Divider(height: 9, thickness: 1, color: override),
        ],
      );

      const initial = ThemeData(
        brightness: Brightness.light,
        dividerTheme: global,
      );
      final updated = initial.copyWith(
        dividerTheme: global.copyWith(
          color: const Color(0xffe05526),
          space: 26,
          thickness: 6,
        ),
      );
      final fixture = _Fixture(const Theme(data: initial, child: panel));
      final before = fixture.lines;

      expect(before.map((node) => node.frame.height), [5, 3, 1]);
      expect(before[1].frame.top, 19 + (16 - 3) / 2);

      fixture.update(Theme(data: updated, child: panel));
      final after = fixture.lines;

      expect(after.map((node) => node.id), before.map((node) => node.id));
      expect(after.map((node) => node.frame.height), [6, 3, 1]);
      expect(after[1].frame.top, 26 + (16 - 3) / 2);
      expect(after.map((node) => node.properties['backgroundColor']), const [
        NativeColorValue(0xffe05526),
        NativeColorValue(0xff225544),
        NativeColorValue(0xff242424),
      ]);
      expect(initial, isNot(updated));
      expect(initial.copyWith().hashCode, initial.hashCode);
      expect(updated.copyWith(dividerTheme: global), initial);
    },
  );

  test('theme interpolation matches the pinned nullable value semantics', () {
    const a = DividerThemeData(indent: 4, thickness: 2);
    const b = DividerThemeData(
      color: Color(0xff204060),
      space: 12,
      thickness: 6,
      endIndent: 8,
      radius: BorderRadius.all(Radius.circular(4)),
    );
    const expected = DividerThemeData(
      color: Color.fromRGBO(32, 64, 96, 0.5),
      space: 6,
      thickness: 4,
      indent: 2,
      endIndent: 4,
      radius: BorderRadius.all(Radius.circular(2)),
    );
    final sampled = DividerThemeData.lerp(a, b, 0.5);
    expect(sampled.color!.toARGB32(), 0x80204060);
    expect(sampled, expected);
    expect(sampled.copyWith().hashCode, expected.hashCode);
    expect(DividerThemeData.lerp(null, null, 0.5), const DividerThemeData());
  });

  test(
    'createBorderSide resolves theme values, semantic color and explicit values',
    () {
      const scheme = ColorScheme(
        brightness: Brightness.light,
        primary: Color(0xff010203),
        secondary: Color(0xff010203),
        surface: Color(0xffffffff),
        onPrimary: Color(0xffffffff),
        onSecondary: Color(0xffffffff),
        onSurface: Color(0xff000000),
        error: Color(0xff000000),
        onError: Color(0xffffffff),
        outlineVariant: Color(0xff18191a),
      );
      final sides = <BorderSide>[];
      _Fixture(
        Theme(
          data: const ThemeData(
            brightness: Brightness.light,
            colorScheme: scheme,
            dividerTheme: DividerThemeData(thickness: 3),
          ),

          child: _SideProbe(sides),
        ),
      );
      expect(sides.first, const BorderSide(width: 3, color: Color(0xff18191a)));
      expect(sides.last, const BorderSide(width: 2, color: Color(0xff345678)));
      expect(Divider.createBorderSide(null), const BorderSide(width: 0));
    },
  );
}

class _SideProbe extends StatelessWidget {
  const _SideProbe(this.results);

  final List<BorderSide> results;

  @override
  Widget build(BuildContext context) {
    results.add(Divider.createBorderSide(context));
    results.add(
      Divider.createBorderSide(
        context,
        width: 2,
        color: const Color(0xff345678),
      ),
    );
    return const SizedBox.shrink();
  }
}

class _Fixture {
  _Fixture(
    Widget child, {
    this.constraints = const BoxConstraints(maxWidth: 100, maxHeight: 100),
    this.ratio = 3,
    TextDirection direction = TextDirection.ltr,
  }) {
    root = _configuration(child, direction).createElement()
      ..assignScheduler(scheduler)
      ..mount(null, null);
    root.layoutNode.attach(owner);
    addTearDown(() {
      root.deactivate();
      root.unmount();
    });
    _project();
  }

  final BoxConstraints constraints;
  final double ratio;
  final owner = LayoutOwner();
  final scheduler = DeterministicScheduler();

  late final NativeControlRootElement root;
  late NativeTreeSnapshot _snapshot;

  Size get size => root.layoutNode.size;
  NativeNode get line => lines.single;
  List<NativeNode> get lines =>
      _snapshot.nodes.values
          .where((node) => node.properties.containsKey('backgroundColor'))
          .toList()
        ..sort((a, b) => a.frame.top.compareTo(b.frame.top));

  void update(Widget child, {TextDirection direction = TextDirection.ltr}) {
    root.update(_configuration(child, direction));
    _project();
  }

  void _project() {
    scheduler.flush();
    root.layoutNode.layout(constraints);
    owner.flushLayout();
    _snapshot = root.materialise(root);
  }

  NativeControlRoot _configuration(Widget child, TextDirection direction) {
    return NativeControlRoot(
      child: Directionality(
        textDirection: direction,

        child: MediaQuery(
          data: MediaQueryData(devicePixelRatio: ratio),

          child: child,
        ),
      ),
    );
  }
}
