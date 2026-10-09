import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _Observe extends StatelessWidget {
  const _Observe(this.read);
  final void Function(BuildContext) read;

  @override
  Widget build(BuildContext context) {
    read(context);
    return const SizedBox();
  }
}

class _ThemedText extends StatelessWidget {
  const _ThemedText();

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(color: Theme.backgroundColorOf(context)),
    child: Text('Theme', style: Theme.textStyleOf(context)),
  );
}

void main() {
  const initial = ThemeData(
    brightness: Brightness.light,
    backgroundColor: Colors.white,
    accentColor: Colors.blue,
    textStyle: TextStyle(fontSize: 16, color: Colors.black),
  );

  test('value equality, copy and explicit token removal', () {
    expect(initial.copyWith(), initial);
    expect(initial.copyWith().hashCode, initial.hashCode);
    expect(initial.copyWith(textStyle: null).textStyle, initial.textStyle);
    expect(const ThemeData(brightness: Brightness.dark).textStyle, isNull);
    expect(
      initial.copyWith(brightness: Brightness.dark).brightness,
      Brightness.dark,
    );
    expect(initial.copyWith(accentColor: Colors.red).accentColor, Colors.red);
  });

  test(
    'whole lookup and four independent aspects, equal values and nearest replacement',
    () {
      final scheduler = DeterministicScheduler();
      final counts = List.filled(5, 0);
      final child = Column(
        children: [
          _Observe((context) {
            Theme.of(context);
            counts[0]++;
          }),
          _Observe((context) {
            Theme.brightnessOf(context);
            counts[1]++;
          }),
          _Observe((context) {
            Theme.backgroundColorOf(context);
            counts[2]++;
          }),
          _Observe((context) {
            Theme.accentColorOf(context);
            counts[3]++;
          }),
          _Observe((context) {
            Theme.textStyleOf(context);
            counts[4]++;
          }),
        ],
      );
      final element = Theme(data: initial, child: child).createElement();
      element.assignScheduler(scheduler);
      element.mount(null, null);
      element.update(Theme(data: initial.copyWith(), child: child));
      scheduler.flush();
      expect(counts, [1, 1, 1, 1, 1]);
      final background = initial.copyWith(backgroundColor: Colors.red);
      element.update(Theme(data: background, child: child));
      scheduler.flush();
      expect(counts, [2, 1, 2, 1, 1]);
      final style = background.copyWith(
        textStyle: const TextStyle(fontSize: 16, color: Colors.blue),
      );
      element.update(Theme(data: style, child: child));
      scheduler.flush();
      expect(counts, [3, 1, 2, 1, 2]);
      element.update(
        Theme(
          data: style.copyWith(
            brightness: Brightness.dark,
            accentColor: Colors.red,
          ),
          child: child,
        ),
      );
      scheduler.flush();
      expect(counts, [4, 2, 2, 2, 2]);
      var local = initial;
      element.update(
        Theme(
          data: initial,
          child: Theme(
            data: const ThemeData(brightness: Brightness.dark),
            child: _Observe((context) {
              local = Theme.of(context);
            }),
          ),
        ),
      );
      scheduler.flush();
      expect(local.brightness, Brightness.dark);
      expect(local.backgroundColor, isNull);
      element.deactivate();
      element.unmount();
    },
  );

  test(
    'builder colour deltas preserve identity, geometry and measurement; metrics remeasure',
    () {
      final scheduler = DeterministicScheduler();
      final requests = <MeasurementRequest>[];
      final service = FakeIntrinsicMeasurementService()
        ..setHandler((request) {
          requests.add(request);
          return MeasurementResult(
            size: Size(60, request.fontSize * request.textScaleFactor * 2),
          );
        });
      final cache = MeasurementCache();
      final cached = CachedIntrinsicMeasurementService(
        delegate: service,
        cache: cache,
      );
      const child = _ThemedText();
      NativeControlRoot tree(ThemeData data, [double scale = 1]) =>
          NativeControlRoot(
            measurementService: cached,
            textScaleFactor: scale,
            child: MediaQuery(
              data: MediaQueryData(textScaleFactor: scale),
              child: Theme(
                data: data,
                child: const Align(child: child),
              ),
            ),
          );
      final root = tree(initial).createElement();
      root.assignScheduler(scheduler);
      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final measured = requests.length;
      root.update(
        tree(
          initial.copyWith(
            backgroundColor: Colors.black,
            textStyle: const TextStyle(fontSize: 16, color: Colors.white),
          ),
        ),
      );
      scheduler.flush();
      expect(owner.pendingLayoutCount, 0);
      final colours = root.materialiseIncremental(before);
      expect(requests.length, measured);
      expect(colours.nodes.keys, before.nodes.keys);
      expect(root.changeSet.frameChangedNodeIds, isEmpty);
      expect(root.changeSet.isFullRebuild, isFalse);
      expect(root.changeSet.propertyChangedNodeIds.length, 2);
      root.update(
        tree(
          initial.copyWith(
            textStyle: const TextStyle(fontSize: 24, fontFamily: 'serif'),
          ),
        ),
      );
      scheduler.flush();
      owner.flushLayout();
      final metrics = root.materialiseIncremental(colours);
      expect(requests.length, measured + 1);
      expect(requests.last.fontSize, 24);
      expect(requests.last.fontFamily, 'serif');
      expect(metrics.nodes.keys, before.nodes.keys);
      final textId = metrics.nodes.values
          .singleWhere(
            (node) => node.viewType == const NativeViewType('UILabel'),
          )
          .id;
      expect(metrics.nodes[textId]!.frame.height, 48);
      root.update(
        tree(
          initial.copyWith(
            textStyle: const TextStyle(fontSize: 24, fontFamily: 'serif'),
          ),
          1.25,
        ),
      );
      scheduler.flush();
      owner.flushLayout();
      final scaled = root.materialiseIncremental(metrics);
      expect(requests.length, measured + 2);
      expect(requests.last.textScaleFactor, 1.25);
      expect(scaled.nodes[textId]!.frame.height, 60);
      expect(scaled.nodes.keys, before.nodes.keys);
      root.update(tree(const ThemeData(brightness: Brightness.light)));
      scheduler.flush();
      owner.flushLayout();
      final defaults = root.materialiseIncremental(metrics);
      expect(defaults.nodes.keys, before.nodes.keys);
    },
  );
}
