import 'dart:ffi';
import 'dart:typed_data';

import 'package:natively/natively.dart';
import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

class _NoopBindings implements NativelyFfiBindings {
  @override
  int Function()? get colorVersion => null;

  @override
  NativeResolveColorFn? get resolveColor => null;

  @override
  int Function()? get lazyRangePreparationAbiVersion => null;

  @override
  void Function(Pointer<NativeFunction<NativePrepareVisibleRange>>)?
  get setLazyRangePreparer => null;

  @override
  int Function()? get styledButtonMeasurementAbiVersion => null;

  @override
  int Function()? get contentButtonMeasurementAbiVersion => null;

  @override
  int Function()? get nativeButtonTypographyAbiVersion => null;

  @override
  int Function()? get nativeButtonIconMetricsAbiVersion => null;

  @override
  int Function()? get labelButtonVariantsAbiVersion => null;

  @override
  int Function()? get appBarButtonHostingAbiVersion => null;

  @override
  int Function()? get appBarContentAbiVersion => null;

  @override
  int Function()? get appBarPaintVersion => null;

  @override
  int Function()? get appBarEdgeSurfaceVersion => null;

  @override
  int Function()? get appBarStatusIconVersion => null;

  @override
  int Function()? get iosGlassVersion => null;

  @override
  int Function()? get iosGlassMorphVersion => null;

  @override
  int Function()? get glassFallbackVersion => null;

  @override
  int Function()? get appBarSearchAbiVersion => null;

  @override
  int Function()? get appBarSubtreeAbiVersion => null;

  @override
  int Function()? get appBarMenuAbiVersion => null;

  @override
  int Function()? get decorationImageStretchVersion => null;

  @override
  int Function()? get nativeImageAbiVersion => null;

  @override
  int Function()? get paragraphMetricsVersion => null;

  @override
  int Function()? get textParagraphOptionsVersion => null;

  @override
  int Function()? get circularProgressAbiVersion => null;

  @override
  int Function()? get passiveAppBarActionsAbiVersion => null;

  @override
  int Function()? get appBarSearchPlacementVersion => null;
  @override
  int Function()? get appBarSearchEntryVersion => null;

  @override
  int Function()? get nativeThemeAbiVersion => null;

  @override
  int Function()? get navigationArtworkVersion => null;

  @override
  int Function()? get platformSheetOptionsVersion => null;

  @override
  int Function()? get navigationBarOptionsVersion => null;

  @override
  int Function()? get iosNavigationBarAppearanceVersion => null;
  @override
  int Function()? get iosStandalonePersistentSearchVersion => null;
  @override
  int Function()? get iosNavigationBarBadgeAppearanceVersion => null;

  @override
  int Function()? get detachedSearchVersion => null;

  @override
  int Function()? get scrollKeyboardDismissalVersion => null;

  @override
  int Function()? get scrollPagingVersion => null;

  @override
  int Function()? get listSectionHeadingVersion => null;

  @override
  int Function()? get listTileVersion => null;

  @override
  int Function()? get groupedListAppBarVersion => null;

  @override
  int Function()? get switchVersion => null;

  @override
  int Function()? get sliderVersion => null;

  @override
  int Function()? get linearProgressVersion => null;

  @override
  int Function()? get segmentedButtonVersion => null;

  @override
  int Function()? get refreshIndicatorVersion => null;

  @override
  int Function()? get timePickerVersion => null;

  @override
  int Function()? get datePickerVersion => null;

  @override
  int Function()? get floatingDialogVersion => null;
  @override
  int Function()? get stockDialogVersion => null;

  @override
  int Function()? get searchScrollPolicyVersion => null;

  @override
  int Function()? get ordinaryScrollIndicatorVersion => null;

  @override
  int Function()? get contentInsetAdjustmentVersion => null;

  @override
  int Function()? get groupedListScrollIndicatorVersion => null;

  @override
  int Function()? get searchResultsReleasePublication => null;

  @override
  int Function()? get appBarSearchResultsLifecycleVersion => null;

  @override
  int Function()? get staticAppBarMeasurementAbiVersion => null;

  @override
  int Function()? get measurementAbiVersion => null;

  @override
  int Function()? get supportsScopedRetirement =>
      () => 1;

  @override
  int Function()? get supportsZeroEditNavigation =>
      () => 1;

  @override
  int Function() get abiVersion =>
      () => 1;

  @override
  int Function(Pointer<Uint8> bytes, int length) get applyMutations =>
      (_, _) => 0;

  @override
  int Function(Pointer<Uint8> bytes, int length, int oldRoot)?
  get applyDetachedOrdinaryRemoval => null;

  @override
  void Function(Pointer<NativeFunction<NativeEventCallback>> callback)
  get registerEventDispatcher => (_) {};

