import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _Consumer implements MutationConsumer {
  @override
  void consume(MutationBatch batch) {}
}

void main() {
  test(
    'Android omission and explicit border transitions retain the editor',
    () {
      final controller = TextEditingController(text: 'retained');
      final focus = FocusNode();
      final owner = LayoutOwner();
      final engine = NativelyEngine(layoutOwner: owner, consumer: _Consumer());
      final root =
          NativeControlRoot(
              child: TextField(controller: controller, focusNode: focus),
            ).createElement()
            ..assignScheduler(engine.dirtyQueue)
            ..updateMeasurementContext(
              const ConfiguredButtonMeasurementContext(
                platform: 2,
                mappingVersion: 3,
                metricContextSerial: 1,
                density: 2,
                locale: 'en',
                resourceIdentity: 'appearance',
              ),
            )
            ..mount(null, null);
      engine.rootElement = root;
      engine.materializer = DelegateNativeTreeMaterializer(root.materialise);
      owner.rootNode = root.layoutNode;
      owner.stageRootConstraints(BoxConstraints.tight(const Size(200, 48)));
      engine.flush();
      var snapshot = engine.committedSnapshot;
      NativeNode editor() => snapshot.nodes.values.singleWhere(
        (node) => node.viewType == const NativeViewType('UITextField'),
      );
      final id = editor().id;
      expect(editor().properties['borders'], isNull);
      expect(editor().properties['borderWidth'], isNull);

      for (final border in <InputBorder?>[
        const UnderlineInputBorder(),
        null,
        InputBorder.none,
        null,
        const OutlineInputBorder(
          borderSide: BorderSide(color: Color(0xFF123456)),
        ),
      ]) {
        root.update(
          NativeControlRoot(
            child: TextField(
              controller: controller,
              focusNode: focus,
              decoration: InputDecoration(border: border),
            ),
          ),
        );
        engine.flush();
        snapshot = engine.committedSnapshot;
        expect(editor().id, id);
        expect(controller.text, 'retained');
        if (border == null) {
          expect(editor().properties['borders'], isNull);
          expect(editor().properties['borderWidth'], isNull);
        } else if (identical(border, InputBorder.none)) {
          expect(
            editor().properties['borderWidth'],
            const NativeDoubleValue(0),
          );
        } else if (border is UnderlineInputBorder) {
          expect(editor().properties['borders'], isNotNull);
        } else {
          expect(
            editor().properties['borderColor'],
            const NativeColorValue(0xFF123456),
          );
        }
      }
      root.deactivate();
      root.unmount();
      focus.dispose();
      controller.dispose();
    },
  );

  test(
    'Android state border overrides omission and falls back to general border',
    () {
      final focus = FocusNode();
      final owner = LayoutOwner();
      final engine = NativelyEngine(layoutOwner: owner, consumer: _Consumer());
      final root =
          NativeControlRoot(
              child: TextField(
                focusNode: focus,
                decoration: const InputDecoration(
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFF123456)),
                  ),
                ),
              ),
            ).createElement()
            ..assignScheduler(engine.dirtyQueue)
            ..updateMeasurementContext(
              const ConfiguredButtonMeasurementContext(
                platform: 2,
                mappingVersion: 3,
                metricContextSerial: 1,
                density: 2,
                locale: 'en',
                resourceIdentity: 'appearance',
              ),
            )
            ..mount(null, null);
      engine.rootElement = root;
      engine.materializer = DelegateNativeTreeMaterializer(root.materialise);
      owner.rootNode = root.layoutNode;
      owner.stageRootConstraints(BoxConstraints.tight(const Size(200, 48)));
      engine.flush();
      var snapshot = engine.committedSnapshot;
      NativeNode editor() => snapshot.nodes.values.singleWhere(
        (node) => node.viewType == const NativeViewType('UITextField'),
      );
      expect(editor().properties['borders'], isNull);
      focus.requestFocus();
      engine.flush();
      snapshot = engine.committedSnapshot;
      expect(
        editor().properties['borderColor'],
        const NativeColorValue(0xFF123456),
      );
      focus.unfocus();
      engine.flush();
      snapshot = engine.committedSnapshot;
      expect(editor().properties['borderColor'], isNull);
      expect(editor().properties['borders'], isNull);
      root.deactivate();
      root.unmount();
      focus.dispose();
    },
  );
}
