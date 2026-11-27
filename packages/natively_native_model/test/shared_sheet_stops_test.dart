import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  test('default and explicit const sheet presentations remain distinct', () {
    const omitted = NavigationPresentation.sheet();
    const configured = NavigationPresentation.sheet(
      stops: [SheetStop.content, SheetStop.full],
      initialStop: SheetStop.full,
    );

    expect(omitted.hasOptions, isFalse);
    expect(snapshotNavigationPresentation(omitted), same(omitted));
    expect(configured.hasOptions, isTrue);
    expect(configured, isNot(omitted));
    expect(configured, snapshotNavigationPresentation(configured));
  });

  test(
    'snapshot preserves authored identity and owns a read-only stop list',
    () {
      final source = [
        SheetStop.height(120),
        SheetStop.fraction(0.5),
        SheetStop.full,
      ];
      final snapshot = snapshotNavigationPresentation(
        NavigationPresentation.sheet(stops: source, initialStop: source[1]),
      );
      final equivalent = NavigationPresentation.sheet(
        stops: [
          SheetStop.height(120),
          SheetStop.fraction(0.5),
          SheetStop.fraction(1),
        ],
        initialStop: SheetStop.fraction(0.5),
      );
      source.clear();

      expect(snapshot, equivalent);
      expect(snapshot.hashCode, equivalent.hashCode);
      expect(snapshot.stops, hasLength(3));
      expect(() => snapshot.stops!.clear(), throwsUnsupportedError);
    },
  );

  test('validates stop numbers, membership and conflicting declarations', () {
    expect(() => SheetStop.height(double.infinity), throwsArgumentError);
    expect(() => SheetStop.height(-1), throwsArgumentError);
    expect(() => SheetStop.fraction(0), throwsArgumentError);
    expect(() => SheetStop.fraction(1.01), throwsArgumentError);
    expect(SheetStop.fraction(1), SheetStop.full);

    for (final value in [
      const NavigationPresentation.sheet(stops: []),
      const NavigationPresentation.sheet(initialStop: SheetStop.full),
      const NavigationPresentation.sheet(
        stops: [SheetStop.content],
        initialStop: SheetStop.full,
      ),
      const NavigationPresentation.sheet(
        stops: [SheetStop.full, SheetStop.full],
      ),
      NavigationPresentation.sheet(
        stops: const [SheetStop.full],
        ios: IOSSheetOptions(initialDetent: IOSSheetDetent.large),
      ),
      NavigationPresentation.sheet(
        stops: const [SheetStop.full],
        android: AndroidSheetOptions(initialState: AndroidSheetState.expanded),
      ),
    ]) {
      expect(() => snapshotNavigationPresentation(value), throwsArgumentError);
    }
  });

  test(
    'explicit native geometry overrides retain the other platform options',
    () {
      final value = NavigationPresentation.sheet(
        stops: const [SheetStop.content, SheetStop.full],
        initialStop: SheetStop.full,
        ios: IOSSheetOptions(
          detents: [IOSSheetDetent.medium],
          dismissible: false,
        ),
        android: AndroidSheetOptions(
          useSharedStops: false,
          initialState: AndroidSheetState.collapsed,
        ),
      );
      expect(snapshotNavigationPresentation(value), value);

      final unusedOverride = NavigationPresentation.sheet(
        android: AndroidSheetOptions(useSharedStops: false),
      );
      expect(
        () => snapshotNavigationPresentation(unusedOverride),
        throwsArgumentError,
      );
    },
  );
}
