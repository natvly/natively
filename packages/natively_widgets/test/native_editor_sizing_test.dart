import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/native_control.dart';
import 'package:test/test.dart';

void main() {
  for (final direction in TextDirection.values) {
    test('suffix allocations and clearing retain editor in $direction', () {
      final scheduler = DeterministicScheduler();
      final controller = TextEditingController(text: 'retained draft');
      final focus = FocusNode();
      final measure = _NativeLineMeasure();
      final root =
          NativeControlRoot(
              measurementService: measure,
              child: _AccessoryEditor(
                controller: controller,
                focus: focus,
                direction: direction,
              ),
            ).createElement()
            ..assignScheduler(scheduler)
            ..mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(const BoxConstraints.tightFor(width: 200));
      var snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final editor = snapshot.nodes.values.singleWhere(
        (node) => node.viewType == const NativeViewType('NativelyTextView'),
      );
      final identity = editor.id;
      final decoration = snapshot.nodes.values.singleWhere(
        (node) =>
            node.properties.containsKey('editorVisualHeight') &&
            node.id != identity,
      );
      final accessory = snapshot.nodes.values.singleWhere(
        (node) =>
            node.properties['accessibilityLabel'] ==
            const NativeStringValue('Accessory'),
      );
      expect(decoration.frame.width, 200);
      expect(editor.frame.width, 152);
      expect(editor.frame.height, 48);
      expect(accessory.frame.width, 48);
      expect(accessory.frame.height, 48);
      expect(editor.frame.left, direction == TextDirection.ltr ? 0 : 48);
      expect(accessory.frame.left, direction == TextDirection.ltr ? 152 : 0);
      expect(
        decoration.properties['editorVisualHeight'],
        const NativeDoubleValue(28),
      );
      expect(editor.properties.containsKey('backgroundColor'), false);

      root.dispatchEvent(
        NativeEventDescriptor(nodeId: identity, eventType: 'focusChange'),
        Uint8List.fromList([1]),
      );
      controller.selection = const TextSelection(
        baseOffset: 2,
        extentOffset: 7,
      );

      // Local accessibility scale must drive both native paint and native fit.
      root.update(
        NativeControlRoot(
          measurementService: measure,
          child: _AccessoryEditor(
            controller: controller,
            focus: focus,
            direction: direction,
            scale: 1.6,
          ),
        ),
      );
      scheduler.flush();
      owner.flushLayout();
      snapshot = root.materialiseIncremental(snapshot);
      expect(
        snapshot[identity]!.properties['fontSize'],
        const NativeDoubleValue(25.6),
      );
      expect(
        snapshot[decoration.id]!.properties['editorVisualHeight'],
        const NativeDoubleValue(40),
      );

      for (final suffix in [false, true]) {
        root.update(
          NativeControlRoot(
            measurementService: measure,
            child: _AccessoryEditor(
              controller: controller,
              focus: focus,
              direction: direction,
              suffix: suffix,
            ),
          ),
        );
        scheduler.flush();
        owner.flushLayout();
        snapshot = root.materialiseIncremental(snapshot);
        expect(snapshot[identity], isNotNull);
        expect(snapshot[identity]!.frame.width, suffix ? 152 : 200);
        expect(controller.text, 'retained draft');
        expect(
          controller.selection,
          const TextSelection(baseOffset: 2, extentOffset: 7),
        );
        expect(focus.hasFocus, true);
        expect(snapshot[decoration.id]!.properties.isEmpty, !suffix);
      }

      root.layoutNode.layout(
        const BoxConstraints.tightFor(width: 60, height: 24),
      );
      snapshot = root.materialiseIncremental(snapshot);
      expect(snapshot[identity]!.frame.width, 12);
      expect(snapshot[identity]!.frame.height, 24);

      root.deactivate();
      root.unmount();
      controller.dispose();
      focus.dispose();
    });
  }

  test(
    'native editor fit, interaction floor, growth and clearing retain identity',
    () {
      final scheduler = DeterministicScheduler();
      final controller = TextEditingController(text: 'retained');
      final focus = FocusNode();
      final measure = _NativeLineMeasure();
      final root =
          NativeControlRoot(
              measurementService: measure,
              child: _Editor(
                controller: controller,
                focus: focus,
                target: .padded,
              ),
            ).createElement()
            ..assignScheduler(scheduler)
            ..mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(
        const BoxConstraints(maxWidth: 200, maxHeight: 300),
      );
      var snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      var editor = snapshot.nodes.values.singleWhere(
        (n) => n.viewType == const NativeViewType('NativelyTextView'),
      );
      final identity = editor.id;
      expect(editor.frame.height, 48);
      expect(
        editor.properties['editorVisualHeight'],
        const NativeDoubleValue(28),
      );
      expect(
        editor.properties['contentPaddingTop'],
        const NativeDoubleValue(14),
      );

      root.dispatchEvent(
        NativeEventDescriptor(nodeId: identity, eventType: 'focusChange'),
        Uint8List.fromList([1]),
      );
      expect(focus.hasFocus, true);

      for (final target in [
        MaterialTapTargetSize.shrinkWrap,
        null,
        MaterialTapTargetSize.padded,
      ]) {
        root.update(
          NativeControlRoot(
            measurementService: measure,
            child: _Editor(
              controller: controller,
              focus: focus,
              target: target,
            ),
          ),
        );
        scheduler.flush();
        owner.flushLayout();
        snapshot = root.materialiseIncremental(snapshot);
        editor = snapshot[identity]!;
        expect(editor.id, identity);
        expect(controller.text, 'retained');
        expect(focus.hasFocus, true);
        expect(
          editor.frame.height,
          target == MaterialTapTargetSize.shrinkWrap ? 28 : 48,
        );
        expect(
          editor.properties.containsKey('editorVisualHeight'),
          target != null,
        );
      }

      measure.lineHeight = 60;
      root.layoutNode.markNeedsLayout();
      root.layoutNode.layout(
        const BoxConstraints(maxWidth: 80, maxHeight: 300),
      );
      snapshot = root.materialiseIncremental(snapshot);
      expect(snapshot[identity]!.frame.height, 68);
      expect(
        snapshot[identity]!.properties['editorVisualHeight'],
        const NativeDoubleValue(68),
      );

      root.layoutNode.layout(const BoxConstraints(maxWidth: 30, maxHeight: 24));
      snapshot = root.materialiseIncremental(snapshot);
      expect(snapshot[identity]!.frame.height, 24);
      expect(
        snapshot[identity]!.properties['editorVisualHeight'],
        const NativeDoubleValue(24),
      );

      root.deactivate();
      root.unmount();
      controller.dispose();
      focus.dispose();
    },
  );
}

