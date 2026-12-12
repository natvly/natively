import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _ReadTheme extends StatelessWidget {
  const _ReadTheme(this.read);

  final void Function(BuildContext) read;

  @override
  Widget build(BuildContext context) {
    read(context);
    return const SizedBox();
  }
}

void main() {
  final scheme = ColorScheme.fromSeed(seedColor: Colors.green);

  test('scheme value copy and removal preserve legacy tokens', () {
    final data = ThemeData(
      brightness: Brightness.light,
      colorScheme: scheme,
      accentColor: Colors.red,
    );
    expect(data.copyWith(), data);
    expect(data.copyWith().hashCode, data.hashCode);
    expect(data.copyWith(colorScheme: null).colorScheme, scheme);
    expect(data.accentColor, Colors.red);
    expect(const ThemeData(brightness: Brightness.light).colorScheme, isNull);
  });

  test('system colors are opt-in and survive value copies', () {
    const defaults = ThemeData(brightness: Brightness.light);
    const enabled = ThemeData(
      brightness: Brightness.light,
      useSystemColors: true,
    );
    expect(defaults.useSystemColors, isFalse);
    expect(
      const ThemeData(brightness: Brightness.light, useSystemColors: null),
      defaults,
    );
    expect(defaults, isNot(enabled));
    expect(defaults.copyWith(useSystemColors: true), enabled);
    expect(enabled.copyWith().hashCode, enabled.hashCode);
    expect(enabled.copyWith(useSystemColors: false), defaults);
  });

  test('scheme invalidation is separate from brightness and legacy accent', () {
    final scheduler = DeterministicScheduler();
    final counts = [0, 0, 0];
    final child = Column(
      children: [
        _ReadTheme((context) {
          Theme.colorSchemeOf(context);
          counts[0]++;
        }),

        _ReadTheme((context) {
          Theme.brightnessOf(context);
          counts[1]++;
        }),

        _ReadTheme((context) {
          Theme.accentColorOf(context);
          counts[2]++;
        }),
      ],
    );
    final element = Theme(
      data: ThemeData(brightness: Brightness.light, colorScheme: scheme),
      child: child,
    ).createElement();
    element.assignScheduler(scheduler);
    element.mount(null, null);
    element.update(
      Theme(
        data: const ThemeData(brightness: Brightness.light),
        child: child,
      ),
    );
    scheduler.flush();
    expect(counts, [2, 1, 1]);
    element.deactivate();
    element.unmount();
  });

  test(
    'icon component theme uses application fallback and nearest replacement',
    () {
      const app = IconButtonThemeData(
        style: ButtonStyle(foregroundColor: WidgetStatePropertyAll(Colors.red)),
      );
      IconButtonThemeData? observed;
      final element = Theme(
        data: const ThemeData(
          brightness: Brightness.light,
          iconButtonTheme: app,
        ),
        child: _ReadTheme((context) {
          observed = IconButtonTheme.of(context);
        }),
      ).createElement();
      element.mount(null, null);
      expect(observed, app);
      element.update(
        Theme(
          data: const ThemeData(
            brightness: Brightness.light,
            iconButtonTheme: app,
          ),
          child: IconButtonTheme(
            data: const IconButtonThemeData(),
            child: _ReadTheme((context) {
              observed = IconButtonTheme.of(context);
            }),
          ),
        ),
      );
      expect(observed, const IconButtonThemeData());
      element.deactivate();
      element.unmount();
    },
  );

  test('inconsistent palette brightness fails before mounting children', () {
    var built = false;
    expect(
      () => Theme(
        data: ThemeData(brightness: Brightness.dark, colorScheme: scheme),
        child: _ReadTheme((_) {
          built = true;
        }),
      ).createElement(),
      throwsArgumentError,
    );
    expect(built, isFalse);
  });
}
