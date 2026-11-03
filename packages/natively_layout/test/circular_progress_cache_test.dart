import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

class _Native extends IntrinsicMeasurementService {
  int calls = 0;
  bool invalid = false;
  @override
  MeasurementResult measure(MeasurementRequest request) =>
      throw UnimplementedError();
  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      throw UnimplementedError();
  @override
  List<MeasurementResult> measureProgressBatch(
    List<ProgressIndicatorMeasurementRequest> requests,
  ) {
    calls++;
    return [
      for (var i = 0; i < requests.length; i++)
        MeasurementResult(
          size: Size(invalid && i == requests.length - 1 ? double.nan : 20, 20),
        ),
    ];
  }
}

ProgressIndicatorMeasurementRequest _request({
  int platform = 2,
  int progress = 1,
  int passive = 0,
  int serial = 7,
  bool determinate = false,
  double? stroke,
  int brightness = 1,
  int direction = 1,
  int androidVariant = 0,
  int iosStyle = 0,
}) => ProgressIndicatorMeasurementRequest(
  context: ConfiguredButtonMeasurementContext(
    platform: platform,
    mappingVersion: platform == 1 ? 1 : 3,
    metricContextSerial: serial,
    density: 2,
    locale: 'en',
    resourceIdentity: 'r',
    circularProgressVersion: progress,
    passiveAppBarActionsVersion: passive,
  ),
  determinate: determinate,
  strokeWidth: stroke,
  brightness: brightness,
  direction: direction,
  androidVariant: androidVariant,
  iosStyle: iosStyle,
);

void main() {
  test(
    'UIKit numeric and styling no-ops share effective native cache entries',
    () {
      final native = _Native();
      final service = CachedIntrinsicMeasurementService(delegate: native);
      final plain = _request(platform: 1);
      final shared = _request(platform: 1, determinate: true, stroke: 3);
      shared.validate();
      expect(shared, plain);
      expect(shared.hashCode, plain.hashCode);
      service.measureProgress(plain);
      service.measureProgress(shared);
      expect(native.calls, 1);
      expect(
        () => _request(platform: 1, stroke: 0).validate(),
        throwsArgumentError,
      );
    },
  );

  test('selectors are metric keys even if returned extents agree', () {
    final native = _Native();
    final service = CachedIntrinsicMeasurementService(delegate: native);
    for (final r in [
      _request(progress: 2),
      _request(progress: 2, androidVariant: 1),
      _request(progress: 2, androidVariant: 2),
      _request(platform: 1, progress: 2, iosStyle: 1),
      _request(platform: 1, progress: 2, iosStyle: 2),
    ]) {
      service.measureProgress(r);
      service.measureProgress(r);
    }
    expect(native.calls, 5);
    expect(
      () => _request(androidVariant: 2).validate(),
      throwsUnsupportedError,
    );
    expect(
      () => _request(platform: 1, progress: 2, androidVariant: 2).validate(),
      throwsArgumentError,
    );
    expect(
      () => _request(progress: 2, iosStyle: 2).validate(),
      throwsArgumentError,
    );
  });
  test(
    'circular and passive capabilities are independent, unknown is rejected',
    () {
      _request(passive: 99).validate();
      _request(platform: 1).validate();
      for (final cap in [0, 3, 99]) {
        expect(
          () => _request(progress: cap).validate(),
          throwsUnsupportedError,
        );
      }
      expect(() => _request(platform: 3).validate(), throwsArgumentError);
      _request(platform: 1, determinate: true).validate();
      _request(platform: 1, stroke: 2).validate();
    },
  );

  test('cache includes mode, style, environment and current metric serial', () {
    final native = _Native();
    final service = CachedIntrinsicMeasurementService(delegate: native);
    service.measureProgress(_request());
    service.measureProgress(_request());
    expect(native.calls, 1);
    for (final r in [
      _request(determinate: true),
      _request(stroke: 3),
      _request(brightness: 0),
      _request(direction: 0),
      _request(serial: 8),
    ]) {
      service.measureProgress(r);
    }
    expect(native.calls, 6);
  });

  test('invalid final response admits no partial cache entries', () {
    final native = _Native()..invalid = true;
    final service = CachedIntrinsicMeasurementService(delegate: native);
    expect(
      () => service.measureProgressBatch([
        _request(),
        _request(determinate: true),
      ]),
      throwsStateError,
    );
    expect(service.cache.count, 0);
    native.invalid = false;
    service.measureProgress(_request());
    expect(native.calls, 2);
  });
}