class _AccessoryEditor extends StatelessWidget {
  const _AccessoryEditor({
    required this.controller,
    required this.focus,
    required this.direction,
    this.suffix = true,
    this.scale = 1,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final TextDirection direction;
  final bool suffix;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQueryData(textScaleFactor: scale),

      child: TextField(
        controller: controller,
        focusNode: focus,
        textDirection: direction,
        tapTargetSize: .padded,
        minLines: 1,
        maxLines: 5,

        decoration: InputDecoration(
          filled: true,
          fillColor: const Color(0xFFEEEEEE),
          contentPadding: const EdgeInsets.all(4),
          suffixIcon: suffix
              ? const SizedBox(width: 48, height: 48, child: _Accessory())
              : null,
        ),
      ),
    );
  }
}

class _Accessory extends NativeControl {
  const _Accessory();

  @override
  NativeViewType get viewType => const NativeViewType('UIButton');

  @override
  Map<String, NativeValue> get properties => const {
    'accessibilityLabel': NativeStringValue('Accessory'),
  };
}

class _Editor extends StatelessWidget {
  const _Editor({required this.controller, required this.focus, this.target});

  final TextEditingController controller;
  final FocusNode focus;
  final MaterialTapTargetSize? target;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focus,
      tapTargetSize: target,
      minLines: 1,
      maxLines: 5,

      decoration: const InputDecoration(
        border: InputBorder.none,
        contentPadding: EdgeInsets.all(4),
      ),
    );
  }
}

class _NativeLineMeasure extends IntrinsicMeasurementService {
  double lineHeight = 20;

  @override
  MeasurementResult measure(MeasurementRequest request) {
    return MeasurementResult(
      size: Size(40, lineHeight * request.textScaleFactor),
    );
  }

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) {
    return requests.map(measure).toList();
  }
}
