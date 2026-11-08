import 'dart:convert';
import 'dart:typed_data';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _Consumer implements MutationConsumer {
  final batches = <MutationBatch>[];

  @override
  void consume(MutationBatch batch) => batches.add(batch);
}

class _Fixture {
  _Fixture(Widget child, {int capability = 1}) {
    engine = NativelyEngine(layoutOwner: owner, consumer: consumer);
    root = wrap(child).createElement()
      ..assignScheduler(engine.dirtyQueue)
      ..updateMeasurementContext(
        ConfiguredButtonMeasurementContext(
          platform: 2,
          mappingVersion: 3,
          metricContextSerial: 1,
          density: 2,
          locale: 'en',
          resourceIdentity: 'image-test',
          nativeImageVersion: capability,
        ),
      );
    root.mount(null, null);
    engine.rootElement = root;
    engine.materializer = DelegateNativeTreeMaterializer(
      root.materialise,
      hasPendingNativeChanges: () => root.hasPendingNativeChanges,
      materialiseIncrementalCallback: (_, previous) =>
          NativeMaterializationResult(
            snapshot: root.materialiseIncremental(previous),
            changeSet: root.changeSet,
            materializedNodeCount: root.materializedNodeCount,
          ),
    );
    owner.rootNode = root.layoutNode;
    owner.stageRootConstraints(
      const BoxConstraints.tightFor(width: 200, height: 200),
    );
    engine.flush();
  }

  final owner = LayoutOwner();
  final consumer = _Consumer();
  late final NativelyEngine engine;
  late final NativeControlRootElement root;

  NativeControlRoot wrap(Widget child) => NativeControlRoot(
    child: Directionality(
      textDirection: TextDirection.rtl,
      child: Align(child: child),
    ),
  );

  Iterable<NativeNode> get nodes => engine.committedSnapshot.nodes.values;
  NativeNode get source =>
      nodes.singleWhere((n) => n.properties.containsKey('imageSource'));
  NativeNode get pixels =>
      nodes.singleWhere((n) => n.viewType.value == 'UIImageView');
  String get token =>
      (jsonDecode((source.properties['imageSource'] as NativeStringValue).value)
              as List)[1]
          as String;

  void update(Widget child) {
    root.update(wrap(child));
    engine.flush();
  }

  void emit({
    String? request,
    bool failed = false,
    int width = 120,
    int height = 60,
  }) {
    root.dispatchEvent(
      NativeEventDescriptor(nodeId: source.id, eventType: 'imageState'),
      Uint8List.fromList(
        utf8.encode(
          jsonEncode([
            1,
            request ?? token,
            failed ? 2 : 1,
            failed ? null : width,
            failed ? null : height,
            failed ? 'http' : null,
          ]),
        ),
      ),
    );
  }

  Future<void> settle() async {
    await Future<void>.delayed(Duration.zero);
    engine.flush();
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.size);

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(width: size, height: size);
}

