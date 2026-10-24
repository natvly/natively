import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

class _Service extends IntrinsicMeasurementService {
  int calls = 0;
  int leaves = 0;
  bool invalid = false;

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      throw UnimplementedError();

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      throw UnimplementedError();

  @override
  List<MeasurementResult> measureSymbolBatch(
    List<SystemSymbolMeasurementRequest> requests,
  ) {
    calls++;
    leaves += requests.length;
    return [
      for (var i = 0; i < requests.length; i++)
        MeasurementResult(size: Size(invalid && i == 1 ? double.nan : 22, 27)),
    ];
  }
}

SystemSymbolMeasurementRequest request({
  String name = 'checkmark',
  double size = 24,
  FontWeight weight = FontWeight.normal,
  int serial = 7,
}) => SystemSymbolMeasurementRequest(
  context: ConfiguredButtonMeasurementContext(
    platform: 1,
    mappingVersion: 4,
    metricContextSerial: serial,
    density: 2,
    locale: 'en',
    resourceIdentity: 'ios-test',
  ),
  name: name,
  pointSize: size,
  weight: weight,
);

void main() {
  test('deduplicates symbols and keys every metric input', () {
    final service = _Service();
    final cached = CachedIntrinsicMeasurementService(delegate: service);
    final a = request();
    expect(cached.measureSymbolBatch([a, request()]).length, 2);
    expect(service.calls, 1);
    expect(service.leaves, 1);
    cached.measureSymbol(request());
    expect(service.calls, 1);
    cached.measureSymbolBatch([
      request(name: 'arrow.left'),
      request(size: 48),
      request(weight: FontWeight.bold),
      request(serial: 8),
    ]);
    expect(service.calls, 2);
    expect(service.leaves, 5);
  });

  test('a failed symbol batch publishes no partial cache entries', () {
    final service = _Service()..invalid = true;
    final cached = CachedIntrinsicMeasurementService(delegate: service);
    expect(
      () => cached.measureSymbolBatch([request(), request(name: 'arrow.left')]),
      throwsStateError,
    );
    expect(cached.cache.count, 0);
    service.invalid = false;
    expect(cached.measureSymbol(request()).size, const Size(22, 27));
    expect(service.calls, 2);
  });
}
