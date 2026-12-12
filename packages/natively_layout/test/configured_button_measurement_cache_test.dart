import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

const _context = ConfiguredButtonMeasurementContext(
  platform: 1,
  mappingVersion: 1,
  metricContextSerial: 7,
  density: 2,
  locale: 'en',
  resourceIdentity: 'r',
);

ConfiguredButtonMeasurementRequest _request({
  ConfiguredButtonMeasurementContext context = _context,
  String title = 'Continue',
  String? fontFamily,
  double fontSize = 14,
  FontWeight weight = FontWeight.normal,
  FontStyle style = FontStyle.normal,
  double scale = 1,
  int direction = 1,
  int alignment = 0,
  double minWidth = 0,
  double maxWidth = double.infinity,
  double minHeight = 0,
  double maxHeight = double.infinity,
  int brightness = 1,
}) => ConfiguredButtonMeasurementRequest(
  context: context,
  title: title,
  fontFamily: fontFamily,
  fontSize: fontSize,
  fontWeight: weight,
  fontStyle: style,
  textScaleFactor: scale,
  direction: direction,
  alignment: alignment,
  minWidth: minWidth,
  maxWidth: maxWidth,
  minHeight: minHeight,
  maxHeight: maxHeight,
  brightness: brightness,
);

void main() {
  test('body preferred dimensions are independent cache inputs', () {
    const context = ConfiguredButtonMeasurementContext(
      platform: 1,
      mappingVersion: 9,
      metricContextSerial: 7,
      density: 2,
      locale: 'en',
      resourceIdentity: 'r',
      appBarSubtreeVersion: 2,
    );
    ConfiguredButtonMeasurementRequest composed(double width, double height) =>
        ConfiguredButtonMeasurementRequest(
          context: context,
          title: '',
          family: 2,
          preferredContentWidth: width,
          preferredContentHeight: height,
        );
    final native = _Service();
    final service = CachedIntrinsicMeasurementService(delegate: native);
    final requests = [composed(32, 24), composed(40, 24), composed(32, 30)];
    service.measureButtonBatch(requests);
    expect(service.cache.count, 3);
    expect(native.buttonCalls, 1);
    service.measureButtonBatch([
      composed(32, 24),
      composed(40, 24),
      composed(32, 30),
    ]);
    expect(native.buttonCalls, 1);
    expect(requests.toSet().length, 3);
    expect(() => composed(double.infinity, 24).validate(), throwsArgumentError);
  });

  test(
    'disjoint keys preserve legacy height equality and every admitted metric input',
    () {
      final base = _request();
      final variants = [
        _request(title: 'Next'),
        _request(fontFamily: 'Arial'),
        _request(fontSize: 28),
        _request(weight: FontWeight.bold),
        _request(style: FontStyle.italic),
        _request(scale: 2),
        _request(direction: 0),
        _request(alignment: 2),
        _request(minWidth: 5),
        _request(maxWidth: 20),
        _request(minHeight: 5),
        _request(maxHeight: 12),
        for (final context in [
          const ConfiguredButtonMeasurementContext(
            platform: 2,
            mappingVersion: 1,
            metricContextSerial: 7,
            density: 2,
            locale: 'en',
            resourceIdentity: 'r',
          ),
          const ConfiguredButtonMeasurementContext(
            platform: 1,
            mappingVersion: 2,
            metricContextSerial: 7,
            density: 2,
            locale: 'en',
            resourceIdentity: 'r',
          ),
          const ConfiguredButtonMeasurementContext(
            platform: 1,
            mappingVersion: 1,
            metricContextSerial: 8,
            density: 2,
            locale: 'en',
            resourceIdentity: 'r',
          ),
          const ConfiguredButtonMeasurementContext(
            platform: 1,
            mappingVersion: 1,
            metricContextSerial: 7,
            density: 3,
            locale: 'en',
            resourceIdentity: 'r',
          ),
          const ConfiguredButtonMeasurementContext(
            platform: 1,
            mappingVersion: 1,
            metricContextSerial: 7,
            density: 2,
            locale: 'fr',
            resourceIdentity: 'r',
          ),
          const ConfiguredButtonMeasurementContext(
            platform: 1,
            mappingVersion: 1,
            metricContextSerial: 7,
            density: 2,
            locale: 'en',
            resourceIdentity: 'other',
          ),
        ])
          _request(context: context),
      ];
      expect(variants.every((value) => value != base), isTrue);
      expect(base, _request(brightness: 0));
      expect(base.hashCode, _request(brightness: 0).hashCode);
      expect(base == const MeasurementRequest(content: 'Continue'), isFalse);
      expect(
        const MeasurementRequest(content: 'Continue', maxHeight: 10),
        const MeasurementRequest(content: 'Continue', maxHeight: 20),
      );
    },
  );

  test(
    'one LRU deduplicates misses, shares eviction and never queries context on hits',
    () {
      final delegate = _Service();
      final service = CachedIntrinsicMeasurementService(
        delegate: delegate,
        cache: MeasurementCache(maxEntries: 2),
      );
      final request = _request();
      expect(
        service
            .measureButtonBatch([request, request])
            .map((value) => value.size),
        [const Size(82.5, 31), const Size(82.5, 31)],
      );
      expect(delegate.buttonCalls, 1);
      service.measure(const MeasurementRequest(content: 'label'));
      service.measureButton(_request(brightness: 0));
      expect(delegate.buttonCalls, 1);
      expect(delegate.contextCalls, 0);
      service.measureButton(_request(title: 'Next'));
      expect(service.cache.count, 2);
      expect(
        service.cache.contains(const MeasurementRequest(content: 'label')),
        isFalse,
      );
      expect(service.cache.contains(request), isTrue);
      service.cache.clear();
      expect(service.cache.count, 0);
    },
  );

  test(
    'one invalid miss publishes none, preserving an earlier valid entry',
    () {
      final delegate = _Service();
      final service = CachedIntrinsicMeasurementService(delegate: delegate);
      final retained = _request(title: 'retained');
      service.measureButton(retained);
      delegate.invalid = true;
      expect(
        () => service.measureButtonBatch([
          _request(title: 'new'),
          _request(title: 'bad'),
        ]),
        throwsStateError,
      );
      expect(service.cache.count, 1);
      expect(service.cache.contains(retained), isTrue);
      expect(service.cache.contains(_request(title: 'new')), isFalse);
      expect(service.cache.contains(_request(title: 'bad')), isFalse);
    },
  );

  test(
    'Dart constrains native preferred information in both axes without another query',
    () {
      const raw = Size(82.5, 31);
      expect(
        const BoxConstraints.tightFor(width: 20, height: 12).constrain(raw),
        const Size(20, 12),
      );
      expect(
        const BoxConstraints(maxWidth: 24, maxHeight: 16).constrain(raw),
        const Size(24, 16),
      );
      expect(
        const BoxConstraints(minWidth: 180, minHeight: 60).constrain(raw),
        const Size(180, 60),
      );
      expect(const BoxConstraints().constrain(raw), raw);
    },
  );

  test('text-only services explicitly reject nonempty button operations', () {
    final service = FakeIntrinsicMeasurementService();
    expect(service.measureButtonBatch([]), isEmpty);
    expect(() => service.measureButton(_request()), throwsUnsupportedError);
    expect(() => service.queryButtonContext(), throwsUnsupportedError);
  });
}

class _Service extends IntrinsicMeasurementService {
  int buttonCalls = 0;
  int contextCalls = 0;
  bool invalid = false;

  @override
  ConfiguredButtonMeasurementContext queryButtonContext() {
    contextCalls++;
    return _context;
  }

  @override
  List<MeasurementResult> measureButtonBatch(
    List<ConfiguredButtonMeasurementRequest> requests,
  ) {
    buttonCalls++;
    return [
      for (final request in requests)
        MeasurementResult(
          size: invalid && request.title == 'bad'
              ? const Size(double.nan, 31)
              : const Size(82.5, 31),
        ),
    ];
  }

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      const MeasurementResult(size: Size(12, 10));

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList();
}