  @override
  void Function(Pointer<Void> hostView) get setRootView => (_) {};

  @override
  int Function(int nodeId) get mountContentRoot =>
      (_) => 0;

  @override
  void Function() get reset => () {};

  @override
  int Function() get navigationEpoch =>
      () => 1;

  @override
  Pointer<Void> Function(int nodeId) get getView =>
      (_) => nullptr;

  @override
  int Function() get viewCount =>
      () => 0;

  @override
  int Function(int nodeId, Pointer<Char> eventType) get triggerEvent =>
      (_, _) => 0;

  @override
  int Function()? get isHostReady =>
      () => 1;

  @override
  bool Function()? get isMainThread =>
      () => true;

  @override
  NativeMeasureTextWithDiagnosticsFn? get measureTextWithDiagnostics => null;

  @override
  NativeMeasureTextFn? get measureText =>
      (request, requestLength, response, capacity, responseLength) {
        final requestBytes = request.asTypedList(requestLength);
        final requestData = ByteData.sublistView(requestBytes);
        final count = requestData.getUint32(8, Endian.little);
        final resultLength = 16 + count * 28;
        if (capacity < resultLength) return -2;
        final result = ByteData(resultLength)
          ..setUint32(0, 0x5254414E, Endian.little)
          ..setUint32(4, requestData.getUint32(4, Endian.little), Endian.little)
          ..setUint32(8, count, Endian.little)
          ..setUint32(12, count * 28, Endian.little);
        for (var index = 0; index < count; index++) {
          final offset = 16 + index * 28;
          result
            ..setFloat64(offset, 10, Endian.little)
            ..setFloat64(offset + 8, 20, Endian.little)
            ..setFloat64(offset + 16, 15, Endian.little)
            ..setInt32(offset + 24, 0, Endian.little);
        }
        response
            .asTypedList(resultLength)
            .setAll(0, result.buffer.asUint8List());
        responseLength.value = resultLength;
        return 0;
      };

  @override
  NativeGetEnvironmentFn? get getEnvironment => null;

  @override
  NativeGetEnvironmentFn? get getSystemColorSchemes => null;

  @override
  String? querySystemColorSchemes() => null;

  @override
  NativeEnvironmentSnapshot? queryEnvironment() => null;

  @override
  void Function(int commits, int materialized)? get reportMetrics => null;

  @override
  void Function()? get requestRuntimeFrame => null;

  @override
  NativeClipboardSetTextFn? get clipboardSetText => null;

  @override
  NativeClipboardGetTextFn? get clipboardGetText => null;

  @override
  NativeClipboardHasTextFn? get clipboardHasText => null;
}

