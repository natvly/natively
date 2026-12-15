// ADR-0038: explicit adaptive icons (Material on Android, SF Symbols on iOS).
//
// Expected values are the platform contract written out by hand: SF Symbols
// names, resource kinds and directions, not values computed by the code under
// test.

import 'dart:convert';
import 'dart:io';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart' hide VoidCallback;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

ConfiguredButtonMeasurementContext _context(
  int platform, {
  int mapping = 4,
  String version = '27.0',
}) => ConfiguredButtonMeasurementContext(
  nativeButtonTypographyVersion: 1,
  nativeButtonIconMetricsVersion: 1,
  platform: platform,
  mappingVersion: mapping,
  metricContextSerial: 7,
  density: 2,
  locale: 'en',
  resourceIdentity: 'UIKit/版本 任意文字/cache-only',
  osMajorVersion: int.parse(version.split('.').first),
  osMinorVersion: int.parse(version.split('.')[1]),
  osPatchVersion: version.split('.').length > 2
      ? int.parse(version.split('.')[2])
      : 0,
);

final _ios = _context(1, mapping: 5);
final _android = _context(2, mapping: 3);

class _Measurement extends IntrinsicMeasurementService {
  final requests = <ConfiguredButtonMeasurementRequest>[];
  final symbols = <SystemSymbolMeasurementRequest>[];
  Map<String, dynamic>? recordedSymbol;
  Size buttonSize = const Size(44, 44);

  @override
  List<MeasurementResult> measureSymbolBatch(
    List<SystemSymbolMeasurementRequest> requests,
  ) {
    symbols.addAll(requests);
    return requests
        .map(
          (request) => MeasurementResult(
            size: recordedSymbol == null
                ? Size(22 * request.pointSize / 24, 27 * request.pointSize / 24)
                : Size(
                    recordedSymbol!['naturalWidth'] as double,
                    recordedSymbol!['naturalHeight'] as double,
                  ),
          ),
        )
        .toList();
  }

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      const MeasurementResult(size: Size(50, 20));

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList();

  @override
  MeasurementResult measureButton(ConfiguredButtonMeasurementRequest request) {
    requests.add(request);
    return MeasurementResult(size: buttonSize);
  }
}

class _Transport implements MutationConsumer {
  @override
  void consume(MutationBatch batch) {}
}

class _Fixture {
  _Fixture(
    Widget child,
    ConfiguredButtonMeasurementContext? context, {
    Map<String, dynamic>? recordedSymbol,
    Size buttonSize = const Size(44, 44),
  }) {
    service.buttonSize = buttonSize;
    service.recordedSymbol = recordedSymbol;
    engine = NativelyEngine(layoutOwner: owner, consumer: _Transport());
    root =
        NativeControlRoot(
            measurementService: service,
            child: child,
          ).createElement()
          ..assignScheduler(engine.dirtyQueue)
          ..updateMeasurementContext(context)
          ..mount(null, null);
    engine.rootElement = root;
    engine.materializer = DelegateNativeTreeMaterializer(
      root.materialise,
      materialiseIncrementalCallback: (_, previous) {
        final next = root.materialiseIncremental(previous);
        return NativeMaterializationResult(
          snapshot: next,
          changeSet: root.changeSet,
        );
      },
    );
    owner.rootNode = root.layoutNode;
    owner.stageRootConstraints(
      const BoxConstraints(maxWidth: 240, maxHeight: 120),
    );
    engine.flush();
  }

  final owner = LayoutOwner();
  final service = _Measurement();
  late final NativelyEngine engine;
  late final NativeControlRootElement root;

  Iterable<NativeNode> nodes(String type) => engine
      .committedSnapshot
      .nodes
      .values
      .where((node) => node.viewType.value == type);

  void update(Widget child) {
    root.update(NativeControlRoot(measurementService: service, child: child));
    engine.flush();
  }

  void dispose() {
    owner.rootNode = null;
    root.deactivate();
    root.unmount();
  }
}

String? _string(NativeNode node, String name) {
  final value = node.properties[name];
  return value is NativeStringValue ? value.value : null;
}

int? _int(NativeNode node, String name) {
  final value = node.properties[name];
  return value is NativeIntValue ? value.value : null;
}

const _save = Icon.adaptive(
  material: Icons.save,
  sfSymbol: SFSymbols.squareAndArrowDown,
);

class _NativeDirectionSample extends StatelessWidget {
  const _NativeDirectionSample({
    required this.symbol,
    required this.direction,
    required this.consumer,
    this.explicit,
  });

  final SFSymbol symbol;
  final TextDirection direction;
  final int consumer;
  final TextDirection? explicit;

  @override
  Widget build(BuildContext context) {
    final icon = Icon.adaptive(
      material: Icons.check,
      sfSymbol: symbol,
      textDirection: explicit,
    );

    return Directionality(
      textDirection: direction,
      child: Center(
        child: switch (consumer) {
          0 => icon,
          1 => IconButton(icon: icon, onPressed: () {}),
          _ => AppBar(
            actions: [IconButton(icon: icon, onPressed: () {})],
          ),
        },
      ),
    );
  }
}

Widget _directional(TextDirection ambient, {TextDirection? explicit}) =>
    Directionality(
      textDirection: ambient,
      child: Center(
        child: SizedBox(
          width: 32,
          height: 32,
          child: Icon.adaptive(
            material: Icons.arrow_back,
            sfSymbol: SFSymbols.arrowBackward,
            textDirection: explicit,
          ),
        ),
      ),
    );

class _PlatformStyleButton extends StatelessWidget {
  const _PlatformStyleButton({
    this.ios,
    this.symbolSize,
    this.symbolWeight,
    this.color,
  });

  final IOSButtonStyle? ios;
  final double? symbolSize;
  final FontWeight? symbolWeight;
  final Color? color;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: IconButtonTheme(
      data: IconButtonThemeData(style: IconButton.styleFrom(iconSize: 33)),
      child: IconButton(
        onPressed: () {},
        ios: ios,
        style: IconButton.styleFrom(
          iconSize: 24,
          padding: const EdgeInsets.all(12),
        ),
        icon: Icon.adaptive(
          material: Icons.add,
          sfSymbol: SFSymbols.plus,
          size: symbolSize,
          fontWeight: symbolWeight,
          color: color,
        ),
      ),
    ),
  );
}

class _SplitButtonTheme extends StatelessWidget {
  const _SplitButtonTheme(this.brightness, this.padding, {this.localAndroid});

  final Brightness brightness;
  final double padding;
  final ButtonStyle? localAndroid;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData(
        brightness: brightness,
        textButtonTheme: TextButtonThemeData(
          ios: const IOSButtonStyle(controlSize: IOSControlSize.small),
          android: TextButton.styleFrom(padding: EdgeInsets.all(padding)),
        ),
      ),

