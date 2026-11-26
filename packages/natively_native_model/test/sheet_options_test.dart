import 'package:natively_native_model/src/sheet_options.dart';
import 'package:test/test.dart';

void main() {
  test('detents copy input and compare by value', () {
    final input = [IOSSheetDetent.medium, IOSSheetDetent.large];
    final a = IOSSheetOptions(
      detents: input,
      initialDetent: IOSSheetDetent.large,
    );
    input.clear();
    expect(a.detents, [IOSSheetDetent.medium, IOSSheetDetent.large]);
    expect(
      a,
      IOSSheetOptions(
        detents: [IOSSheetDetent.medium, IOSSheetDetent.large],
        initialDetent: IOSSheetDetent.large,
      ),
    );
    expect(() => a.detents!.clear(), throwsUnsupportedError);
  });

  test('invalid or unresolved detents fail before native work', () {
    expect(() => IOSSheetOptions(detents: []), throwsArgumentError);
    expect(
      () => IOSSheetOptions(initialDetent: IOSSheetDetent.medium),
      throwsArgumentError,
    );
    expect(
      () => IOSSheetOptions(
        detents: [IOSSheetDetent.large, IOSSheetDetent.medium],
      ),
      throwsArgumentError,
    );
    expect(() => IOSSheetDetent.height('medium', 100), throwsArgumentError);
    expect(
      () => IOSSheetDetent.height('short', double.nan),
      throwsArgumentError,
    );
    expect(() => IOSSheetDetent.fraction('short', 1.1), throwsArgumentError);
    expect(
      () => IOSSheetOptions(
        detents: [
          IOSSheetDetent.height('a', 200),
          IOSSheetDetent.height('b', 100),
        ],
      ),
      throwsArgumentError,
    );
  });

  test(
    'adaptive custom ordering admits one family and rejects ambiguous mixtures',
    () {
      expect(
        IOSSheetOptions(
          detents: [
            IOSSheetDetent.fraction('short', .2),
            IOSSheetDetent.fraction('tall', .8),
            IOSSheetDetent.large,
          ],
        ).detents,
        hasLength(3),
      );
      expect(
        () => IOSSheetOptions(
          detents: [
            IOSSheetDetent.medium,
            IOSSheetDetent.height('custom', 600),
          ],
        ),
        throwsArgumentError,
      );
      expect(
        () => IOSSheetOptions(
          detents: [
            IOSSheetDetent.fraction('a', .2),
            IOSSheetDetent.height('b', 600),
          ],
        ),
        throwsArgumentError,
      );
    },
  );

  test('Android contradictions fail clearly', () {
    expect(
      () => AndroidSheetOptions(initialState: AndroidSheetState.halfExpanded),
      throwsArgumentError,
    );
    expect(
      () => AndroidSheetOptions(halfExpandedRatio: .5),
      throwsArgumentError,
    );
    expect(
      () =>
          AndroidSheetOptions(dismissible: false, dismissOnTouchOutside: true),
      throwsArgumentError,
    );
    expect(
      () => AndroidSheetOptions(dismissible: false, skipCollapsed: true),
      throwsArgumentError,
    );
    expect(
      () => AndroidSheetOptions(maxWidth: double.infinity),
      throwsArgumentError,
    );
    expect(() => AndroidSheetOptions(peekHeight: -2), throwsArgumentError);
    expect(
      AndroidSheetOptions(
        peekHeight: AndroidSheetOptions.peekHeightAuto,
      ).peekHeight,
      -1,
    );
  });

  test('omission is distinct from explicit native configuration', () {
    expect(IOSSheetOptions().isEmpty, isTrue);
    expect(AndroidSheetOptions().isEmpty, isTrue);
    expect(IOSSheetOptions(prefersGrabberVisible: false).isEmpty, isFalse);
    expect(AndroidSheetOptions(draggable: true).isEmpty, isFalse);
  });
}
