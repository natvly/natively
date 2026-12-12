import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

const _context = ConfiguredButtonMeasurementContext(
  platform: 2,
  mappingVersion: 3,
  nativeButtonTypographyVersion: 1,
  nativeButtonIconMetricsVersion: 1,
  metricContextSerial: 7,
  density: 2,
  locale: 'en',
  resourceIdentity: 'native',
);

class _Native extends IntrinsicMeasurementService {
  final calls = <List<ConfiguredButtonMeasurementRequest>>[];
  bool invalid = false;
  @override
  MeasurementResult measure(MeasurementRequest request) =>
      throw UnimplementedError();
  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      throw UnimplementedError();
  @override
  List<MeasurementResult> measureButtonBatch(
    List<ConfiguredButtonMeasurementRequest> requests,
  ) {
    calls.add(List.of(requests));
    return [
      for (var i = 0; i < requests.length; i++)
        MeasurementResult(
          size: Size(80, invalid && i == requests.length - 1 ? double.nan : 48),
        ),
    ];
  }
}

ConfiguredButtonMeasurementRequest _request({
  double? size,
  double? gap,
  double scale = 1,
  int brightness = 1,
}) => ConfiguredButtonMeasurementRequest(
  context: _context,
  typographyVersion: 1,
  iconMetricsVersion: 1,
  title: 'Save',
  fontSize: 0,
  fontWeight: null,
  fontStyle: null,
  brightness: brightness,
  iconTag: 2,
  iconSize: size,
  iconGap: gap,
  iconSizeScale: scale,
);
void main() {
  test(
    'native icon absence, explicit metrics, scaling and theme have distinct keys',
    () {
      final native = _Native();
      final cache = CachedIntrinsicMeasurementService(delegate: native);
      final inputs = [
        _request(),
        _request(size: 0),
        _request(size: 30),
        _request(gap: 0),
        _request(scale: 2),
        _request(brightness: 0),
      ];
      expect(inputs.toSet().length, inputs.length);
      cache.measureButtonBatch([...inputs, inputs.first]);
      expect(native.calls.single, inputs);
      cache.measureButtonBatch(inputs);
      expect(native.calls.length, 1);
    },
  );
  test('failed miss batch publishes no optional-icon cache entries', () {
    final native = _Native()..invalid = true;
    final cache = CachedIntrinsicMeasurementService(delegate: native);
    final inputs = [_request(), _request(size: 30)];
    expect(() => cache.measureButtonBatch(inputs), throwsStateError);
    expect(cache.cache.count, 0);
    native.invalid = false;
    cache.measureButtonBatch(inputs);
    expect(native.calls.length, 2);
    expect(cache.cache.count, 2);
  });
}