void main() {
  test(
    'progress bridge forwards native options and canonical UIKit activity',
    () {
      for (final platform in [1, 2]) {
        final bindings = _ProgressBindings();
        final service = FfiMeasurementService(bindings: bindings);
        final context = ConfiguredButtonMeasurementContext(
          platform: platform,
          mappingVersion: platform == 1 ? 1 : 3,
          metricContextSerial: 7,
          density: 2,
          locale: 'en',
          resourceIdentity: 'r',
          circularProgressVersion: 2,
        );
        final request = ProgressIndicatorMeasurementRequest(
          context: context,
          determinate: true,
          strokeWidth: 3,
          trackGap: 2,
          androidVariant: platform == 2 ? 2 : 0,
          iosStyle: platform == 1 ? 2 : 0,
        );
        expect(service.measureProgress(request).size, const Size(48, 48));

        // Independent ADR-0046 offsets, with R+L=3 and a 16-byte header.
        final bytes = bindings.requests.single;
        final data = ByteData.sublistView(bytes);
        expect(data.getUint32(4, Endian.little), 22);
        expect(data.getUint32(24, Endian.little), 2);
        expect(data.getUint8(53), platform == 2 ? 1 : 0);
        expect(data.getUint32(55, Endian.little), platform == 2 ? 3 : 0);
        expect(data.getFloat64(59, Endian.little), platform == 2 ? 3 : 0);
        expect(data.getFloat64(67, Endian.little), platform == 2 ? 2 : 0);
        expect(
          bytes.sublist(bytes.length - 4),
          platform == 2 ? [2, 0, 0, 0] : [0, 2, 0, 0],
        );

        expect(
          () => service.measureProgressBatch([
            request,
            ProgressIndicatorMeasurementRequest(
              context: context,
              strokeWidth: 0,
            ),
          ]),
          throwsArgumentError,
        );
        expect(
          bindings.requests,
          hasLength(1),
          reason: 'Validate before crossing',
        );
      }
    },
  );

  test(
    'typed button mapping and shared cache hits have no native query crossing',
    () {
      final bindings = _ButtonBindings();
      final service = FfiMeasurementService(bindings: bindings);
      final cache = CachedIntrinsicMeasurementService(delegate: service);
      const context = ConfiguredButtonMeasurementContext(
        platform: 1,
        mappingVersion: 1,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'r',
      );
      const request = ConfiguredButtonMeasurementRequest(
        context: context,
        title: '',
        minWidth: 2,
        maxWidth: 80,
        minHeight: 3,
        maxHeight: 90,
      );
      expect(cache.measureButton(request).size, const Size(82.5, 31));
      expect(cache.measureButton(request).size, const Size(82.5, 31));
      expect(bindings.requests, hasLength(1));
      expect(service.transport.contextQueryCount, 0);
      expect(service.nativeCrossingCount, 1);
      expect(service.measuredLeafCount, 1);
      // Independently recorded complete ADR-0037 record, including all four bounds.
      const golden =
          '4e41544d030000000100000067000000'
          '670000000100000001000100010000000700000000000000'
          '0100720200656e0000000000000040000000000000000000002c40'
          '9001000100000000000000000000f03f0000000000000040'
          '00000000000054400000000000000840000000000080564001000000';
      expect(bindings.requests.single, _fixtureBytes(golden));
      const unbounded = ConfiguredButtonMeasurementRequest(
        context: context,
        title: '',
      );
      cache.measureButton(unbounded);
      final bytes = ByteData.sublistView(bindings.requests.last);
      expect(bytes.getFloat64(16 + 72 + 3, Endian.little), -1);
      expect(bytes.getFloat64(16 + 88 + 3, Endian.little), -1);
      expect(service.transport.contextQueryCount, 0);
      expect(service.nativeCrossingCount, 2);
    },
  );

  test(
    'v15 AppBar optional content uses synchronous cached service without button capability promotion',
    () {
      final bindings = _AppBarBindings()..capability = 3;
      final service = FfiMeasurementService(bindings: bindings);
      final cache = CachedIntrinsicMeasurementService(delegate: service);
      const context = ConfiguredButtonMeasurementContext(
        platform: 2,
        mappingVersion: 3,
        appBarContentVersion: 1,
        staticAppBarMeasurementVersion: 3,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'r',
      );
      final request = StaticAppBarMeasurementRequest(
        context: context,
        width: 260,
        presentation: 2,
        title: 'Docs',
        subtitlePresent: true,
        subtitle: 'Sub',
        subtitleDirection: 2,
        compactAlignment: 2,
      );
      expect(
        cache.measureAppBarBatch([request, request]).map((r) => r.size.height),
        [154, 154],
      );
      expect(cache.measureAppBar(request).size.height, 154);
      expect(bindings.requests, hasLength(1));
      expect(
        ByteData.sublistView(
          bindings.requests.single,
        ).getUint32(4, Endian.little),
        15,
      );
      expect(service.nativeCrossingCount, 1);
      expect(service.transport.contextQueryCount, 0);
      expect(context.mappingVersion, 3);
      expect(context.nativeButtonTypographyVersion, 0);
      expect(context.nativeButtonIconMetricsVersion, 0);
    },
  );

  test(
    'static AppBar uses a separate capability, synchronous misses and cache',
    () {
      final bindings = _AppBarBindings();
      final service = FfiMeasurementService(bindings: bindings);
      final cache = CachedIntrinsicMeasurementService(delegate: service);
      const context = ConfiguredButtonMeasurementContext(
        nativeButtonTypographyVersion: 1,
        nativeButtonIconMetricsVersion: 1,
        platform: 2,
        mappingVersion: 3,
        staticAppBarMeasurementVersion: 1,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'r',
      );
      final request = StaticAppBarMeasurementRequest(
        context: context,
        width: 260,
        presentation: 2,
        title: 'Docs',
      );
      expect(
        cache.measureAppBarBatch([request, request]).map((r) => r.size.height),
        [154, 154],
      );
      expect(cache.measureAppBar(request).size, const Size(260, 154));
      expect(bindings.requests, hasLength(1));
      expect(service.nativeCrossingCount, 1);
      expect(service.transport.contextQueryCount, 0);
      expect(
        ByteData.sublistView(
          bindings.requests.single,
        ).getUint32(4, Endian.little),
        12,
      );
      expect(
        () => service.transport.measureButtonBatch([
          const NativeConfiguredButtonRequest(
            context: NativeConfiguredButtonContext(
              platform: 2,
              mappingVersion: 10,
              staticAppBarMeasurementVersion: 1,
              metricContextSerial: 7,
              density: 2,
              locale: 'en',
              resourceIdentity: 'r',
            ),
            title: 'Save',
          ),
        ]),
        throwsUnsupportedError,
      );
      expect(bindings.requests, hasLength(1));
      bindings.capability = 0;
      expect(() => service.measureAppBar(request), throwsUnsupportedError);
      expect(bindings.requests, hasLength(1));
    },
  );

  group('FfiMeasurementService admitted measurement contract', () {
    late FfiMeasurementService service;

    setUp(() {
      service = FfiMeasurementService(bindings: _NoopBindings());
    });

    test('fails loudly for unadmitted production measurement inputs', () {
      final unsupported = <MeasurementRequest>[
        const MeasurementRequest(content: 'x', lineHeight: 1.2),
        const MeasurementRequest(content: 'x', wrappingMode: 'ellipsis'),
        const MeasurementRequest(
          content: 'x',
          maxWidth: 100,
          maxLines: 1,
          wrappingMode: 'noWrap',
        ),
        const MeasurementRequest(content: 'x', locale: 'en-NG'),
        const MeasurementRequest(
          content: 'x',
          properties: {'letterSpacing': 1.0},
        ),
      ];

      for (final request in unsupported) {
        expect(
          () => service.measure(request),
          throwsA(isA<UnsupportedError>()),
          reason:
              '$request must not be silently accepted by the admitted measurement surface',
        );
      }
    });

    test('rejects non-positive finite maxLines', () {
      for (final maxLines in const [0, -1]) {
        expect(
          () => service.measure(
            MeasurementRequest(content: 'x', maxLines: maxLines),
          ),
          throwsArgumentError,
        );
      }
    });

    test('admits native wrap and finite-line requests', () {
      expect(
        service
            .measure(
              const MeasurementRequest(
                content: 'single line',
                maxWidth: double.infinity,
                maxLines: 1,
                wrappingMode: 'noWrap',
              ),
            )
            .size,
        const Size(10, 20),
      );
      expect(
        service
            .measure(
              const MeasurementRequest(
                content: 'wrapping text',
                maxWidth: 100,
                wrappingMode: 'wrap',
              ),
            )
            .size,
        const Size(10, 20),
      );
      expect(
        service
            .measure(
              const MeasurementRequest(
                content: 'one\ntwo\nthree\nfour',
                maxWidth: 100,
                maxLines: 3,
                wrappingMode: 'wrap',
              ),
            )
            .size,
        const Size(10, 20),
      );
    });
  });
}