      child: Directionality(
        textDirection: TextDirection.ltr,

        child: TextButton(
          android: localAndroid,
          style: TextButton.styleFrom(padding: const EdgeInsets.all(51)),
          onPressed: () {},

          child: const Text('Edit'),
        ),
      ),
    );
  }
}

void main() {
  test('local Android style overrides the component and clears back to it', () {
    final fixture = _Fixture(
      const _SplitButtonTheme(Brightness.light, 12),
      _android,
    );
    addTearDown(fixture.dispose);
    final first = fixture.nodes('TextButton').single;
    fixture.update(
      _SplitButtonTheme(
        Brightness.light,
        12,
        localAndroid: TextButton.styleFrom(padding: const EdgeInsets.all(21)),
      ),
    );
    expect(fixture.service.requests.last.padding, const EdgeInsets.all(21));
    fixture.update(const _SplitButtonTheme(Brightness.light, 12));
    expect(fixture.service.requests.last.padding, const EdgeInsets.all(12));
    expect(fixture.nodes('TextButton').single.id, first.id);
  });

  test('platform theme updates isolate UIKit size and native insets', () {
    for (final platform in [1, 2]) {
      final fixture = _Fixture(
        const _SplitButtonTheme(Brightness.light, 8),
        platform == 1 ? _context(1, mapping: 9) : _android,
      );
      addTearDown(fixture.dispose);
      final first = fixture.nodes('TextButton').single;
      for (final appearance in Brightness.values) {
        for (final padding in [8.0, 32.0]) {
          fixture.update(_SplitButtonTheme(appearance, padding));
          final fit = fixture.service.requests.last;
          final node = fixture.nodes('TextButton').single;
          expect(node.id, first.id);
          if (platform == 1) {
            expect(fit.iosControlSize, 2);
            expect(fit.paddingMode, 0);
            expect(
              node.properties['buttonIOSControlSize'],
              const NativeValue.int(2),
            );
            expect(
              node.properties['buttonPaddingMode'],
              const NativeValue.int(0),
            );
          } else {
            expect(fit.padding, EdgeInsets.all(padding));
          }
        }
      }
    }
  });

  group('bundled Material static weight', () {
    const icon = Icon.adaptive(
      material: Icons.add,
      sfSymbol: SFSymbols.plus,
      fontWeight: FontWeight.w600,
    );

    for (final entry in <String, Widget>{
      'leaf': icon,
      'button': IconButton(onPressed: () {}, icon: icon),
      'AppBar action': AppBar(
        actions: [IconButton(onPressed: () {}, icon: icon)],
      ),
    }.entries) {
      test(
        '${entry.key} rejects unavailable Android weight before transport',
        () {
          expect(
            () => _Fixture(
              Directionality(
                textDirection: TextDirection.ltr,
                child: Center(child: entry.value),
              ),
              _android,
            ),
            throwsA(
              isA<UnsupportedError>().having(
                (error) => error.message,
                'actionable resource error',
                allOf(
                  contains('MaterialIcons'),
                  contains('600'),
                  contains('400'),
                ),
              ),
            ),
          );
        },
      );
    }

    test('custom font selectors retain their declared static weight', () {
      const custom = IconData(0xe001, fontFamily: 'AppIcons');
      expect(jsonDecode(custom.selector(FontWeight.w600)), [
        null,
        'AppIcons',
        600,
        'normal',
      ]);
    });
  });

  test(
    'expanded iOS styling transports native options and clears on update',
    () {
      final fixture = _Fixture(
        const _PlatformStyleButton(
          ios: IOSButtonStyle(
            appearance: IOSButtonAppearance.tinted,
            cornerStyle: IOSButtonCornerStyle.fixed,
            cornerRadius: 9,
            borderWidth: 2,
            borderColor: Color(0xff0000ff),
            foregroundColor: Color(0xffff0000),
            backgroundColor: Color(0xff00ff00),
            foregroundStateColors: IOSButtonStateColors(
              highlighted: Color(0xff123456),
            ),
            backgroundStateColors: IOSButtonStateColors(
              disabled: Color(0xff654321),
            ),
            symbolWeight: FontWeight.w600,
            contentInsets: EdgeInsetsDirectional.fromSTEB(3, 4, 5, 6),
          ),
        ),
        _context(1, mapping: 7),
      );
      addTearDown(fixture.dispose);
      final request = fixture.service.requests.last;
      expect(request.iosAppearance, 3);
      expect(request.iosCornerStyle, 1);
      expect(request.iconFontWeight, 600);
      expect(request.padding, const EdgeInsets.fromLTRB(3, 4, 5, 6));
      final node = fixture.nodes('IconButton').single;
      expect(
        node.properties['buttonIOSForegroundHighlighted'],
        const NativeColorValue(0xff123456),
      );
      expect(
        node.properties['buttonIOSBackgroundDisabled'],
        const NativeColorValue(0xff654321),
      );
      expect(node.properties['buttonCornerRadius'], const NativeDoubleValue(9));
      fixture.update(const _PlatformStyleButton(ios: IOSButtonStyle()));
      expect(fixture.nodes('IconButton').single.id, node.id);
      expect(
        fixture
            .nodes('IconButton')
            .single
            .properties
            .containsKey('buttonIOSForegroundHighlighted'),
        isFalse,
      );
      expect(fixture.service.requests.last.iosAppearance, 0);
      expect(fixture.service.requests.last.iosCornerStyle, 0);
    },
  );

  test(
    'appearance and corner changes invalidate native metrics independently',
    () {
      final fixture = _Fixture(
        const _PlatformStyleButton(
          ios: IOSButtonStyle(appearance: IOSButtonAppearance.plain),
        ),
        _context(1, mapping: 7),
      );
      addTearDown(fixture.dispose);
      final first = fixture.service.requests.last;
      fixture.update(
        const _PlatformStyleButton(
          ios: IOSButtonStyle(appearance: IOSButtonAppearance.tinted),
        ),
      );
      final second = fixture.service.requests.last;
      expect(second, isNot(first));
      expect(second.iosAppearance, 3);
      fixture.update(
        const _PlatformStyleButton(
          ios: IOSButtonStyle(
            appearance: IOSButtonAppearance.tinted,
            cornerStyle: IOSButtonCornerStyle.capsule,
          ),
        ),
      );
      final third = fixture.service.requests.last;
      expect(third, isNot(second));
      expect(third.iosCornerStyle, 6);
      expect({first: 1, second: 2, third: 3}.length, 3);
    },
  );

  test(
    'glass rejects an older host even with an English iOS 27 cache identity',
    () {
      const context = ConfiguredButtonMeasurementContext(
        platform: 1,
        mappingVersion: 7,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity:
            'UIKit/Version 27.0 (Build fixture)/TextButton/system-default',
      );
      expect(
        () => _Fixture(
          const _PlatformStyleButton(
            ios: IOSButtonStyle(appearance: IOSButtonAppearance.glass),
          ),
          context,
        ),
        throwsA(
          isA<UnsupportedError>().having(
            (e) => e.message,
            'diagnostic',
            allOf(
              contains('IOSButtonStyle.appearance'),
              contains('ABI v10'),
              contains('Rebuild/update'),
            ),
          ),
        ),
      );
    },
  );

  for (final appearance in [
    IOSButtonAppearance.glass,
    IOSButtonAppearance.prominentGlass,
    IOSButtonAppearance.clearGlass,
    IOSButtonAppearance.prominentClearGlass,
  ]) {
    for (final version in ['16.7', '25.0', '26.0']) {
      test('$appearance availability on iOS $version', () {
        final child = _PlatformStyleButton(
          ios: IOSButtonStyle(appearance: appearance),
        );
        if (version == '26.0') {
          final fixture = _Fixture(
            child,
            _context(1, mapping: 7, version: version),
          );
          addTearDown(fixture.dispose);
        } else {
          // Before iOS 26 the request uses the constructor-default fallback:
          // the same control as explicitly requesting plain or filled.
          final fallback =
              appearance == IOSButtonAppearance.prominentGlass ||
                  appearance == IOSButtonAppearance.prominentClearGlass
              ? IOSButtonAppearance.filled
              : IOSButtonAppearance.plain;
          final fixture = _Fixture(
            child,
            _context(1, mapping: 7, version: version),
          );
          addTearDown(fixture.dispose);
          final reference = _Fixture(
            _PlatformStyleButton(ios: IOSButtonStyle(appearance: fallback)),
            _context(1, mapping: 7, version: version),
          );
          addTearDown(reference.dispose);
          List<Map<String, NativeValue>> controls(_Fixture f) => f
              .engine
              .committedSnapshot
              .nodes
              .values
              .map((node) => node.properties)
              .where(
                (properties) => properties.containsKey('buttonIOSAppearance'),
              )
              .toList();
          expect(controls(fixture), isNotEmpty);
          expect(controls(fixture), controls(reference));
        }
        final android = _Fixture(
          child,
          _context(2, mapping: 3, version: version),
        );
        addTearDown(android.dispose);
        expect(android.service.requests.last.iosAppearance, 0);
      });
    }
  }

  test('older iOS keeps default and explicit non-glass appearances', () {
    for (final appearance in [
      null,
      IOSButtonAppearance.plain,
      IOSButtonAppearance.filled,
    ]) {
      final fixture = _Fixture(
        _PlatformStyleButton(ios: IOSButtonStyle(appearance: appearance)),
        _context(1, mapping: 7, version: '16.0'),
      );
      addTearDown(fixture.dispose);
    }
  });

  test('expanded styles require v9 and validate dependent properties', () {
    expect(
      () => _Fixture(
        const _PlatformStyleButton(
          ios: IOSButtonStyle(appearance: IOSButtonAppearance.glass),
        ),
        _context(1, mapping: 6),
      ),
      throwsUnsupportedError,
    );
    for (final style in [
      const IOSButtonStyle(cornerRadius: 9),
      const IOSButtonStyle(borderColor: Color(0xff000000)),
      const IOSButtonStyle(borderWidth: -1),
      const IOSButtonStyle(contentInsets: EdgeInsets.all(-1)),
    ]) {
      expect(
        () =>
            _Fixture(_PlatformStyleButton(ios: style), _context(1, mapping: 7)),
        throwsArgumentError,
      );
    }
  });

  test('platform style separates iOS and retains updates and clearing', () {
    final fixture = _Fixture(
      const _PlatformStyleButton(),
      _context(1, mapping: 6),
    );
    addTearDown(fixture.dispose);
    final node = fixture.nodes('IconButton').single;
    expect(fixture.service.requests.last.iconSize, 24);
    fixture.update(
      const _PlatformStyleButton(
        ios: IOSButtonStyle(controlSize: IOSControlSize.large, symbolSize: 40),
      ),
    );
    expect(fixture.nodes('IconButton').single.id, node.id);
    expect(fixture.service.requests.last.iconSize, 40);
    expect(fixture.service.requests.last.paddingMode, 0);
    expect(fixture.service.requests.last.iosControlSize, 4);
    fixture.update(const _PlatformStyleButton(ios: IOSButtonStyle()));
    expect(fixture.service.requests.last.iconTag, 4);
    expect(fixture.service.requests.last.iosControlSize, 0);
    fixture.update(
      const _PlatformStyleButton(
        ios: IOSButtonStyle(symbolSize: 40),
        symbolSize: 25,
      ),
    );
    expect(fixture.service.requests.last.iconSize, 40);
    fixture.update(const _PlatformStyleButton());
    expect(fixture.service.requests.last.iconSize, 24);
    expect(fixture.nodes('IconButton').single.id, node.id);
  });

  test('iOS overrides shared icon fields and clearing restores them', () {
    final fixture = _Fixture(
      const _PlatformStyleButton(
        symbolSize: 25,
        symbolWeight: FontWeight.w300,
        color: Color(0xff112233),
        ios: IOSButtonStyle(
          symbolSize: 40,
          symbolWeight: FontWeight.w700,
          foregroundColor: Color(0xffabcdef),
          foregroundStateColors: IOSButtonStateColors(
            highlighted: Color(0xff123456),
          ),
        ),
      ),
      _context(1, mapping: 7),
    );
    addTearDown(fixture.dispose);
    final id = fixture.nodes('IconButton').single.id;
    expect(fixture.service.requests.last.iconSize, 40);
    expect(fixture.service.requests.last.iconFontWeight, 700);
    var properties = fixture.nodes('IconButton').single.properties;
    expect(properties['buttonIconSize'], const NativeValue.double(40));
    expect(properties['buttonIconFontWeight'], const NativeValue.int(700));
    expect(properties['buttonIconColor'], const NativeValue.color(0xffabcdef));
    expect(
      properties['buttonIOSForegroundHighlighted'],
      const NativeValue.color(0xff123456),
    );

    fixture.update(
      const _PlatformStyleButton(
        symbolSize: 25,
        symbolWeight: FontWeight.w300,
        color: Color(0xff112233),
        ios: IOSButtonStyle(
          foregroundStateColors: IOSButtonStateColors(
            highlighted: Color(0xff123456),
          ),
        ),
      ),
    );
    expect(fixture.service.requests.last.iconSize, 25);
    expect(fixture.service.requests.last.iconFontWeight, 300);
    properties = fixture.nodes('IconButton').single.properties;
    expect(properties['buttonIconColor'], const NativeValue.color(0xff112233));
    expect(
      properties['buttonIOSForegroundHighlighted'],
      const NativeValue.color(0xff123456),
    );

    fixture.update(
      const _PlatformStyleButton(
        symbolSize: 25,
        symbolWeight: FontWeight.w300,
        color: Color(0xff112233),
        ios: IOSButtonStyle(),
      ),
    );
    expect(fixture.nodes('IconButton').single.id, id);
    expect(
      fixture
          .nodes('IconButton')
          .single
          .properties
          .containsKey('buttonIOSForegroundHighlighted'),
      isFalse,
    );
  });

  test('iOS size override retains explicit text scaling exactly once', () {
    final fixture = _Fixture(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(textScaleFactor: 1.5),
          child: IconButton(
            onPressed: () {},
            ios: const IOSButtonStyle(symbolSize: 40),
            icon: const Icon.adaptive(
              material: Icons.add,
              sfSymbol: SFSymbols.plus,
              size: 25,
              applyTextScaling: true,
            ),
          ),
        ),
      ),
      _context(1, mapping: 6),
    );
    addTearDown(fixture.dispose);
    expect(fixture.service.requests.last.iconSize, 60);
    expect(
      fixture.nodes('IconButton').single.properties['buttonIconSize'],
      const NativeValue.double(60),
    );
  });

  test('platform style validates conflicts on retained updates', () {
    for (final context in [_context(1, mapping: 6), _android]) {
      final fixture = _Fixture(
        Directionality(
          textDirection: TextDirection.ltr,
          child: IconButton(onPressed: () {}, icon: _save),
        ),
        context,
      );
      addTearDown(fixture.dispose);
      expect(
        () => fixture.update(
          Directionality(
            textDirection: TextDirection.ltr,
            child: IconButton(
              onPressed: () {},
              icon: _save,
              ios: const IOSButtonStyle(),
              iconSize: 24,
            ),
          ),
        ),
        throwsUnsupportedError,
      );
    }
  });

  // Pinned Flutter 3.47.2 Icon resolves explicit size/color before IconTheme.
  // ButtonStyleButton supplies style values through that inherited theme.
  test(
    'Android retains Flutter child precedence then inherits button style',
    () {
      final fixture = _Fixture(
        Directionality(
          textDirection: TextDirection.ltr,
          child: IconButton(
            onPressed: () {},
            style: IconButton.styleFrom(
              iconSize: 30,
              foregroundColor: const Color(0xffabcdef),
            ),
            ios: const IOSButtonStyle(
              symbolSize: 50,
              foregroundColor: Color(0xff654321),
            ),
            icon: const Icon.adaptive(
              material: Icons.add,
              sfSymbol: SFSymbols.plus,
              size: 20,
              color: Color(0xff112233),
            ),
          ),
        ),
        _android,
      );
      addTearDown(fixture.dispose);
      final node = fixture.nodes('IconButton').single;
      expect(fixture.service.requests.last.iconSize, 20);
      expect(node.properties['buttonIconSize'], const NativeValue.double(20));
      expect(
        node.properties['buttonIconColor'],
        const NativeValue.color(0xff112233),
      );

      fixture.update(
        Directionality(
          textDirection: TextDirection.ltr,
          child: IconButton(
            onPressed: () {},
            style: IconButton.styleFrom(
              iconSize: 30,
              foregroundColor: const Color(0xffabcdef),
            ),
            ios: const IOSButtonStyle(
              symbolSize: 50,
              foregroundColor: Color(0xff654321),
            ),
            icon: const Icon.adaptive(
              material: Icons.add,
              sfSymbol: SFSymbols.plus,
            ),
          ),
        ),
      );
      expect(fixture.service.requests.last.iconSize, 30);
      expect(fixture.nodes('IconButton').single.id, node.id);
      expect(
        fixture.nodes('IconButton').single.properties['buttonIconSize'],
        const NativeValue.double(30),
      );
      expect(
        fixture.nodes('IconButton').single.properties['buttonIconColor'],
        const NativeValue.color(0xffabcdef),
      );
    },
  );

  test('platform style leaves Android request and properties identical', () {
    final fixture = _Fixture(
      const _PlatformStyleButton(
        symbolSize: 25,
        symbolWeight: FontWeight.normal,
        color: Color(0xff112233),
      ),
      _android,
    );
    addTearDown(fixture.dispose);
    final request = fixture.service.requests.last;
    final properties = fixture.nodes('IconButton').single.properties;
    fixture.update(
      const _PlatformStyleButton(
        symbolSize: 25,
        symbolWeight: FontWeight.normal,
        color: Color(0xff112233),
        ios: IOSButtonStyle(
          controlSize: IOSControlSize.large,
          symbolSize: 40,
          symbolWeight: FontWeight.w700,
          appearance: IOSButtonAppearance.prominentClearGlass,
          cornerStyle: IOSButtonCornerStyle.fixed,
          cornerRadius: 12,
          borderWidth: 2,
          borderColor: Color(0xff123456),
          foregroundColor: Color(0xff654321),
          backgroundColor: Color(0xffabcdef),
          foregroundStateColors: IOSButtonStateColors(
            disabled: Color(0xff000000),
            highlighted: Color(0xffffffff),
          ),
          backgroundStateColors: IOSButtonStateColors(
            selected: Color(0xff000000),
            focused: Color(0xffffffff),
          ),
          contentInsets: EdgeInsets.all(20),
        ),
      ),
    );
    expect(fixture.service.requests.last, request);
    expect(fixture.nodes('IconButton').single.properties, properties);
  });

  test('platform style rejects conflicts, invalid sizes and old hosts', () {
    for (final context in [_context(1, mapping: 6), _android]) {
      expect(
        () => _Fixture(
          Directionality(
            textDirection: TextDirection.ltr,
            child: IconButton(
              onPressed: () {},
              icon: _save,
              ios: const IOSButtonStyle(),
              iconSize: 40,
            ),
          ),
          context,
        ),
        throwsUnsupportedError,
      );
      expect(
        () => _Fixture(
          const _PlatformStyleButton(ios: IOSButtonStyle(symbolSize: -1)),
          context,
        ),
        throwsArgumentError,
      );
    }
    expect(
      () => _Fixture(
        const _PlatformStyleButton(
          ios: IOSButtonStyle(controlSize: IOSControlSize.large),
        ),
        _ios,
      ),
      throwsUnsupportedError,
    );
  });

  test('all profiles admit platform style and hosted actions reject it', () {
    final buttons = [
      IconButton(onPressed: () {}, icon: _save, ios: const IOSButtonStyle()),
      IconButton.filled(
        onPressed: () {},
        icon: _save,
        ios: const IOSButtonStyle(),
      ),
      IconButton.filledTonal(
        onPressed: () {},
        icon: _save,
        ios: const IOSButtonStyle(),
      ),
      IconButton.outlined(
        onPressed: () {},
        icon: _save,
        ios: const IOSButtonStyle(),
      ),
    ];
    for (final button in buttons) {
      for (final context in [_context(1, mapping: 6), _android]) {
        final fixture = _Fixture(
          Directionality(textDirection: TextDirection.ltr, child: button),
          context,
        );
        fixture.dispose();
        expect(
          () => _Fixture(
            Directionality(
              textDirection: TextDirection.ltr,
              child: AppBar(title: const Text('Actions'), actions: [button]),
            ),
            context,
          ),
          throwsUnsupportedError,
        );
      }
    }
  });

  test('iOS control size is separate, updates retained nodes and clears', () {
    const icon = Icon.adaptive(
      material: Icons.add,
      sfSymbol: SFSymbols.plus,
      size: 25,
      fontWeight: FontWeight.w600,
    );
    final fixture = _Fixture(
      Directionality(
        textDirection: TextDirection.ltr,
        child: IconButton(
          icon: icon,
          onPressed: () {},
          ios: const IOSButtonStyle(controlSize: IOSControlSize.small),
        ),
      ),
      _context(1, mapping: 6),
    );
    addTearDown(fixture.dispose);
    final first = fixture.nodes('IconButton').single;
    final small = fixture.service.requests.last;
    expect(small.iosControlSize, 2);
    expect(small.iconSize, 25);
    expect(small.iconFontWeight, 600);
    fixture.update(
      Directionality(
        textDirection: TextDirection.ltr,
        child: IconButton(
          icon: icon,
          onPressed: () {},
          ios: const IOSButtonStyle(controlSize: IOSControlSize.large),
        ),
      ),
    );
    expect(fixture.nodes('IconButton').single.id, first.id);
    expect(fixture.service.requests.last.iosControlSize, 4);
    expect(fixture.service.requests.last.iconSize, 25);
    expect(fixture.service.requests.last, isNot(small));
    fixture.update(
      Directionality(
        textDirection: TextDirection.ltr,
        child: IconButton(icon: icon, onPressed: () {}),
      ),
    );
    expect(
      fixture
          .nodes('IconButton')
          .single
          .properties
          .containsKey('buttonIOSControlSize'),
      isFalse,
    );
    expect(fixture.service.requests.last.iosControlSize, 0);
  });

  test('Android ignores only the explicitly iOS-scoped selection', () {
    final fixture = _Fixture(
      Directionality(
        textDirection: TextDirection.ltr,
        child: IconButton(icon: _save, onPressed: () {}),
      ),
      _android,
    );
    addTearDown(fixture.dispose);
    final before = fixture.service.requests.last;
    final properties = fixture.nodes('IconButton').single.properties;
    fixture.update(
      Directionality(
        textDirection: TextDirection.ltr,
        child: IconButton(
          icon: _save,
          onPressed: () {},
          ios: const IOSButtonStyle(controlSize: IOSControlSize.large),
        ),
      ),
    );
    expect(fixture.service.requests.last, before);
    expect(fixture.nodes('IconButton').single.properties, properties);
  });

  test('all constructors expose size and AppBar rejects it', () {
    final buttons = [
      IconButton(
        icon: _save,
        onPressed: () {},
        ios: const IOSButtonStyle(controlSize: IOSControlSize.large),
      ),
      IconButton.filled(
        icon: _save,
        onPressed: () {},
        ios: const IOSButtonStyle(controlSize: IOSControlSize.large),
      ),
      IconButton.filledTonal(
        icon: _save,
        onPressed: () {},
        ios: const IOSButtonStyle(controlSize: IOSControlSize.large),
      ),
      IconButton.outlined(
        icon: _save,
        onPressed: () {},
        ios: const IOSButtonStyle(controlSize: IOSControlSize.large),
      ),
    ];
    for (final button in buttons) {
      expect(
        (button.ios as IOSButtonStyle?)?.controlSize,
        IOSControlSize.large,
      );
      for (final context in [_context(1, mapping: 6), _android]) {
        expect(
          () => _Fixture(
            Directionality(
              textDirection: TextDirection.ltr,
              child: AppBar(title: const Text('Actions'), actions: [button]),
            ),
            context,
          ),
          throwsUnsupportedError,
        );
      }
    }
  });

  test('explicit iOS size rejects older hosts', () {
    expect(
      () => _Fixture(
        Directionality(
          textDirection: TextDirection.ltr,
          child: IconButton(
            icon: _save,
            onPressed: () {},
            ios: const IOSButtonStyle(controlSize: IOSControlSize.large),
          ),
        ),
        _ios,
      ),
      throwsUnsupportedError,
    );
  });

  test(
    'standalone symbol uses natural bounds and retains identity on tint',
    () {
      final fixture = _Fixture(const Center(child: _save), _ios);
      addTearDown(fixture.dispose);
      final leaf = fixture.nodes('UILabel').single;
      expect(leaf.dartFrame!.width, 22);
      expect(leaf.dartFrame!.height, 27);
      fixture.update(
        const Center(
          child: Icon.adaptive(
            material: Icons.save,
            sfSymbol: SFSymbols.squareAndArrowDown,
            color: Color(0xff123456),
          ),
        ),
      );
      final updated = fixture.nodes('UILabel').single;
      expect(updated.id, leaf.id);
      expect(updated.dartFrame, leaf.dartFrame);
      expect(fixture.service.symbols.length, 1);
    },
  );

  test('symbol metrics and native context invalidate a retained leaf', () {
    final fixture = _Fixture(const Center(child: _save), _ios);
    addTearDown(fixture.dispose);
    final id = fixture.nodes('UILabel').single.id;
    fixture.update(
      const Center(
        child: Icon.adaptive(
          material: Icons.save,
          sfSymbol: SFSymbols.checkmark,
          size: 48,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
    expect(fixture.nodes('UILabel').single.id, id);
    expect(fixture.nodes('UILabel').single.dartFrame!.height, 54);
    expect(fixture.service.symbols.last.name, 'checkmark');
    expect(fixture.service.symbols.last.weight, FontWeight.bold);
    fixture.root.updateMeasurementContext(
      const ConfiguredButtonMeasurementContext(
        platform: 1,
        mappingVersion: 4,
        metricContextSerial: 8,
        density: 2,
        locale: 'en',
        resourceIdentity: 'new-environment',
      ),
    );
    fixture.engine.flush();
    expect(fixture.service.symbols.last.context.metricContextSerial, 8);
    expect(fixture.nodes('UILabel').single.id, id);
    fixture.update(
      const Center(
        child: Icon.adaptive(
          material: Icons.save,
          sfSymbol: SFSymbols.checkmark,
          size: 0,
        ),
      ),
    );
    expect(fixture.service.symbols.length, 3);
    expect(fixture.nodes('UILabel').single.dartFrame!.height, 0);
  });

  test('recorded native symbol metrics flow through real Dart leaf frames', () {
    const fixture = 'test/fixtures/ios_symbol_leaf_frames.json';
    final local = File(fixture);
    final file = local.existsSync()
        ? local
        : File('packages/natively_widgets/$fixture');
    final data = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final symbols = {
      'square.and.arrow.down': SFSymbols.squareAndArrowDown,
      'checkmark': SFSymbols.checkmark,
      'arrow.left': SFSymbols.arrowBackward,
      'arrow.right': SFSymbols.arrowBackward,
    };
    final versions = data['versions'] as Map<String, dynamic>;
    for (final entry in versions.entries) {
      final records = entry.value as Map<String, dynamic>;
      for (final row
          in (records['cases'] as List).cast<Map<String, dynamic>>()) {
        final fixture = _Fixture(
          Center(
            child: Icon.adaptive(
              material: Icons.save,
              sfSymbol: symbols[row['name']]!,
              size: row['pointSize'] as double,
              textDirection: row['name'] == 'arrow.right'
                  ? TextDirection.rtl
                  : TextDirection.ltr,
            ),
          ),
          _ios,
          recordedSymbol: row,
        );
        try {
          final frame = fixture.nodes('UILabel').single.dartFrame!;
          if (Platform.environment['NATIVELY_RECORD_SYMBOL_FRAMES'] == '1') {
            row['frameWidth'] = frame.width;
            row['frameHeight'] = frame.height;
          }
          // Independent oracle: UIKit's recorded natural bounds. The frames are
          // recorded only so the native test lays out Dart's actual output.
          expect(frame.width, closeTo(row['naturalWidth'] as double, 1e-9));
          expect(frame.height, closeTo(row['naturalHeight'] as double, 1e-9));
        } finally {
          fixture.dispose();
        }
      }
    }
    if (Platform.environment['NATIVELY_RECORD_SYMBOL_FRAMES'] == '1') {
      file.writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(data)}\n',
      );
    }
  });

  test('standalone symbol rejects undersized parents without shrinking', () {
    for (final box in [
      const SizedBox(width: 12, height: 15, child: _save),
      const SizedBox(width: 24, height: 24, child: _save),
    ]) {
      expect(
        () => _Fixture(Center(child: box), _ios),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('Allow its natural bounds'),
          ),
        ),
      );
    }
    final fixture = _Fixture(const Center(child: _save), _ios);
    addTearDown(fixture.dispose);
    expect(fixture.nodes('UILabel').single.dartFrame!.width, 22);
    // A parent maximum a few ULPs below the natural bounds still fits.
    final drifted = _Fixture(
      const Center(
        child: SizedBox(width: 22 - 1e-12, height: 27 - 1e-12, child: _save),
      ),
      _ios,
    );
    addTearDown(drifted.dispose);
    expect(drifted.nodes('UILabel').single.dartFrame!.width, closeTo(22, 1e-9));
    expect(fixture.nodes('UILabel').single.dartFrame!.height, 27);
    fixture.update(
      const Center(child: SizedBox(width: 30, height: 32, child: _save)),
    );
    expect(fixture.nodes('UILabel').single.dartFrame!.width, 30);
    expect(fixture.nodes('UILabel').single.dartFrame!.height, 32);
  });

  test(
    'weight-only iOS style retains mapping 6 and legacy background path',
    () {
      final fixture = _Fixture(
        const _PlatformStyleButton(
          ios: IOSButtonStyle(symbolWeight: FontWeight.w700),
        ),
        _context(1, mapping: 6),
      );
      addTearDown(fixture.dispose);
      expect(fixture.service.requests.last.iconFontWeight, 700);
      expect(
        fixture.nodes('IconButton').single.properties,
        isNot(contains('buttonIOSNativeStyle')),
      );
    },
  );

  group('public API', () {
    test(
      'native-owned names survive retained direction updates in every path',
      () {
        for (final symbol in [
          SFSymbols.checkmarkBubble,
          SFSymbols.checkmarkBubbleRtl,
          SFSymbols.symbol0CircleAr,
          SFSymbols.personCropCircleFillBadgeQuestionmark,
        ]) {
          for (final consumer in [0, 1, 2]) {
            final type = [
              'UILabel',
              'IconButton',
              'AppBarIconButton',
            ][consumer];
            final fixture = _Fixture(
              _NativeDirectionSample(
                symbol: symbol,
                direction: TextDirection.ltr,
                consumer: consumer,
              ),
              _ios,
            );
            final id = fixture.nodes(type).single.id;

            for (final direction in [TextDirection.rtl, TextDirection.ltr]) {
              fixture.update(
                _NativeDirectionSample(
                  symbol: symbol,
                  direction: direction,
                  explicit: direction == TextDirection.rtl
                      ? TextDirection.ltr
                      : TextDirection.rtl,
                  consumer: consumer,
                ),
              );
              final node = fixture.nodes(type).single;
              expect(node.id, id);
              expect(node.properties, isNot(contains('transform')));
              if (consumer == 0) {
                expect(
                  (jsonDecode(_string(node, 'systemSymbol')!) as List).first,
                  symbol.name,
                );
              } else {
                expect(_string(node, 'buttonIconSymbol'), symbol.name);
                expect(
                  (node.properties['buttonIconMirror'] as NativeBoolValue)
                      .value,
                  isFalse,
                );
              }
            }
            fixture.dispose();
          }
        }
      },
    );

    test(
      'SFSymbols names Apple system symbols, with fixed directional forms',
      () {
        expect(SFSymbols.squareAndArrowDown.name, 'square.and.arrow.down');
        expect(SFSymbols.checkmark.name, 'checkmark');
        expect(SFSymbols.squareAndArrowDown.directional, isFalse);
        expect(SFSymbols.arrowBackward.directional, isTrue);
        expect(
          SFSymbols.arrowBackward.resolve(TextDirection.ltr),
          'arrow.left',
        );
        expect(
          SFSymbols.arrowBackward.resolve(TextDirection.rtl),
          'arrow.right',
        );
        expect(SFSymbols.checkmark.resolve(TextDirection.rtl), 'checkmark');
      },
    );

    test('Icon.adaptive keeps the Material identity as icon', () {
      expect(_save.icon, Icons.save);
      expect(_save.sfSymbol, SFSymbols.squareAndArrowDown);
      expect(const Icon(Icons.save).sfSymbol, isNull);
      expect(SFSymbols.checkmark, SFSymbols.checkmark);
      expect(SFSymbols.checkmark == SFSymbols.squareAndArrowDown, isFalse);
    });
  });

  group('Icon leaf', () {
    test('iOS publishes the SF Symbol as its own resource kind', () {
      final fixture = _Fixture(const Center(child: _save), _ios);
      addTearDown(fixture.dispose);
      final leaf = fixture.nodes('UILabel').single;
      expect(jsonDecode(_string(leaf, 'systemSymbol')!), [
        'square.and.arrow.down',
        24.0,
        400,
      ]);
      expect(leaf.properties, isNot(contains('fontGlyph')));
      expect(leaf.properties, isNot(contains('transform')));
    });

    test('Android publishes the Material glyph', () {
      final fixture = _Fixture(
        const Center(child: SizedBox(width: 24, height: 24, child: _save)),
        _android,
      );
      addTearDown(fixture.dispose);
      final leaf = fixture.nodes('UILabel').single;
      final glyph = jsonDecode(_string(leaf, 'fontGlyph')!) as List;
      expect(jsonDecode(glyph[0] as String), [
        'natively_widgets',
        'MaterialIcons',
        400,
        'normal',
      ]);
      expect(glyph[1], 0xe550);
      expect(leaf.properties, isNot(contains('systemSymbol')));
    });

    test('symbol weight follows fontWeight', () {
      final fixture = _Fixture(
        const Center(
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon.adaptive(
              material: Icons.check,
              sfSymbol: SFSymbols.checkmark,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        _ios,
      );
      addTearDown(fixture.dispose);
      expect(
        jsonDecode(_string(fixture.nodes('UILabel').single, 'systemSymbol')!),
        ['checkmark', 24.0, 700],
      );
    });

    test(
      'directional symbols resolve per icon: ambient and both overrides',
      () {
        const cases = [
          (TextDirection.ltr, null, 'arrow.left'),
          (TextDirection.rtl, null, 'arrow.right'),
          (TextDirection.ltr, TextDirection.rtl, 'arrow.right'),
          (TextDirection.rtl, TextDirection.ltr, 'arrow.left'),
        ];
        for (final (ambient, explicit, expected) in cases) {
          final fixture = _Fixture(
            _directional(ambient, explicit: explicit),
            _ios,
          );
          final leaf = fixture.nodes('UILabel').single;
          expect(
            (jsonDecode(_string(leaf, 'systemSymbol')!) as List).first,
            expected,
            reason: '$ambient / $explicit',
          );
          // Direction is resolved by choosing the symbol; nothing is mirrored.
          expect(leaf.properties, isNot(contains('transform')));
          fixture.dispose();
        }
      },
    );

    test('switching Icon and Icon.adaptive keeps the native node', () {
      Widget wrap(Widget icon) =>
          Center(child: SizedBox(width: 32, height: 32, child: icon));
      final fixture = _Fixture(wrap(_save), _ios);
      addTearDown(fixture.dispose);
      final id = fixture.nodes('UILabel').single.id;
      fixture.update(
        wrap(
          const Icon.adaptive(
            material: Icons.save,
            sfSymbol: SFSymbols.checkmark,
          ),
        ),
      );
      final updated = fixture.nodes('UILabel').single;
      expect(updated.id, id);
      expect(
        (jsonDecode(_string(updated, 'systemSymbol')!) as List).first,
        'checkmark',
      );
    });
  });

  group('iOS renders SF Symbols only', () {
    const builtIn = Icon(Icons.save);
    const custom = Icon(IconData(0xe001, fontFamily: 'AppIcons'));
    const packaged = Icon(
      IconData(0xe002, fontFamily: 'Glyphs', fontPackage: 'some_package'),
    );

    Matcher rejects(List<String> fragments) => throwsA(
      isA<UnsupportedError>().having(
        (error) => error.message,
        'message',
        allOf([
          ...fragments.map(contains),
          contains('Icon.adaptive(material:'),
          contains('SFSymbols'),
          contains('does not draw icon fonts'),
        ]),
      ),
    );

    final cases = <(String, Icon, List<String>)>[
      (
        'built-in Material',
        builtIn,
        ['The Material icon 0xe550 is font-backed'],
      ),
      (
        'custom font',
        custom,
        ["The font icon 0xe001 (font family 'AppIcons')"],
      ),
      ('packaged font', packaged, ["(font family 'Glyphs')"]),
    ];

    for (final (name, icon, fragments) in cases) {
      test('$name: standalone Icon fails with an actionable message', () {
        expect(
          () => _Fixture(
            Center(child: SizedBox(width: 24, height: 24, child: icon)),
            _ios,
          ),
          rejects(fragments),
        );
      });

      test('$name: IconButton fails, even with a zero-size icon', () {
        expect(
          () => _Fixture(
            Center(
              child: IconButton(onPressed: () {}, icon: icon),
            ),
            _ios,
          ),
          rejects(fragments),
        );
        expect(
          () => _Fixture(
            Center(
              child: IconButton(onPressed: () {}, iconSize: 0, icon: icon),
            ),
            _ios,
          ),
          rejects(fragments),
        );
      });

      test('$name: AppBar action fails', () {
        expect(
          () => _Fixture(
            AppBar(
              title: const Text('Documents'),
              actions: [IconButton(onPressed: () {}, tooltip: 'x', icon: icon)],
            ),
            _ios,
          ),
          rejects(fragments),
        );
      });

      test('$name: still renders on Android', () {
        final fixture = _Fixture(
          Center(child: SizedBox(width: 24, height: 24, child: icon)),
          _android,
        );
        addTearDown(fixture.dispose);
        expect(
          fixture.nodes('UILabel').single.properties,
          contains('fontGlyph'),
        );
      });
    }

    test('empty icons stay empty squares on iOS', () {
      final fixture = _Fixture(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Row(
            children: [
              const SizedBox(width: 24, height: 24, child: Icon(null)),
              IconButton(onPressed: () {}, icon: const Icon(null)),
            ],
          ),
        ),
        _ios,
      );
      addTearDown(fixture.dispose);
      final leaf = fixture.nodes('UILabel').single;
      expect(leaf.properties, isNot(contains('fontGlyph')));
      expect(leaf.properties, isNot(contains('systemSymbol')));
      expect(fixture.service.requests.last.iconTag, 2);
      expect(_int(fixture.nodes('IconButton').single, 'buttonIconTag'), 2);
    });

    test('a standalone Icon below measurement v6 rejects SF Symbols', () {
      expect(
        () => _Fixture(
          const Center(child: SizedBox(width: 24, height: 24, child: _save)),
          _context(1, mapping: 3),
        ),
        throwsA(
          isA<UnsupportedError>().having(
            (error) => error.message,
            'message',
            contains('mapping version 3'),
          ),
        ),
      );
    });

    test('Icon.adaptive without a native platform fails explicitly', () {
      expect(
        () => _Fixture(
          const Center(child: SizedBox(width: 24, height: 24, child: _save)),
          null,
        ),
        throwsStateError,
      );
    });
  });

  group('IconButton spacing uses measured bounds, not painted edges', () {
    for (final platform in [_ios, _android]) {
      test(
        'platform ${platform.platform} retains native fitting and row gap',
        () {
          // Independent intrinsic inputs exercise different native fits. These
          // are layout fixtures, not assertions about OS-specific painted sizes.
          final measured = platform.platform == 1
              ? const Size(56, 56)
              : const Size(68, 68);
          final fixture = _Fixture(
            Directionality(
              textDirection: TextDirection.ltr,
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 10,
                  children: [
                    IconButton.filledTonal(onPressed: () {}, icon: _save),
                    IconButton.filled(onPressed: () {}, icon: _save),
                  ],
                ),
              ),
            ),
            platform,
            buttonSize: measured,
          );
          addTearDown(fixture.dispose);

          final frames =
              fixture
                  .nodes('IconButton')
                  .map((node) => node.dartFrame!)
                  .toList()
                ..sort((a, b) => a.left.compareTo(b.left));
          expect(frames, hasLength(2));
          expect(frames.map((frame) => frame.size), [measured, measured]);
          expect(frames.last.left - frames.first.right, 10);
          // No padding override is introduced to compensate for native insets.
          expect(fixture.service.requests, isNotEmpty);
          expect(
            fixture.service.requests.every(
              (request) => request.paddingMode == 0,
            ),
            isTrue,
          );
        },
      );
    }
  });

  group('IconButton and AppBar share the resolution', () {
    test('iOS standalone IconButton preserves native symbol sizing', () {
      final fixture = _Fixture(
        Center(
          child: IconButton(onPressed: () {}, icon: _save),
        ),
        _ios,
      );
      addTearDown(fixture.dispose);
      final request = fixture.service.requests.last;
      expect(request.iconTag, 4);
      expect(request.iconSize, 0);
      expect(request.iconSymbol, 'square.and.arrow.down');
      expect(request.iconSelector, isEmpty);
      expect(request.iconCodePoint, 0);
      expect(request.iconFontWeight, 400);
      expect(request.iconMirror, isFalse);
      final button = fixture.nodes('IconButton').single;
      expect(_int(button, 'buttonIconTag'), 4);
      expect(_string(button, 'buttonIconSymbol'), 'square.and.arrow.down');
      // The symbol changes measured content only. Constraints are applied to
      // the measurement exactly as for a glyph.
      expect(button.dartFrame!.size, const Size(44, 44));
    });

    test('explicit iOS button icon size retains kind 3', () {
      final fixture = _Fixture(
        Center(
          child: IconButton(onPressed: () {}, iconSize: 30, icon: _save),
        ),
        _ios,
      );
      addTearDown(fixture.dispose);
      expect(fixture.service.requests.last.iconTag, 3);
      expect(fixture.service.requests.last.iconSize, 30);
    });

    test('native button sizing rejects a v6 host', () {
      expect(
        () => _Fixture(
          Center(
            child: IconButton(onPressed: () {}, icon: _save),
          ),
          _context(1),
        ),
        throwsUnsupportedError,
      );
    });

    test('Android standalone IconButton keeps the font glyph', () {
      final fixture = _Fixture(
        Center(
          child: IconButton(onPressed: () {}, icon: _save),
        ),
        _android,
      );
      addTearDown(fixture.dispose);
      final request = fixture.service.requests.last;
      expect(request.iconTag, 1);
      expect(request.iconCodePoint, 0xe550);
      expect(request.iconSymbol, isEmpty);
      expect(
        fixture.nodes('IconButton').single.properties,
        isNot(contains('buttonIconSymbol')),
      );
    });

    test('an explicit padded tap target applies to a symbol button', () {
      final fixture = _Fixture(
        Center(
          child: IconButton(
            onPressed: () {},
            style: IconButton.styleFrom(
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            icon: _save,
          ),
        ),
        _ios,
      );
      addTearDown(fixture.dispose);
      expect(fixture.service.requests.last.iconTag, 4);
      final frame = fixture.nodes('IconButton').single.dartFrame!;
      expect(frame.width, greaterThanOrEqualTo(48));
      expect(frame.height, greaterThanOrEqualTo(48));
    });

    test('an iOS host below measurement v6 rejects SF Symbols', () {
      expect(
        () => _Fixture(
          Center(
            child: IconButton(onPressed: () {}, icon: _save),
          ),
          _context(1, mapping: 3),
        ),
        throwsUnsupportedError,
      );
    });

    test('an AppBar action override changes only its own symbol', () {
      Widget action(String key, {TextDirection? direction}) => IconButton(
        key: ValueKey(key),
        onPressed: () {},
        tooltip: key,
        icon: Icon.adaptive(
          material: Icons.arrow_back,
          sfSymbol: SFSymbols.arrowBackward,
          textDirection: direction,
        ),
      );
      final fixture = _Fixture(
        Directionality(
          textDirection: TextDirection.ltr,
          child: AppBar(
            title: const Text('Documents'),
            actions: [
              action('ambient'),
              action('override', direction: TextDirection.rtl),
            ],
          ),
        ),
        _ios,
      );
      addTearDown(fixture.dispose);
      final snapshot = fixture.engine.committedSnapshot;
      final bar = fixture.nodes('AppBar').single;
      final items = bar.children.map((id) => snapshot.nodes[id]!).toList();
      expect(items.map((item) => _string(item, 'buttonIconSymbol')), [
        'arrow.left',
        'arrow.right',
      ]);
      // The bar and the sibling keep the ambient direction.
      expect(_int(items.first, 'textDirection'), 1);
      expect(_int(items.last, 'textDirection'), 1);
      expect(_int(bar, 'appBarDirection'), 1);
    });
  });
}