void main() {
  test(
    'exact asset scale and compatible reassembly retain acquisition and native pixels',
    () async {
      final f = _Fixture(Image.asset('assets/wide.png', scale: 2));
      expect(
        jsonDecode(
          (f.source.properties['imageSource'] as NativeStringValue).value,
        ),
        [1, f.token, 'asset://assets/wide.png', 2.0],
      );
      f.emit(width: 80, height: 40);
      await f.settle();
      final token = f.token;
      final source = f.source.id;
      final pixels = f.pixels.id;
      expect(f.pixels.frame.size, const Size(40, 20));

      void reassemble(Element element) {
        element.markNeedsBuild();
        element.visitChildren(reassemble);
      }

      reassemble(f.root);
      f.engine.flush();
      expect(f.token, token);
      expect(f.source.id, source);
      expect(f.pixels.id, pixels);
      expect(f.pixels.frame.size, const Size(40, 20));
    },
  );

  test(
    'absent and unknown host capabilities reject before materialization',
    () {
      for (final version in [0, 2]) {
        expect(
          () => _Fixture(
            Image.network('https://example.test/a'),
            capability: version,
          ),
          throwsUnsupportedError,
        );
      }
    },
  );

  test(
    'source lives through omitted pixels and dimensions apply only to image child',
    () async {
      final frames = <int?>[];
      final f = _Fixture(
        Image.network(
          'https://example.test/a',
          width: 99,
          frameBuilder: (context, child, frame, sync) {
            frames.add(frame);
            expect(sync, isFalse);
            return frame == null ? const _Placeholder(17) : child;
          },
        ),
      );
      final source = f.source.id;
      expect(f.source.frame.size, const Size(17, 17));
      expect(f.nodes.where((n) => n.viewType.value == 'UIImageView'), isEmpty);
      f.emit();
      expect(frames, [null]);
      await f.settle();
      expect(frames, [null, 0]);
      expect(f.source.id, source);
      expect(f.pixels.frame.size, const Size(99, 49.5));
      final binding =
          jsonDecode(
                (f.pixels.properties['imageOwner'] as NativeStringValue).value,
              )
              as List;
      expect(binding, [
        1,
        source.value.toRadixString(16).padLeft(16, '0'),
        f.token,
      ]);
    },
  );

  test(
    'source replacement, A B A, and queued stale completions are isolated',
    () async {
      final f = _Fixture(Image.network('https://example.test/a'));
      final first = f.token;
      final owner = f.source.id;
      f.emit();
      f.update(Image.network('https://example.test/b'));
      final second = f.token;
      await f.settle();
      expect(f.pixels.properties.containsKey('imageOwner'), isFalse);
      f.emit(request: first);
      await f.settle();
      expect(f.pixels.properties.containsKey('imageOwner'), isFalse);
      f.update(Image.network('https://example.test/a'));
      expect(f.source.id, owner);
      expect(f.token, isNot(first));
      expect(f.token, isNot(second));
      f.emit(request: first, failed: true);
      f.emit(request: second);
      await f.settle();
      expect(f.pixels.properties.containsKey('imageOwner'), isFalse);
      f.emit();
      await f.settle();
      expect(f.pixels.frame.size, const Size(120, 60));
      final ready = f.token;
      final pixels = f.pixels.id;
      f.update(Image.network('https://example.test/a', fit: BoxFit.cover));
      expect(f.token, ready);
      expect(f.pixels.id, pixels);
      f.emit();
      f.root.deactivate();
      f.root.unmount();
      await Future<void>.delayed(Duration.zero);
    },
  );

  test(
    'failure calls latest error builder before frame builder, with sanitized error',
    () async {
      var frameCalls = 0;
      Object? error;
      final f = _Fixture(
        Image.network(
          'https://example.test/a',
          errorBuilder: (context, error, stack) => const _Placeholder(11),
        ),
      );
      final token = f.token;
      f.update(
        Image.network(
          'https://example.test/a',
          frameBuilder: (context, child, frame, sync) {
            frameCalls++;
            return child;
          },
          errorBuilder: (context, value, stack) {
            error = value;
            expect(stack, isNull);
            return const _Placeholder(23);
          },
        ),
      );
      expect(f.token, token);
      expect(frameCalls, 1);
      f.emit(failed: true);
      await f.settle();
      expect(frameCalls, 1);
      expect(error, isA<Exception>());
      expect(error.toString(), contains('(http)'));
      expect(f.source.frame.size, const Size(23, 23));
      expect(f.nodes.where((n) => n.viewType.value == 'UIImageView'), isEmpty);
      f.update(Image.network('https://example.test/b'));
      expect(f.pixels.properties.containsKey('imageOwner'), isFalse);
    },
  );

  test(
    'directional alignment, mirroring, semantics and live resize retain pixels',
    () async {
      final f = _Fixture(
        Image.network(
          'https://example.test/a',
          alignment: AlignmentDirectional.centerStart,
          matchTextDirection: true,
          semanticLabel: 'Profile',
          width: 40,
        ),
      );
      f.emit();
      await f.settle();
      final id = f.pixels.id;
      expect(
        f.pixels.properties['imageAlignment'],
        const NativeStringValue('1.0,0.0'),
      );
      expect(f.pixels.properties['imageMirror'], const NativeBoolValue(true));
      expect(f.pixels.properties['imageFit'], const NativeIntValue(1));
      expect(
        f.pixels.properties['imageSemanticLabel'],
        const NativeStringValue('Profile'),
      );
      f.update(
        Image.network(
          'https://example.test/a',
          width: 80,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        ),
      );
      expect(f.pixels.id, id);
      expect(f.pixels.frame.size, const Size(80, 40));
      expect(
        f.pixels.properties['imageExcludeSemantics'],
        const NativeBoolValue(true),
      );
      expect(f.pixels.properties.containsKey('imageSemanticLabel'), isFalse);
    },
  );

  test('malformed metadata fails clearly', () {
    final f = _Fixture(Image.network('https://example.test/a'));
    for (final payload in [
      Uint8List(1025),
      Uint8List.fromList(utf8.encode('[1,"${f.token}",1,0,1,null]')),
      Uint8List.fromList(utf8.encode('[1,"${f.token}",2,null,null,"secret"]')),
    ]) {
      expect(
        () => f.root.dispatchEvent(
          NativeEventDescriptor(nodeId: f.source.id, eventType: 'imageState'),
          payload,
        ),
        throwsFormatException,
      );
    }
  });

  test('invalid requests are rejected in every build mode', () {
    for (final image in [
      Image.network('file:///a'),
      Image.network('https://example.test/a', scale: 0),
      Image.asset('../private'),
      Image.asset('/absolute'),
      Image.network('https://example.test/a', width: double.infinity),
    ]) {
      expect(() => _Fixture(image), throwsArgumentError);
    }
    for (final image in [
      const Image(image: FileImage('/a')),
      const Image(image: AssetImage('a', package: 'p')),
    ]) {
      expect(() => _Fixture(image), throwsUnsupportedError);
    }
  });
}
