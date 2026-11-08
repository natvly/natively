import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

const _asset = AssetImage('assets/bubble.png', scale: 2);
const _slice = Rect.fromLTRB(10, 10, 16, 16);

void main() {
  test(
    'slice configuration validates in release and changes value identity',
    () {
      const image = DecorationImage(image: _asset, centerSlice: _slice);
      image.validateSupported();
      expect(image, const DecorationImage(image: _asset, centerSlice: _slice));
      expect(
        image.hashCode,
        const DecorationImage(image: _asset, centerSlice: _slice).hashCode,
      );
      expect(image, isNot(const DecorationImage(image: _asset)));

      for (final provider in <ImageProvider>[
        const NetworkImage('https://example.com/a.png'),
        const FileImage('/tmp/a.png'),
        const AssetImage('a.png', package: 'a'),
      ]) {
        expect(
          () => DecorationImage(
            image: provider,
            centerSlice: _slice,
          ).validateSupported(),
          throwsUnsupportedError,
        );
      }

      for (final key in ['', '/a.png', '../a.png', 'a//b.png', r'a\b.png']) {
        expect(
          () => DecorationImage(
            image: AssetImage(key),
            centerSlice: _slice,
          ).validateSupported(),
          throwsArgumentError,
        );
      }

      for (final rect in [
        const Rect.fromLTRB(0, 1, 4, 4),
        const Rect.fromLTRB(1, 1, 1, 4),
        const Rect.fromLTRB(1, 1, double.infinity, 4),
      ]) {
        expect(
          () => DecorationImage(
            image: _asset,
            centerSlice: rect,
          ).validateSupported(),
          throwsArgumentError,
        );
      }

      expect(
        () => const DecorationImage(
          image: _asset,
          centerSlice: _slice,
          fit: BoxFit.contain,
        ).validateSupported(),
        throwsUnsupportedError,
      );
      expect(
        () => const DecorationImage(
          image: _asset,
          centerSlice: _slice,
          repeat: ImageRepeat.repeat,
        ).validateSupported(),
        throwsUnsupportedError,
      );
    },
  );

  test(
    'host capability gates opt-in, updates and clearing retain decoration',
    () {
      final scheduler = DeterministicScheduler();
      final root =
          const NativeControlRoot(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  image: DecorationImage(image: _asset, centerSlice: _slice),
                ),
              ),
            ).createElement()
            ..assignScheduler(scheduler)
            ..updateMeasurementContext(
              const ConfiguredButtonMeasurementContext(
                platform: 1,
                mappingVersion: 4,
                metricContextSerial: 1,
                density: 2,
                locale: 'en',
                resourceIdentity: 'stretch',
                decorationImageStretchVersion: 1,
              ),
            )
            ..mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(
        const BoxConstraints.tightFor(width: 96, height: 40),
      );
      var snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final node = snapshot.nodes.values.singleWhere(
        (node) => node.properties.containsKey('imageCenterSlice'),
      );
      expect(
        node.properties['imageCenterSlice'],
        const NativeStringValue('10.0,10.0,16.0,16.0'),
      );
      expect(node.properties['imageFit'], const NativeIntValue(0));
      expect(node.properties['imageScale'], const NativeDoubleValue(2));

      root.update(
        const NativeControlRoot(
          child: DecoratedBox(
            decoration: BoxDecoration(image: DecorationImage(image: _asset)),
          ),
        ),
      );
      scheduler.flush();
      owner.flushLayout();
      snapshot = root.materialiseIncremental(snapshot);
      expect(snapshot.nodes.keys, contains(node.id));
      expect(
        snapshot[node.id]!.properties.containsKey('imageCenterSlice'),
        false,
      );
      expect(
        snapshot[node.id]!.properties['imageFit'],
        const NativeIntValue(6),
      );

      root.updateMeasurementContext(
        const ConfiguredButtonMeasurementContext(
          platform: 1,
          mappingVersion: 4,
          metricContextSerial: 1,
          density: 2,
          locale: 'en',
          resourceIdentity: 'old-host',
        ),
      );
      expect(
        () => root.update(
          const NativeControlRoot(
            child: DecoratedBox(
              decoration: BoxDecoration(
                image: DecorationImage(image: _asset, centerSlice: _slice),
              ),
            ),
          ),
        ),
        throwsUnsupportedError,
      );

      root.deactivate();
      root.unmount();
    },
  );
}
