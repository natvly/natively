import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

const _context = ConfiguredButtonMeasurementContext(
  platform: 2,
  mappingVersion: 3,
  nativeButtonTypographyVersion: 1,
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
  FontWeight? weight,
  FontStyle? style,
  double size = 0,
  int brightness = 1,
  List<TextRunMetrics> runs = const [],
}) => ConfiguredButtonMeasurementRequest(
  context: _context,
  typographyVersion: 1,
  title: 'Save',
  fontSize: size,
  fontWeight: weight,
  fontStyle: style,
  brightness: brightness,
  titleMode: runs.isEmpty ? 0 : 1,
  spans: runs,
);
void main() {
  test(
    'native absence, explicit fields, runs and brightness have distinct metric keys',
    () {
      final native = _Native();
      final cache = CachedIntrinsicMeasurementService(delegate: native);
      final inputs = [
        _request(),
        _request(weight: FontWeight.w400),
        _request(weight: FontWeight.w700),
        _request(style: FontStyle.normal),
        _request(size: 14),
        _request(brightness: 0),
        _request(
          runs: [
            const TextRunMetrics(
              start: 0,
              end: 4,
              fontSize: 0,
              fontWeight: null,
              fontStyle: null,
            ),
          ],
        ),
      ];
      expect(inputs.toSet().length, inputs.length);
      cache.measureButtonBatch([...inputs, inputs.first]);
      expect(native.calls.single, inputs);
      cache.measureButtonBatch(inputs);
      expect(native.calls.length, 1);
    },
  );
  test('failed miss batch publishes no optional-typography cache entries', () {
    final native = _Native()..invalid = true;
    final cache = CachedIntrinsicMeasurementService(delegate: native);
    final inputs = [_request(), _request(weight: FontWeight.w400)];
    expect(() => cache.measureButtonBatch(inputs), throwsStateError);
    expect(cache.cache.count, 0);
    native.invalid = false;
    cache.measureButtonBatch(inputs);
    expect(native.calls.length, 2);
    expect(cache.cache.count, 2);
  });
}