Uint8List _fixtureBytes(String hex) => Uint8List.fromList([
  for (var index = 0; index < hex.length; index += 2)
    int.parse(hex.substring(index, index + 2), radix: 16),
]);

class _ProgressBindings extends _NoopBindings {
  final requests = <Uint8List>[];

  @override
  int Function() get circularProgressAbiVersion =>
      () => 2;

  @override
  NativeMeasureTextFn get measureText =>
      (request, length, response, capacity, outLength) {
        requests.add(Uint8List.fromList(request.asTypedList(length)));
        final fixture = _fixtureBytes(
          '4e415452160000000100000034000000'
          '34000000040000000000000000000000000048400000000000004840'
          '000000000000000000000000000000000700000000000000',
        );
        response.asTypedList(fixture.length).setAll(0, fixture);
        outLength.value = fixture.length;
        return 0;
      };
}

class _ButtonBindings extends _NoopBindings {
  final List<Uint8List> requests = [];

  @override
  int Function() get measurementAbiVersion =>
      () => 3;

  @override
  NativeMeasureTextFn get measureText =>
      (request, length, response, capacity, outLength) {
        requests.add(Uint8List.fromList(request.asTypedList(length)));
        final fixture = _fixtureBytes(
          '4e415452030000000100000034000000'
          '3400000001000000000000000000000000a054400000000000003f40'
          '000000000000000000000000000000000700000000000000',
        );
        response.asTypedList(fixture.length).setAll(0, fixture);
        outLength.value = fixture.length;
        return 0;
      };
}

class _AppBarBindings extends _NoopBindings {
  final requests = <Uint8List>[];
  int capability = 1;

  @override
  int Function() get measurementAbiVersion =>
      () => 3;

  @override
  int Function() get contentButtonMeasurementAbiVersion =>
      () => 5;

  @override
  int Function() get staticAppBarMeasurementAbiVersion =>
      () => capability;

  @override
  NativeMeasureTextFn
  get measureText => (request, length, response, capacity, outLength) {
    requests.add(Uint8List.fromList(request.asTypedList(length)));
    final fixture = _fixtureBytes(
      '4e4154520c000000010000003400000034000000030000000000000000000000004070400000000000406340000000000000000000000000000000000700000000000000',
    );
    ByteData.sublistView(fixture).setUint32(
      4,
      ByteData.sublistView(
        request.asTypedList(length),
      ).getUint32(4, Endian.little),
      Endian.little,
    );
    response.asTypedList(fixture.length).setAll(0, fixture);
    outLength.value = fixture.length;
    return 0;
  };
}
