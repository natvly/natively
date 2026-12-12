import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

const _context = ConfiguredButtonMeasurementContext(
  platform: 2,
  mappingVersion: 3,
  metricContextSerial: 7,
  density: 2,
  locale: 'en',
  resourceIdentity: 'expressive',
  staticAppBarMeasurementVersion: 1,
);

class _Native extends IntrinsicMeasurementService {
  final calls = <List<StaticAppBarMeasurementRequest>>[];
  bool invalid = false;

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      throw UnimplementedError();

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      throw UnimplementedError();

  @override
  List<MeasurementResult> measureAppBarBatch(
    List<StaticAppBarMeasurementRequest> requests,
  ) {
    calls.add(List.of(requests));
    return [
      for (var i = 0; i < requests.length; i++)
        MeasurementResult(
          size: Size(
            requests[i].width,
            invalid && i == requests.length - 1 ? double.nan : 180,
          ),
        ),
    ];
  }
}

void main() {
  StaticAppBarMeasurementRequest request({
    double width = 260,
    String title = 'Title',
    int presentation = 1,
    int direction = 1,
    int brightness = 1,
    double scale = 1,
    double fontSize = 0,
    String family = '',
    int weight = 0,
    int style = 255,
    bool automatic = false,
    ConfiguredButtonMeasurementRequest? leading,
    int leadingPresentation = 1,
    List<ConfiguredButtonMeasurementRequest> actions = const [],
    List<int>? representations,
    ConfiguredButtonMeasurementContext context = _context,
  }) => StaticAppBarMeasurementRequest(
    context: context,
    width: width,
    title: title,
    presentation: presentation,
    direction: direction,
    brightness: brightness,
    textScale: scale,
    fontSize: fontSize,
    fontFamily: family,
    fontWeight: weight,
    fontStyle: style,
    automaticLeading: automatic,
    leading: leading,
    leadingPresentation: leadingPresentation,
    actions: actions,
    actionPresentations: representations,
  );

  test(
    'subtitle presence, direction, partial typography and alignment are cache identity',
    () {
      const current = ConfiguredButtonMeasurementContext(
        platform: 2,
        mappingVersion: 3,
        staticAppBarMeasurementVersion: 3,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'expressive',
      );
      StaticAppBarMeasurementRequest subtitle({
        bool present = true,
        String text = '',
        int direction = 0,
        int weight = 0,
        double size = 0,
        int style = 255,
        String family = '',
        int compact = 0,
        int expanded = 0,
      }) => StaticAppBarMeasurementRequest(
        context: current,
        width: 260,
        presentation: 1,
        title: 'Title',
        subtitlePresent: present,
        subtitle: text,
        subtitleDirection: direction,
        subtitleFontWeight: weight,
        subtitleFontSize: size,
        subtitleFontStyle: style,
        subtitleFontFamily: family,
        compactAlignment: compact,
        expandedAlignment: expanded,
      );
      final inputs = [
        subtitle(present: false),
        subtitle(),
        subtitle(text: 'Sub'),
        subtitle(direction: 1),
        subtitle(direction: 2),
        subtitle(weight: 400),
        subtitle(size: 18),
        subtitle(style: 1),
        subtitle(family: 'serif'),
        subtitle(compact: 1),
        subtitle(expanded: 2),
      ];
      expect(inputs.toSet().length, inputs.length);
      final native = _Native();
      final cache = CachedIntrinsicMeasurementService(delegate: native);
      cache.measureAppBarBatch([...inputs, ...inputs]);
      expect(native.calls.single, inputs);
      cache.measureAppBarBatch(inputs);
      expect(native.calls.length, 1);
    },
  );

  test(
    'synchronous misses deduplicate and hits never cross native boundary',
    () {
      final native = _Native();
      final service = CachedIntrinsicMeasurementService(delegate: native);
      final a = request();
      final b = request(title: 'Changed');
      expect(service.measureAppBarBatch([a, a, b]).map((r) => r.size.height), [
        180,
        180,
        180,
      ]);
      expect(native.calls.single, [a, b]);
      expect(service.measureAppBar(a).size, const Size(260, 180));
      expect(native.calls.length, 1);
    },
  );

  test('all intrinsic metrics participate in cache identity', () {
    final native = _Native();
    final service = CachedIntrinsicMeasurementService(delegate: native);
    const button = ConfiguredButtonMeasurementRequest(
      context: _context,
      title: 'Add',
    );
    const bounded = ConfiguredButtonMeasurementRequest(
      context: _context,
      title: 'Add',
      minWidth: 80,
      maxWidth: 80,
    );
    final inputs = [
      request(),
      request(width: 600),
      request(title: 'Other'),
      request(presentation: 2),
      request(direction: 0),
      request(brightness: 0),
      request(scale: 2),
      request(fontSize: 22),
      request(family: 'serif'),
      request(weight: 700),
      request(style: 1),
      request(automatic: true),
      request(leading: button),
      request(leading: button, leadingPresentation: 0),
      request(actions: [button]),
      request(actions: [bounded]),
      request(actions: [button], representations: [0]),
      request(
        context: const ConfiguredButtonMeasurementContext(
          platform: 2,
          mappingVersion: 3,
          metricContextSerial: 8,
          density: 2,
          locale: 'en',
          resourceIdentity: 'expressive',
          staticAppBarMeasurementVersion: 1,
        ),
      ),
    ];
    expect(inputs.toSet().length, inputs.length);
    service.measureAppBarBatch(inputs);
    expect(native.calls.single.length, inputs.length);
    service.measureAppBarBatch(inputs);
    expect(native.calls.length, 1);
  });

  test(
    'native default and pinned-row queries require capability 2 and cache separately',
    () {
      const current = ConfiguredButtonMeasurementContext(
        platform: 2,
        mappingVersion: 3,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'expressive',
        staticAppBarMeasurementVersion: 2,
      );
      final native = _Native();
      final service = CachedIntrinsicMeasurementService(delegate: native);
      final standard = request(context: current, presentation: 0);
      final pinned = request(context: current, presentation: 3);
      service.measureAppBarBatch([standard, pinned, standard]);
      expect(native.calls.single, [standard, pinned]);
      service.measureAppBarBatch([pinned, standard]);
      expect(native.calls.length, 1);
      for (final presentation in [0, 3]) {
        expect(
          () => request(presentation: presentation).validate(),
          throwsUnsupportedError,
        );
      }
    },
  );

  test(
    'integrated search validates only the admitted subtitle-only exclusion',
    () {
      const current = ConfiguredButtonMeasurementContext(
        platform: 2,
        mappingVersion: 3,
        staticAppBarMeasurementVersion: 3,
        appBarSearchVersion: 1,
        appBarSearchPlacementVersion: 1,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'expressive',
      );
      StaticAppBarMeasurementRequest search(int presentation, int placement) =>
          StaticAppBarMeasurementRequest(
            context: current,
            width: 360,
            presentation: presentation,
            title: '',
            subtitlePresent: true,
            subtitle: 'Workspace',
            searchPresent: true,
            searchPlacement: placement,
          );

      for (final presentation in [0, 3]) {
        expect(() => search(presentation, 1).validate(), returnsNormally);
      }
      for (final presentation in [1, 2]) {
        expect(
          () => search(presentation, 1).validate(),
          throwsUnsupportedError,
        );
        expect(() => search(presentation, 0).validate(), returnsNormally);
      }

      final native = _Native();
      final cache = CachedIntrinsicMeasurementService(delegate: native);
      final automatic = search(0, 0);
      final integrated = search(0, 1);
      expect(automatic, isNot(integrated));
      cache.measureAppBarBatch([automatic, integrated, automatic]);
      expect(native.calls.single, [automatic, integrated]);
      cache.measureAppBarBatch([integrated, automatic]);
      expect(native.calls.length, 1);
    },
  );

  test('entry intent and independent capability separate cached metrics', () {
    ConfiguredButtonMeasurementContext context(int capability) =>
        ConfiguredButtonMeasurementContext(
          platform: 2,
          mappingVersion: 3,
          staticAppBarMeasurementVersion: 3,
          appBarSearchVersion: 1,
          appBarSearchEntryVersion: capability,
          metricContextSerial: 7,
          density: 2,
          locale: 'en',
          resourceIdentity: 'expressive',
        );
    StaticAppBarMeasurementRequest entry(int value, int capability) =>
        StaticAppBarMeasurementRequest(
          context: context(capability),
          width: 360,
          presentation: 0,
          title: 'Documents',
          searchPresent: true,
          searchEntry: value,
        );
    final inputs = [entry(0, 0), for (var i = 0; i < 4; i++) entry(i, 1)];
    expect(inputs.toSet().length, 5);
    for (final input in inputs) {
      input.validate();
    }
    final native = _Native();
    final cache = CachedIntrinsicMeasurementService(delegate: native);
    cache.measureAppBarBatch([...inputs, ...inputs]);
    expect(native.calls.single, inputs);
    cache.measureAppBarBatch(inputs.reversed.toList());
    expect(native.calls.length, 1);
    expect(() => entry(1, 0).validate(), throwsUnsupportedError);
  });

  test('a failed batch cannot populate a partial cache', () {
    final native = _Native()..invalid = true;
    final service = CachedIntrinsicMeasurementService(delegate: native);
    final inputs = [request(), request(title: 'Other')];
    expect(() => service.measureAppBarBatch(inputs), throwsStateError);
    native.invalid = false;
    service.measureAppBarBatch(inputs);
    expect(native.calls.last, inputs);
  });
}
