import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  test('omitted and empty options preserve the const native default', () {
    const omitted = NavigationPresentation.sheet();

    expect(omitted.hasOptions, isFalse);
    expect(
      NavigationPresentation.sheet(
        ios: IOSSheetOptions(),
        android: AndroidSheetOptions(),
      ),
      omitted,
    );
  });

  test('Android options own their immutable stop list and opening choice', () {
    final stops = [
      AndroidSheetStop.height(120),
      AndroidSheetStop.fraction(0.5),
      AndroidSheetStop.full,
    ];
    final options = AndroidSheetOptions(stops: stops, initialStop: stops[1]);
    final equivalent = AndroidSheetOptions(
      stops: [
        AndroidSheetStop.height(120),
        AndroidSheetStop.fraction(0.5),
        AndroidSheetStop.fraction(1),
      ],
      initialStop: AndroidSheetStop.fraction(0.5),
    );
    stops.clear();

    expect(options, equivalent);
    expect(options.hashCode, equivalent.hashCode);
    expect(options.stops, hasLength(3));
    expect(() => options.stops!.clear(), throwsUnsupportedError);
    expect(
      AndroidSheetOptions(stops: options.stops, initialStop: .full),
      isNot(options),
    );
  });

  test(
    'invalid Android positions and conflicting native geometry fail locally',
    () {
      expect(
        () => AndroidSheetStop.height(double.infinity),
        throwsArgumentError,
      );
      expect(() => AndroidSheetStop.height(-1), throwsArgumentError);
      expect(() => AndroidSheetStop.fraction(0), throwsArgumentError);
      expect(() => AndroidSheetStop.fraction(1.01), throwsArgumentError);
      expect(AndroidSheetStop.fraction(1), AndroidSheetStop.full);

      for (final stops in <List<AndroidSheetStop>>[
        [],
        [.full, .full],
        [.full, AndroidSheetStop.fraction(0.5)],
        [.content, AndroidSheetStop.height(120)],
        [AndroidSheetStop.height(200), AndroidSheetStop.height(120)],
        [
          AndroidSheetStop.height(120),
          AndroidSheetStop.height(240),
          AndroidSheetStop.fraction(0.5),
          .full,
        ],
      ]) {
        expect(() => AndroidSheetOptions(stops: stops), throwsArgumentError);
      }
      expect(
        () => AndroidSheetOptions(initialStop: .full),
        throwsArgumentError,
      );
      expect(
        () => AndroidSheetOptions(stops: const [.content], initialStop: .full),
        throwsArgumentError,
      );
      expect(
        () =>
            AndroidSheetOptions(stops: const [.full], initialState: .expanded),
        throwsArgumentError,
      );
      expect(
        () => AndroidSheetOptions(stops: const [.full], maxHeight: 300),
        throwsArgumentError,
      );
    },
  );

  test(
    'each platform can configure positions and initial selection independently',
    () {
      final ios = IOSSheetOptions(
        detents: const [.content, .large],
        initialDetent: .content,
      );
      final android = AndroidSheetOptions(
        stops: [AndroidSheetStop.fraction(0.5), AndroidSheetStop.full],
        initialStop: .full,
      );

      expect(NavigationPresentation.sheet(ios: ios).hasOptions, isTrue);
      expect(NavigationPresentation.sheet(android: android).hasOptions, isTrue);
      expect(NavigationPresentation.sheet(ios: ios, android: android).ios, ios);
      expect(
        NavigationPresentation.sheet(ios: ios, android: android).android,
        android,
      );
      expect(
        NavigationPresentation.sheet(
          ios: IOSSheetOptions(initialDetent: .large),
          android: android,
        ).ios!.initialDetent,
        IOSSheetDetent.large,
      );
      expect(
        NavigationPresentation.sheet(
          ios: ios,
          android: AndroidSheetOptions(initialState: .expanded),
        ).android!.initialState,
        AndroidSheetState.expanded,
      );
    },
  );

  test(
    'iOS content is an independent custom detent with ordered admission',
    () {
      expect(IOSSheetOptions(detents: const [.content]).detents, [
        IOSSheetDetent.content,
      ]);
      for (final detents in const <List<IOSSheetDetent>>[
        [.large, .content],
        [.content, .content],
        [.content, .medium],
      ]) {
        expect(() => IOSSheetOptions(detents: detents), throwsArgumentError);
      }
      expect(
        () => IOSSheetOptions(initialDetent: .content),
        throwsArgumentError,
      );
      expect(
        IOSSheetOptions(
          detents: [IOSSheetDetent.height('content', 180)],
        ).detents,
        [IOSSheetDetent.height('content', 180)],
      );
    },
  );
}
