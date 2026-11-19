import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart'
    show Element, Widget;
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/native_control.dart' show NativeControl;
import 'package:natively_widgets/src/navigation/activity.dart';
import 'package:natively_widgets/src/scroll_visibility.dart';
import 'package:test/test.dart';

class _RevealHost extends NativeControl {
  const _RevealHost({required this.onReveal, required super.child});

  final void Function(LayoutNode) onReveal;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  NativeControlElement createElement() => _RevealHostElement(this);
}

class _RevealHostElement extends NativeControlElement
    implements ScrollVisibilityHost {
  _RevealHostElement(super.widget);

  @override
  Axis get visibilityAxis => Axis.vertical;

  @override
  void ensureDescendantVisible(
    LayoutNode descendant, {
    required EdgeInsets viewInsets,
    required EdgeInsets scrollPadding,
  }) {
    (widget as _RevealHost).onReveal(descendant);
  }
}

void main() {
  test(
    'failed deferred reveal preserves the cause and permits a fresh check',
    () async {
      final focus = FocusNode();
      final error = StateError('visibility host rejected reveal');
      final stack = StackTrace.current;
      final reports = <FrameworkErrorDetails>[];
      final uncaught = <Object>[];
      final revealed = <LayoutNode>[];
      var attempts = 0;
      final root = NativeControlRoot(
        child: _RevealHost(
          onReveal: (descendant) {
            if (attempts++ == 0) Error.throwWithStackTrace(error, stack);
            revealed.add(descendant);
          },

          child: TextField(focusNode: focus),
        ),
      ).createElement()..mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 80)));
      addTearDown(() {
        setFrameworkErrorObserver(null);
        root.deactivate();
        root.unmount();
        focus.dispose();
      });

      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final editor = root.nativeControl(_editorNode(snapshot).id)!;
      final visibility = editor as FocusedVisibilityClient;
      setFrameworkErrorObserver(reports.add);

      runZonedGuarded(focus.requestFocus, (error, _) => uncaught.add(error));
      await Future<void>.delayed(Duration.zero);
      expect(attempts, 1);
      expect(revealed, isEmpty);
      expect(uncaught, isEmpty);
      expect(reports.single.exception, same(error));
      expect(reports.single.stack, same(stack));
      expect(reports.single.operation, 'TextField reveal');
      expect(reports.single.context, contains('${editor.nativeId.value}'));
      expect(focus.hasFocus, isTrue);

      visibility.scheduleVisibilityCheck();
      await Future<void>.delayed(Duration.zero);
      expect(attempts, 2);
      expect(revealed.single, same(editor.layoutNode));

      visibility.scheduleVisibilityCheck();
      await Future<void>.delayed(Duration.zero);
      expect(attempts, 2);
      expect(reports, hasLength(1));
    },
  );

  for (final invalidation in [
    'removed editor',
    'replaced node',
    'covered route',
  ]) {
    test('captured focus intent rejects $invalidation', () {
      final focus = FocusNode();
      final replacement = FocusNode();
      final scheduler = DeterministicScheduler();
      final root =
          NativeControlRoot(
              child: NavigationActivity(
                active: true,

                child: TextField(focusNode: focus),
              ),
            ).createElement()
            ..assignScheduler(scheduler)
            ..mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final id = _editorNode(snapshot).id;
      final control = root.nativeControl(id)! as NativeControlElement;

      focus.requestFocus();
      final current = control.captureFocusIntent(const NativeBoolValue(true))!;
      expect(current(), isTrue);

      root.update(
        NativeControlRoot(
          child: invalidation == 'removed editor'
              ? const SizedBox.shrink()
              : NavigationActivity(
                  active: invalidation != 'covered route',

                  child: TextField(
                    focusNode: invalidation == 'replaced node'
                        ? replacement
                        : focus,
                  ),
                ),
        ),
      );
      scheduler.flush();

      expect(current(), isFalse);
      if (invalidation != 'removed editor') {
        expect(root.nativeControl(id), same(control));
      }

      root.deactivate();
      root.unmount();
      focus.dispose();
      replacement.dispose();
    });
  }

  test('route activity gates focus and autofill without recreating editor', () {
    final scheduler = DeterministicScheduler();
    final focus = FocusNode();
    final controller = TextEditingController(text: 'retained');
    NativeControlRoot build(bool active) => NativeControlRoot(
      measurementService: _FlutterOracleTextMeasure(),
      child: NavigationActivity(
        active: active,
        child: TextField(
          controller: controller,
          focusNode: focus,
          autofocus: true,
          autofillHints: const ['username'],
        ),
      ),
    );
    final root = build(false).createElement()
      ..assignScheduler(scheduler)
      ..mount(null, null);
    final owner = LayoutOwner();
    root.layoutNode.attach(owner);
    root.layoutNode.layout(const BoxConstraints(maxWidth: 300, maxHeight: 500));
    var snapshot = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );
    final id = _editorNode(snapshot).id;
    expect(focus.hasFocus, isFalse);
    focus.requestFocus();
    expect(focus.hasFocus, isFalse);
    expect(
      _editorNode(snapshot).properties['autofillEnabled'],
      const NativeBoolValue(false),
    );
    var firstActivation = true;
    for (final active in [true, false, true]) {
      root.update(build(active));
      scheduler.flush();
      owner.flushLayout();
      snapshot = root.materialiseIncremental(snapshot);
      expect(_editorNode(snapshot).id, id);
      expect(
        _editorNode(snapshot).properties['autofillEnabled'],
        NativeBoolValue(active),
      );
      if (active && firstActivation) {
        expect(focus.hasFocus, isTrue);
        firstActivation = false;
      }
      if (!active) {
        expect(focus.hasFocus, isFalse);
        focus.requestFocus();
        expect(focus.hasFocus, isFalse);
        root.dispatchEvent(
          NativeEventDescriptor(nodeId: id, eventType: 'focusChange'),
          Uint8List.fromList([1]),
        );
        expect(
          focus.hasFocus,
          isFalse,
          reason: 'late native focus cannot reactivate a covered route',
        );
        expect(
          root.takePendingMutations().whereType<SetPropertyMutation>().any(
            (mutation) =>
                mutation.id == id &&
                mutation.name == 'isFocused' &&
                mutation.value == const NativeBoolValue(false),
          ),
          isTrue,
        );
      }
    }
    expect(focus.hasFocus, isFalse, reason: 'reveal does not replay autofocus');
    expect(controller.text, 'retained');
    focus.requestFocus();
    expect(focus.hasFocus, isTrue);
    root.deactivate();
    root.unmount();
    focus.dispose();
    controller.dispose();
  });

  test(
    'formatting a growing multiline proposal shrinks to accepted line count',
    () {
      final controller = TextEditingController(
        text: 'one\ntwo\nthree\nfour\nfive',
      );
      final root = NativeControlRoot(
        measurementService: _FlutterOracleTextMeasure(),
        child: TextField(
          controller: controller,
          minLines: 1,
          maxLines: 5,
          decoration: null,
          style: const TextStyle(fontSize: 20),
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
      ).createElement()..mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(
        const BoxConstraints(maxWidth: 300, maxHeight: 500),
      );
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final editor = _editorNode(before);
      root.dispatchEvent(
        NativeEventDescriptor(nodeId: editor.id, eventType: 'edit'),
        _encodeEditPayload('1\n2\n3\n4\n5\n6', 11, 11, -1, -1),
      );
      owner.flushLayout();
      final after = root.materialiseIncremental(before);
      expect(controller.text, '123456');
      expect(_editorNode(after).frame.height, 30);
      expect(_editorNode(after).frame.height, lessThan(editor.frame.height));
      expect(_editorNode(after).id, editor.id);
      root.deactivate();
      root.unmount();
    },
  );

  group('TextField Widget and Lifecycle Tests', () {
    test('TextField scrollPadding defaults to Flutter-compatible 20px', () {
      expect(const TextField().scrollPadding, const EdgeInsets.all(20.0));
      expect(
        const TextField(scrollPadding: EdgeInsets.zero).scrollPadding,
        EdgeInsets.zero,
      );
    });

    test('TextField admits null or positive maxLines and rejects zero', () {
      expect(() => TextField(maxLines: 0), throwsA(isA<AssertionError>()));
      expect(() => TextField(maxLines: -1), throwsA(isA<AssertionError>()));
      expect(() => const TextField(maxLines: 3), returnsNormally);
      expect(() => const TextField(maxLines: null), returnsNormally);
    });

    test(
      'single-line geometry is stable and measured without wrapping live text',
      () {
        final measure = _RecordingTextMeasure();
        final controller = TextEditingController.fromValue(
          const TextEditingValue(
            text: 'short',
            selection: TextSelection.collapsed(offset: 5),
          ),
        );
        final root = NativeControlRoot(
          measurementService: measure,
          child: TextField(controller: controller),
        ).createElement()..mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(
          const BoxConstraints(maxWidth: 120, maxHeight: 200),
        );
        final before = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final editor = before.nodes.values.singleWhere(
          (node) => node.viewType == const NativeViewType('UITextField'),
        );
        final decoratedEditor = _decorationNode(before, editor);

        expect(decoratedEditor.id, editor.id);
        expect(editor.frame.height, 48);
        expect(measure.requests.single.content, ' ');
        expect(measure.requests.single.maxWidth, double.infinity);
        expect(measure.requests.single.maxLines, 1);
        expect(measure.requests.single.wrappingMode, 'noWrap');

        controller.value = const TextEditingValue(
          text: 'a very long single-line value that exceeds the viewport',
          selection: TextSelection(baseOffset: 7, extentOffset: 19),
        );
        expect(root.layoutNode.needsLayout, isFalse);
        final after = root.materialiseIncremental(before);
        final retained = after[editor.id]!;
        expect(retained.id, editor.id);
        expect(retained.frame, editor.frame);
        expect(retained.properties['selectionBase'], const NativeIntValue(7));
        expect(
          retained.properties['selectionExtent'],
          const NativeIntValue(19),
        );
        expect(measure.requests, hasLength(1));
      },
    );

    test(
      'multiline minimum-height surplus is balanced without centering reserved lines',
      () {
        NativeNode layout({
          required int? minLines,
          required EdgeInsets? padding,
        }) {
          final root = NativeControlRoot(
            measurementService: _FlutterOracleTextMeasure(),
            child: TextField(
              minLines: minLines,
              maxLines: 5,
              style: const TextStyle(fontSize: 12),
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                contentPadding: padding,
              ),
            ),
          ).createElement()..mount(null, null);
          root.layoutNode.attach(LayoutOwner());
          root.layoutNode.layout(
            const BoxConstraints(maxWidth: 300, maxHeight: 300),
          );
          final node = _editorNode(
            root.materialiseIncremental(const NativeTreeSnapshot.empty()),
          );
          root.deactivate();
          root.unmount();
          return node;
        }

        // Independent fake line height is 18. The 56-point minimum adds six
        // points beyond one line + 32 padding: three belong on each side.
        final growing = layout(minLines: 1, padding: null);
        expect(growing.frame.height, 56);
        expect(
          growing.properties['contentPaddingTop'],
          const NativeDoubleValue(19),
        );
        expect(
          growing.properties['contentPaddingBottom'],
          const NativeDoubleValue(19),
        );

        // Explicit zero still participates in the non-collapsed 48 minimum.
        final zero = layout(minLines: 1, padding: EdgeInsets.zero);
        expect(zero.frame.height, 48);
        expect(
          zero.properties['contentPaddingTop'],
          const NativeDoubleValue(15),
        );
        expect(
          zero.properties['contentPaddingBottom'],
          const NativeDoubleValue(15),
        );

        // Reserved native line capacity is content, not surplus to distribute.
        for (final minimum in <int?>[2, null]) {
          final reserved = layout(minLines: minimum, padding: null);
          expect(reserved.frame.height, minimum == 2 ? 68 : 122);
          expect(
            reserved.properties['contentPaddingTop'],
            const NativeDoubleValue(16),
          );
          expect(
            reserved.properties['contentPaddingBottom'],
            const NativeDoubleValue(16),
          );
        }
      },
    );

    test('constraint-only surplus changes update retained editor insets', () {
      final root = NativeControlRoot(
        measurementService: _FlutterOracleTextMeasure(),
        child: const TextField(
          minLines: 1,
          maxLines: 5,
          style: TextStyle(fontSize: 12),
          decoration: InputDecoration(border: OutlineInputBorder()),
        ),
      ).createElement()..mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(
        const BoxConstraints(maxWidth: 300, maxHeight: 300),
      );
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final editor = _editorNode(before);
      root.layoutNode.layout(
        const BoxConstraints(maxWidth: 300, maxHeight: 53),
      );
      final after = root.materialiseIncremental(before);
      final updated = _editorNode(after);
      expect(updated.id, editor.id);
      expect(updated.frame.height, 53);
      expect(
        updated.properties['contentPaddingTop'],
        const NativeDoubleValue(17.5),
      );
      expect(
        updated.properties['contentPaddingBottom'],
        const NativeDoubleValue(17.5),
      );
      for (final key in [
        'text',
        'selectionBase',
        'selectionExtent',
        'composingStart',
        'composingEnd',
        'isFocused',
      ]) {
        expect(updated.properties[key], editor.properties[key]);
      }
      root.deactivate();
      root.unmount();
    });

    test(
      'padding, direction, hint metrics, and defaults own editor geometry',
      () {
        (NativeNode, NativeNode) layout(
          TextField field,
          _RecordingTextMeasure measure,
        ) {
          final root = NativeControlRoot(
            measurementService: measure,
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: field,
            ),
          ).createElement()..mount(null, null);
          root.layoutNode.attach(LayoutOwner());
          root.layoutNode.layout(
            const BoxConstraints(maxWidth: 200, maxHeight: 200),
          );
          final snapshot = root.materialiseIncremental(
            const NativeTreeSnapshot.empty(),
          );
          final editor = _editorNode(snapshot);
          return (_decorationNode(snapshot, editor), editor);
        }

        final defaults = layout(const TextField(), _RecordingTextMeasure());
        expect(defaults.$1.frame.height, 48);
        expect(defaults.$2.frame.top, 0);
        expect(
          defaults.$2.properties['contentPaddingLeft'],
          const NativeDoubleValue(0),
        );
        expect(
          defaults.$2.properties['contentPaddingTop'],
          const NativeDoubleValue(8),
        );
        expect(
          defaults.$2.properties['contentPaddingRight'],
          const NativeDoubleValue(0),
        );
        expect(
          defaults.$2.properties['contentPaddingBottom'],
          const NativeDoubleValue(8),
        );

        final asymmetric = layout(
          const TextField(
            style: TextStyle(fontSize: 30),
            decoration: InputDecoration(
              hintText: 'hint',
              hintStyle: TextStyle(fontSize: 36),
              contentPadding: EdgeInsetsDirectional.fromSTEB(3, 7, 11, 9),
            ),
          ),
          _RecordingTextMeasure(),
        );
        expect(asymmetric.$1.frame.height, closeTo(59.2, 0.0001));
        expect(asymmetric.$2.frame.left, 0);
        expect(asymmetric.$2.frame.top, 0);
        expect(
          asymmetric.$2.properties['contentPaddingLeft'],
          const NativeDoubleValue(11),
        );
        expect(
          asymmetric.$2.properties['contentPaddingRight'],
          const NativeDoubleValue(3),
        );

        final undecorated = layout(
          const TextField(decoration: null),
          _RecordingTextMeasure(),
        );
        expect(undecorated.$1.frame.height, closeTo(19.2, 0.0001));
        expect(
          undecorated.$2.properties['contentPaddingTop'],
          const NativeDoubleValue(0),
        );

        final collapsed = layout(
          const TextField(
            decoration: InputDecoration.collapsed(hintText: 'Collapsed'),
          ),
          _RecordingTextMeasure(),
        );
        expect(collapsed.$1.frame.height, closeTo(19.2, 0.0001));
        expect(
          collapsed.$2.properties['contentPaddingTop'],
          const NativeDoubleValue(0),
        );

        final outlined = layout(
          const TextField(
            decoration: InputDecoration(
              hintText: 'Outlined',
              border: OutlineInputBorder(),
            ),
          ),
          _RecordingTextMeasure(),
        );
        expect(outlined.$1.frame.height, 56);
        expect(outlined.$2.frame.top, 0);
        expect(
          outlined.$2.properties['contentPaddingTop'],
          const NativeDoubleValue(16),
        );
      },
    );

    test('geometry agrees with the recorded Flutter 3.47.2 oracle', () {
      final fixture =
          jsonDecode(_flutterGeometryFixture().readAsStringSync())
              as Map<String, dynamic>;
      final cases = fixture['cases'] as Map<String, dynamic>;

      double oracleHeight(String name) =>
          ((cases[name] as Map<String, dynamic>)['field']
                  as Map<String, dynamic>)['height']
              as double;

      (NativeNode, NativeNode) layout(
        Widget child,
        _FlutterOracleTextMeasure measure,
      ) {
        final root = NativeControlRoot(
          measurementService: measure,
          child: child,
        ).createElement()..mount(null, null);
        root.layoutNode.attach(LayoutOwner());
        root.layoutNode.layout(
          const BoxConstraints(maxWidth: 300, maxHeight: 500),
        );
        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final editor = _editorNode(snapshot);
        return (_decorationNode(snapshot, editor), editor);
      }

      final defaultMeasure = _FlutterOracleTextMeasure();
      final defaultNode = layout(
        const TextField(decoration: InputDecoration(hintText: 'First Field')),
        defaultMeasure,
      );
      expect(defaultNode.$1.frame.height, oracleHeight('default_single_line'));

      final paddedMeasure = _FlutterOracleTextMeasure();
      final paddedNode = layout(
        const TextField(
          style: TextStyle(fontSize: 20),
          decoration: InputDecoration(
            hintText: 'First Field',
            contentPadding: EdgeInsets.all(10),
          ),
        ),
        paddedMeasure,
      );
      expect(
        paddedNode.$1.frame.height,
        oracleHeight('padding_10_font_20_hint'),
      );

      final directionalMeasure = _FlutterOracleTextMeasure();
      final directionalNode = layout(
        const Directionality(
          textDirection: TextDirection.rtl,
          child: TextField(
            style: TextStyle(fontSize: 30),
            decoration: InputDecoration(
              hintText: 'Large hint',
              hintStyle: TextStyle(fontSize: 36),
              contentPadding: EdgeInsetsDirectional.fromSTEB(3, 7, 11, 9),
            ),
          ),
        ),
        directionalMeasure,
      );
      expect(
        directionalNode.$1.frame.height,
        oracleHeight('asymmetric_directional_large_hint'),
      );
      expect(directionalNode.$2.frame.left, 0);
      expect(
        directionalNode.$2.properties['contentPaddingLeft'],
        const NativeDoubleValue(11),
      );
      expect(
        directionalNode.$2.properties['contentPaddingRight'],
        const NativeDoubleValue(3),
      );

      final longMeasure = _FlutterOracleTextMeasure();
      final longNode = layout(
        TextField(
          controller: TextEditingController(
            text:
                'A long single-line value that is much wider than its '
                'viewport. It must scroll horizontally without changing '
                'height.',
          ),
          style: const TextStyle(fontSize: 20),
          decoration: const InputDecoration(contentPadding: EdgeInsets.all(10)),
        ),
        longMeasure,
      );
      expect(
        longNode.$1.frame.height,
        oracleHeight('long_single_line_focused'),
      );
      expect(longMeasure.requests.single.wrappingMode, 'noWrap');
      expect(longMeasure.requests.single.maxWidth, double.infinity);

      final multilineNode = layout(
        TextField(
          controller: TextEditingController(
            text: 'First line\nSecond line\nThird line',
          ),
          maxLines: null,
          style: const TextStyle(fontSize: 20),
          decoration: const InputDecoration(contentPadding: EdgeInsets.all(10)),
        ),
        _FlutterOracleTextMeasure(),
      );
      expect(
        multilineNode.$1.frame.height,
        oracleHeight('multiline_three_lines'),
      );

      for (final entry in <String, String>{
        'fixed_three_lines_empty': '',
        'fixed_three_lines_one_line_content': 'One line',
        'fixed_three_lines_five_line_content': 'One\nTwo\nThree\nFour\nFive',
      }.entries) {
        final fixedNode = layout(
          TextField(
            controller: TextEditingController(text: entry.value),
            maxLines: 3,
            style: const TextStyle(fontSize: 20),
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.all(10),
            ),
          ),
          _FlutterOracleTextMeasure(),
        );
        expect(fixedNode.$1.frame.height, oracleHeight(entry.key));
        expect(fixedNode.$2.frame.height, 110);
      }

      final collapsedNode = layout(
        const TextField(
          decoration: InputDecoration.collapsed(hintText: 'Collapsed'),
        ),
        _FlutterOracleTextMeasure(),
      );
      expect(
        collapsedNode.$1.frame.height,
        oracleHeight('collapsed_single_line'),
      );

      final paddedCollapsedNode = layout(
        const TextField(
          decoration: InputDecoration(
            hintText: 'Collapsed padded',
            isCollapsed: true,
            contentPadding: EdgeInsets.fromLTRB(3, 5, 7, 9),
          ),
        ),
        _FlutterOracleTextMeasure(),
      );
      expect(
        paddedCollapsedNode.$1.frame.height,
        oracleHeight('is_collapsed_with_explicit_padding'),
      );

      final outlinedNode = layout(
        const TextField(
          decoration: InputDecoration(
            hintText: 'Outlined',
            border: OutlineInputBorder(),
          ),
        ),
        _FlutterOracleTextMeasure(),
      );
      expect(
        outlinedNode.$1.frame.height,
        oracleHeight('outline_default_padding'),
      );
      expect(outlinedNode.$2.frame.top, 0);
      expect(
        outlinedNode.$2.properties['contentPaddingTop'],
        const NativeDoubleValue(16),
      );
    });

    test(
      'collapsing a retained field removes top inset and preserves editing state',
      () {
        final controller = TextEditingController.fromValue(
          const TextEditingValue(
            text: 'retained',
            selection: TextSelection(baseOffset: 1, extentOffset: 6),
            composing: TextRange(start: 2, end: 5),
          ),
        );
        final focusNode = FocusNode();
        final measure = _RecordingTextMeasure();
        final owner = LayoutOwner();
        final root = NativeControlRoot(
          measurementService: measure,
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.fromLTRB(8, 18, 8, 12),
            ),
          ),
        ).createElement()..mount(null, null);
        root.layoutNode.attach(owner);
        root.layoutNode.layout(
          const BoxConstraints(maxWidth: 200, maxHeight: 200),
        );
        focusNode.requestFocus();
        final before = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final beforeNode = _editorNode(before);
        final beforeDecoration = _decorationNode(before, beforeNode);

        root.update(
          NativeControlRoot(
            measurementService: measure,
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              decoration: const InputDecoration.collapsed(
                hintText: 'Collapsed',
              ),
            ),
          ),
        );
        owner.flushLayout();
        final after = root.materialiseIncremental(before);
        final afterNode = _editorNode(after);
        final afterDecoration = _decorationNode(after, afterNode);

        expect(afterNode.id, beforeNode.id);
        expect(afterDecoration.frame.height, closeTo(19.2, 0.0001));
        expect(
          afterDecoration.frame.height,
          lessThan(beforeDecoration.frame.height),
        );
        expect(
          afterNode.properties['contentPaddingTop'],
          const NativeDoubleValue(0),
        );
        expect(
          afterNode.properties['contentPaddingBottom'],
          const NativeDoubleValue(0),
        );
        expect(afterNode.properties['isFocused'], const NativeBoolValue(true));
        for (final name in const [
          'text',
          'selectionBase',
          'selectionExtent',
          'composingStart',
          'composingEnd',
        ]) {
          expect(afterNode.properties[name], beforeNode.properties[name]);
        }
      },
    );

    test('multiline text remains wrapping and grows from live content', () {
      final measure = _RecordingTextMeasure();
      final controller = TextEditingController(text: 'short');
      final root = NativeControlRoot(
        measurementService: measure,
        child: TextField(controller: controller, maxLines: null),
      ).createElement()..mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      const constraints = BoxConstraints(maxWidth: 100, maxHeight: 400);
      root.layoutNode.layout(constraints);
      final beforeHeight = root.layoutNode.size.height;

      controller.text = List<String>.filled(80, 'x').join();
      owner.flushLayout();

      expect(measure.requests.last.maxWidth, 100);
      expect(measure.requests.last.wrappingMode, 'wrap');
      expect(measure.requests.last.content, controller.text);
      expect(root.layoutNode.size.height, greaterThan(beforeHeight));
    });

    test(
      'fixed maxLines reserves its viewport, caps overflow, and retains editor state',
      () {
        final measure = _FlutterOracleTextMeasure();
        final controller = TextEditingController();
        final focusNode = FocusNode();
        final root = NativeControlRoot(
          measurementService: measure,
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            maxLines: 3,
            style: const TextStyle(fontSize: 20),
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.all(10),
            ),
          ),
        ).createElement()..mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(
          const BoxConstraints(maxWidth: 300, maxHeight: 500),
        );
        focusNode.requestFocus();
        final before = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final beforeEditor = _editorNode(before);
        final beforeDecoration = _decorationNode(before, beforeEditor);

        expect(beforeEditor.viewType, const NativeViewType('NativelyTextView'));
        expect(beforeEditor.frame.height, 110);
        expect(beforeDecoration.frame.height, 110);
        expect(
          measure.requests.where((request) => request.maxLines == 3),
          isNotEmpty,
        );

        controller.value = const TextEditingValue(
          text: 'One\nTwo\nThree\nFour\nFive',
          selection: TextSelection(baseOffset: 4, extentOffset: 13),
          composing: TextRange(start: 8, end: 13),
        );
        owner.flushLayout();
        final after = root.materialiseIncremental(before);
        final afterEditor = _editorNode(after);
        final afterDecoration = _decorationNode(after, afterEditor);

        expect(afterEditor.id, beforeEditor.id);
        expect(afterEditor.frame.height, 110);
        expect(afterDecoration.frame.height, 110);
        expect(
          afterEditor.properties['isFocused'],
          const NativeBoolValue(true),
        );
        expect(
          afterEditor.properties['selectionBase'],
          const NativeIntValue(4),
        );
        expect(
          afterEditor.properties['selectionExtent'],
          const NativeIntValue(13),
        );
        expect(
          afterEditor.properties['composingStart'],
          const NativeIntValue(8),
        );
        expect(
          afterEditor.properties['composingEnd'],
          const NativeIntValue(13),
        );
      },
    );

    for (final nativeEdit in [false, true]) {
      test(
        'fixed multiline does not invalidate layout for ${nativeEdit ? "native" : "controller"} edits',
        () {
          final measure = _FlutterOracleTextMeasure();
          final controller = TextEditingController();
          final root = NativeControlRoot(
            measurementService: measure,
            child: TextField(controller: controller, maxLines: 5),
          ).createElement()..mount(null, null);
          final owner = LayoutOwner();
          root.layoutNode.attach(owner);
          root.layoutNode.layout(
            const BoxConstraints(maxWidth: 300, maxHeight: 500),
          );
          final before = root.materialiseIncremental(
            const NativeTreeSnapshot.empty(),
          );
          final editor = _editorNode(before);
          final measurementCount = measure.requests.length;

          for (final length in [10, 10000]) {
            final text = List.filled(length, 'x').join();
            if (nativeEdit) {
              root.dispatchEvent(
                NativeEventDescriptor(nodeId: editor.id, eventType: 'edit'),
                _encodeEditPayload(text, length, length, -1, -1),
              );
            } else {
              controller.text = text;
            }
            expect(controller.text, text);
            expect(root.layoutNode.needsLayout, isFalse);
            owner.flushLayout();
            expect(measure.requests, hasLength(measurementCount));
            final after = root.materialiseIncremental(before);
            expect(_editorNode(after).frame, editor.frame);
            expect(_editorNode(after).id, editor.id);
          }
          root.deactivate();
          root.unmount();
          controller.dispose();
        },
      );
    }

    test('minLines validation matches the pinned constructor contract', () {
      for (final minimum in [0, -1, 6]) {
        expect(
          () => TextField(minLines: minimum, maxLines: 5),
          throwsA(isA<AssertionError>()),
        );
        expect(
          () => TextFormField(minLines: minimum, maxLines: 5),
          throwsA(isA<AssertionError>()),
        );
      }
      expect(const TextField().minLines, isNull);
      expect(TextFormField().minLines, isNull);
    });

    for (final form in [false, true]) {
      for (final minimum in [1, 3, 5]) {
        test(
          'minLines $minimum grows and shrinks against Flutter oracle (form=$form)',
          () {
            final fixture =
                jsonDecode(_flutterGeometryFixture().readAsStringSync())
                    as Map<String, dynamic>;
            final cases = fixture['cases'] as Map<String, dynamic>;
            final controller = TextEditingController(text: 'line');
            final measure = _FlutterOracleTextMeasure();
            final root = NativeControlRoot(
              measurementService: measure,
              child: form
                  ? TextFormField(
                      controller: controller,
                      minLines: minimum,
                      maxLines: 5,
                      decoration: null,
                      style: const TextStyle(fontSize: 20),
                    )
                  : TextField(
                      controller: controller,
                      minLines: minimum,
                      maxLines: 5,
                      decoration: null,
                      style: const TextStyle(fontSize: 20),
                    ),
            ).createElement()..mount(null, null);
            final owner = LayoutOwner();
            root.layoutNode.attach(owner);
            root.layoutNode.layout(
              const BoxConstraints(maxWidth: 300, maxHeight: 500),
            );
            final before = root.materialiseIncremental(
              const NativeTreeSnapshot.empty(),
            );
            final id = _editorNode(before).id;
            for (final count in [1, 2, 3, 4, 5, 7, 3, 1]) {
              controller.text = List.filled(count, 'line').join('\n');
              owner.flushLayout();
              final after = root.materialiseIncremental(before);
              final expected =
                  (cases['min_${minimum}_max_5_content_$count']
                          as Map<String, dynamic>)['field']
                      as Map<String, dynamic>;
              expect(_editorNode(after).frame.height, expected['height']);
              expect(_editorNode(after).id, id);
            }
          },
        );
      }
    }

    test(
      'minLines one with no maximum grows to seven native-measured lines',
      () {
        final fixture =
            jsonDecode(_flutterGeometryFixture().readAsStringSync())
                as Map<String, dynamic>;
        final cases = fixture['cases'] as Map<String, dynamic>;
        final controller = TextEditingController();
        final root = NativeControlRoot(
          measurementService: _FlutterOracleTextMeasure(),
          child: TextField(
            controller: controller,
            minLines: 1,
            maxLines: null,
            decoration: null,
            style: const TextStyle(fontSize: 20),
          ),
        ).createElement()..mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(
          const BoxConstraints(maxWidth: 300, maxHeight: 500),
        );
        final before = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final editor = _editorNode(before);
        final text = List.filled(7, 'line').join('\n');
        root.dispatchEvent(
          NativeEventDescriptor(nodeId: editor.id, eventType: 'edit'),
          _encodeEditPayload(text, text.length, text.length, -1, -1),
        );
        owner.flushLayout();
        final after = root.materialiseIncremental(before);
        final expected =
            (cases['min_1_max_null_content_7'] as Map<String, dynamic>)['field']
                as Map<String, dynamic>;
        expect(_editorNode(after).frame.height, expected['height']);
        expect(_editorNode(after).id, editor.id);
        expect(
          _editorNode(after).properties['selectionBase'],
          NativeIntValue(text.length),
        );
        expect(controller.selection.extentOffset, text.length);
      },
    );

    test(
      'single-line boundary replaces editor identity and preserves logical state',
      () {
        final controller = TextEditingController.fromValue(
          const TextEditingValue(
            text: 'hello world',
            selection: TextSelection(baseOffset: 2, extentOffset: 8),
            composing: TextRange(start: 2, end: 8),
          ),
        );
        final focus = FocusNode();
        final scheduler = DeterministicScheduler();
        NativeControlRoot build(int lines) => NativeControlRoot(
          measurementService: _FlutterOracleTextMeasure(),
          child: TextField(
            controller: controller,
            focusNode: focus,
            maxLines: lines,
            autofillHints: const [AutofillHints.name],
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.all(10),
            ),
          ),
        );
        final root = build(5).createElement()
          ..assignScheduler(scheduler)
          ..mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(
          const BoxConstraints(maxWidth: 300, maxHeight: 500),
        );
        focus.requestFocus();
        var before = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final value = controller.value;
        for (final lines in [1, 5]) {
          final old = _editorNode(before);
          root.update(build(lines));
          scheduler.flush();
          owner.flushLayout();
          final after = root.materialiseIncremental(before);
          final replacement = _editorNode(after);
          expect(replacement.id, isNot(old.id));
          expect(after[old.id], isNull);
          expect(
            replacement.viewType,
            NativeViewType(lines == 1 ? 'UITextField' : 'NativelyTextView'),
          );
          expect(controller.value, value);
          expect(focus.hasFocus, isTrue);
          expect(
            replacement.properties['isFocused'],
            const NativeBoolValue(true),
          );
          expect(
            replacement.properties['selectionBase'],
            const NativeIntValue(2),
          );
          expect(
            replacement.properties['selectionExtent'],
            const NativeIntValue(8),
          );
          expect(
            replacement.properties['composingStart'],
            const NativeIntValue(2),
          );
          expect(
            replacement.properties['composingEnd'],
            const NativeIntValue(8),
          );
          expect(
            replacement.properties['autofillEnabled'],
            const NativeBoolValue(true),
          );
          before = after;
        }
      },
    );

    test(
      'controllerless ListView editor retains native-reported focus on replacement',
      () async {
        final scheduler = DeterministicScheduler();
        NativeControlRoot build(int lines) => NativeControlRoot(
          measurementService: _FlutterOracleTextMeasure(),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: MediaQuery(
              data: const MediaQueryData(size: Size(300, 500)),
              child: ListView(
                children: [
                  const SizedBox(height: 40),
                  TextField(maxLines: lines),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        );
        final root = build(5).createElement()
          ..assignScheduler(scheduler)
          ..mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 500)));
        var before = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final original = _editorNode(before);
        root.dispatchEvent(
          NativeEventDescriptor(nodeId: original.id, eventType: 'focusChange'),
          Uint8List.fromList([1]),
        );
        root.dispatchEvent(
          NativeEventDescriptor(nodeId: original.id, eventType: 'edit'),
          _encodeEditPayload('hello world', 2, 8, -1, -1),
        );
        for (final lines in [1, 5]) {
          root.update(build(lines));
          scheduler.flush();
          owner.flushLayout();
          final after = root.materialiseIncremental(before);
          final replacement = _editorNode(after);
          expect(
            replacement.properties['isFocused'],
            const NativeBoolValue(true),
          );
          expect(
            replacement.properties['text'],
            const NativeStringValue('hello world'),
          );
          expect(
            replacement.properties['selectionBase'],
            const NativeIntValue(2),
          );
          expect(
            replacement.properties['selectionExtent'],
            const NativeIntValue(8),
          );
          before = after;
        }
        await Future<void>.delayed(Duration.zero);
        root.deactivate();
        root.unmount();
      },
    );

    test('TextField creates a native node of type UITextField', () {
      final controller = TextEditingController(text: 'Initial text');
      final root = NativeControlRoot(
        child: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'Enter name'),
        ),
      ).createElement();

      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));

      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );

      expect(snapshot.nodeCount, 3);
      final textNode = _editorNode(snapshot);
      expect(textNode.viewType, const NativeViewType('UITextField'));
      expect(
        textNode.properties['text'],
        const NativeStringValue('Initial text'),
      );
      expect(
        textNode.properties['placeholder'],
        const NativeStringValue('Enter name'),
      );
      expect(textNode.properties['isFocused'], const NativeBoolValue(false));
      expect(textNode.properties['readOnly'], const NativeBoolValue(false));
      expect(textNode.properties['obscureText'], const NativeBoolValue(false));
      expect(textNode.eventTypes, contains('edit'));
      expect(textNode.eventTypes, contains('submit'));
      expect(textNode.eventTypes, contains('focusChange'));
    });

    test('Multiline TextField creates UITextView', () {
      final root = const NativeControlRoot(
        child: TextField(
          minLines: 2,
          maxLines: 5,
          decoration: InputDecoration(
            hintText: 'Enter your message',
            hintStyle: TextStyle(fontSize: 18, color: Color(0xFF123456)),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));

      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );

      final textNode = _editorNode(snapshot);
      expect(textNode.viewType, const NativeViewType('NativelyTextView'));
      expect(
        textNode.properties['placeholder'],
        const NativeStringValue('Enter your message'),
      );
      expect(
        textNode.properties['placeholderFontSize'],
        const NativeDoubleValue(18),
      );
      expect(
        textNode.properties['placeholderColor'],
        const NativeColorValue(0xFF123456),
      );
      expect(
        textNode.properties.containsKey('obscureText'),
        isFalse,
        reason: 'Secure entry is admitted only for single-line UITextField.',
      );
    });

    test('TextField properties pass keyboard and styling configuration', () {
      final root = const NativeControlRoot(
        child: TextField(
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.send,
          textCapitalization: TextCapitalization.words,
          obscureText: true,
          readOnly: true,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF00FF00),
          ),
          textAlign: TextAlign.center,
        ),
      ).createElement();

      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));

      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final node = _editorNode(snapshot);

      expect(
        node.properties['keyboardType'],
        NativeIntValue(TextInputType.emailAddress.indexCode),
      );
      expect(
        node.properties['textInputAction'],
        NativeIntValue(TextInputAction.send.indexCode),
      );
      expect(
        node.properties['textCapitalization'],
        NativeIntValue(TextCapitalization.words.indexCode),
      );
      expect(node.properties['obscureText'], const NativeBoolValue(true));
      expect(node.properties['readOnly'], const NativeBoolValue(true));
      expect(node.properties['fontSize'], const NativeDoubleValue(18.0));
      expect(node.properties['fontWeight'], const NativeIntValue(700));
      expect(node.properties['textColor'], const NativeColorValue(0xFF00FF00));
      expect(node.properties['textAlign'], const NativeIntValue(2)); // center
    });

    test('TextField resolves state borders with Flutter fallback order', () {
      const base = OutlineInputBorder(
        borderSide: BorderSide(color: Color(0xFF111111)),
      );
      const enabled = OutlineInputBorder(
        borderSide: BorderSide(color: Color(0xFF222222)),
      );
      const focused = OutlineInputBorder(
        borderSide: BorderSide(color: Color(0xFF333333)),
      );
      const disabled = OutlineInputBorder(
        borderSide: BorderSide(color: Color(0xFF444444)),
      );
      NativeColorValue borderColor(
        InputDecoration decoration, {
        bool enabled = true,
        bool focused = false,
      }) {
        final focusNode = FocusNode();
        final root = NativeControlRoot(
          child: TextField(
            enabled: enabled,
            focusNode: focusNode,
            decoration: decoration,
          ),
        ).createElement();
        root.mount(null, null);
        root.layoutNode.attach(LayoutOwner());
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
        var snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        if (focused) {
          focusNode.requestFocus();
          snapshot = root.materialiseIncremental(snapshot);
        }
        final editor = _editorNode(snapshot);
        final value =
            _decorationNode(snapshot, editor).properties['borderColor']!
                as NativeColorValue;
        return value;
      }

      expect(
        borderColor(
          const InputDecoration(
            border: base,
            enabledBorder: enabled,
            focusedBorder: focused,
            disabledBorder: disabled,
          ),
        ),
        const NativeColorValue(0xFF222222),
      );
      expect(
        borderColor(
          const InputDecoration(
            border: base,
            enabledBorder: enabled,
            focusedBorder: focused,
            disabledBorder: disabled,
          ),
          focused: true,
        ),
        const NativeColorValue(0xFF333333),
      );
      expect(
        borderColor(
          const InputDecoration(
            border: base,
            enabledBorder: enabled,
            focusedBorder: focused,
            disabledBorder: disabled,
          ),
          enabled: false,
          focused: true,
        ),
        const NativeColorValue(0xFF444444),
      );
      expect(
        borderColor(const InputDecoration(border: base), focused: true),
        const NativeColorValue(0xFF111111),
      );

      final defaultProperties = const TextField().properties;
      expect(defaultProperties['borders'], isNotNull);
      expect(defaultProperties['borderRadiusCorners'], isNotNull);
    });

    test('InputBorder.none and underline encode distinct native borders', () {
      final none = const TextField(
        decoration: InputDecoration(border: InputBorder.none),
      ).properties;
      expect(none['borderWidth'], const NativeDoubleValue(0));
      expect(none['borderStyle'], NativeIntValue(BorderStyle.none.index));
      expect(none['borders'], isNull);

      final underline = const TextField(
        decoration: InputDecoration(
          border: UnderlineInputBorder(
            borderSide: BorderSide(
              color: Color(0xFF123456),
              width: 3,
              style: BorderStyle.solid,
            ),
          ),
        ),
      ).properties;
      expect(
        underline['borders'],
        const NativeStringValue(
          '0.0,4278190080,0;0.0,4278190080,0;'
          '3.0,4279383126,1;0.0,4278190080,0',
        ),
      );
      expect(underline['borderRadiusCorners'], isNotNull);
    });

    test('unsupported or invalid decoration states fail loudly', () {
      expect(
        () => const TextField(
          decoration: InputDecoration(filled: true),
        ).properties,
        throwsUnsupportedError,
      );
      expect(
        () => const TextField(
          decoration: InputDecoration(
            contentPadding: EdgeInsets.only(left: -1),
          ),
        ).properties,
        throwsArgumentError,
      );
      expect(
        () => const TextField(
          decoration: InputDecoration(
            border: OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.elliptical(4, 8)),
            ),
          ),
        ).properties,
        throwsArgumentError,
      );
      for (final decoration in <InputDecoration>[
        const InputDecoration(prefixIcon: Text('prefix icon')),
        const InputDecoration(prefix: Text('prefix')),
        const InputDecoration(suffix: Text('suffix')),
      ]) {
        expect(
          () => TextField(decoration: decoration).properties,
          throwsA(
            isA<UnsupportedError>().having(
              (error) => error.message,
              'message',
              contains('native accessory mapping'),
            ),
          ),
        );
      }
    });

    test(
      'TextField propagates independent text, hint, fill, padding and outline styling',
      () {
        final root = const NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: TextField(
              style: TextStyle(
                color: Color(0xFF102030),
                fontSize: 18,
                fontWeight: FontWeight.bold,
                fontStyle: FontStyle.italic,
                fontFamily: 'Editor Family',
              ),
              decoration: InputDecoration(
                hintText: 'Hint',
                hintStyle: TextStyle(
                  color: Color(0xFF506070),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  fontFamily: 'Hint Family',
                ),
                filled: true,
                fillColor: Color(0xFFF0F1F2),
                contentPadding: EdgeInsetsDirectional.fromSTEB(13, 7, 17, 9),
                border: OutlineInputBorder(
                  borderSide: BorderSide(color: Color(0xFFABCDEF), width: 2),
                  borderRadius: BorderRadius.all(Radius.circular(8)),
                ),
              ),
            ),
          ),
        ).createElement();

        root.mount(null, null);
        root.layoutNode.attach(LayoutOwner());
        root.layoutNode.layout(BoxConstraints.tight(const Size(240, 56)));
        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final node = _editorNode(snapshot);
        final decorationNode = _decorationNode(snapshot, node);

        expect(
          node.properties['textColor'],
          const NativeColorValue(0xFF102030),
        );
        expect(node.properties['fontSize'], const NativeDoubleValue(18));
        expect(node.properties['fontWeight'], const NativeIntValue(700));
        expect(node.properties['fontStyle'], const NativeIntValue(1));
        expect(
          node.properties['fontFamily'],
          const NativeStringValue('Editor Family'),
        );
        expect(
          node.properties['placeholderColor'],
          const NativeColorValue(0xFF506070),
        );
        expect(
          node.properties['placeholderFontSize'],
          const NativeDoubleValue(12),
        );
        expect(
          node.properties['placeholderFontWeight'],
          const NativeIntValue(500),
        );
        expect(
          node.properties['placeholderFontFamily'],
          const NativeStringValue('Hint Family'),
        );
        expect(
          decorationNode.properties['backgroundColor'],
          const NativeColorValue(0xFFF0F1F2),
        );
        expect(
          node.properties['contentPaddingLeft'],
          const NativeDoubleValue(17),
        );
        expect(
          node.properties['contentPaddingTop'],
          const NativeDoubleValue(7),
        );
        expect(
          node.properties['contentPaddingRight'],
          const NativeDoubleValue(13),
        );
        expect(
          node.properties['contentPaddingBottom'],
          const NativeDoubleValue(9),
        );
        expect(
          decorationNode.properties['borderWidth'],
          const NativeDoubleValue(2),
        );
        expect(
          decorationNode.properties['borderColor'],
          const NativeColorValue(0xFFABCDEF),
        );
        expect(
          decorationNode.properties['borderRadius'],
          const NativeDoubleValue(8),
        );
      },
    );

    test(
      'focus border change preserves identity and editing command properties',
      () {
        final controller = TextEditingController.fromValue(
          const TextEditingValue(
            text: 'editing',
            selection: TextSelection(baseOffset: 1, extentOffset: 5),
            composing: TextRange(start: 0, end: 7),
          ),
        );
        final focusNode = FocusNode();
        final root = NativeControlRoot(
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            decoration: const InputDecoration(
              enabledBorder: OutlineInputBorder(
                borderSide: BorderSide(color: Color(0xFF111111)),
              ),
              focusedBorder: OutlineInputBorder(
                borderSide: BorderSide(color: Color(0xFF222222)),
              ),
            ),
          ),
        ).createElement();

        root.mount(null, null);
        root.layoutNode.attach(LayoutOwner());
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
        final first = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final firstNode = _editorNode(first);
        final firstDecoration = _decorationNode(first, firstNode);

        focusNode.requestFocus();
        final second = root.materialiseIncremental(first);
        final secondNode = _editorNode(second);
        final secondDecoration = _decorationNode(second, secondNode);

        expect(secondNode.id, firstNode.id);
        expect(secondNode.properties['isFocused'], const NativeBoolValue(true));
        expect(
          secondDecoration.properties['borderColor'],
          const NativeColorValue(0xFF222222),
        );
        expect(secondDecoration.id, firstDecoration.id);
        for (final name in const [
          'text',
          'selectionBase',
          'selectionExtent',
          'composingStart',
          'composingEnd',
        ]) {
          expect(secondNode.properties[name], firstNode.properties[name]);
        }
        expect(root.changeSet.propertyChangedNodeIds, {firstNode.id});
        expect(root.changeSet.frameChangedNodeIds, isEmpty);
      },
    );

    test(
      'style-only update changes only visual properties and preserves native identity',
      () {
        final controller = TextEditingController.fromValue(
          const TextEditingValue(
            text: 'stable',
            selection: TextSelection.collapsed(offset: 3),
            composing: TextRange(start: 1, end: 4),
          ),
        );
        TextField field(Color textColor, Color hintColor) => TextField(
          controller: controller,
          style: TextStyle(color: textColor),
          decoration: InputDecoration(
            hintText: 'Independent hint',
            hintStyle: TextStyle(color: hintColor),
            border: InputBorder.none,
          ),
        );
        final root = NativeControlRoot(
          child: field(const Color(0xFF101010), const Color(0xFF202020)),
        ).createElement();

        root.mount(null, null);
        root.layoutNode.attach(LayoutOwner());
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
        final first = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final firstNode = _editorNode(first);

        root.update(
          NativeControlRoot(
            child: field(const Color(0xFF303030), const Color(0xFF404040)),
          ),
        );
        final second = root.materialiseIncremental(first);
        final secondNode = _editorNode(second);
        final changedProperties = secondNode.properties.keys.where(
          (key) => secondNode.properties[key] != firstNode.properties[key],
        );

        expect(secondNode.id, firstNode.id);
        expect(changedProperties.toSet(), {'textColor', 'placeholderColor'});
        for (final name in const [
          'text',
          'selectionBase',
          'selectionExtent',
          'composingStart',
          'composingEnd',
        ]) {
          expect(secondNode.properties[name], firstNode.properties[name]);
        }
        expect(root.changeSet.propertyChangedNodeIds, {firstNode.id});
        expect(root.changeSet.frameChangedNodeIds, isEmpty);
      },
    );

    test('border fill and padding updates mutate the same native editor', () {
      final controller = TextEditingController.fromValue(
        const TextEditingValue(
          text: 'retained editor',
          selection: TextSelection(baseOffset: 2, extentOffset: 9),
          composing: TextRange(start: 2, end: 8),
        ),
      );
      TextField field({required double inset, required Color color}) =>
          TextField(
            controller: controller,
            decoration: InputDecoration(
              filled: true,
              fillColor: color,
              contentPadding: EdgeInsets.all(inset),
              border: OutlineInputBorder(
                borderSide: BorderSide(color: color, width: inset / 4),
              ),
            ),
          );
      final root = NativeControlRoot(
        child: field(inset: 8, color: const Color(0xFF112233)),
      ).createElement()..mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(240, 64)));
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final beforeEditor = _editorNode(before);

      root.update(
        NativeControlRoot(
          child: field(inset: 12, color: const Color(0xFF445566)),
        ),
      );
      owner.flushLayout();
      final after = root.materialiseIncremental(before);
      final afterEditor = _editorNode(after);

      expect(
        after.nodeCount,
        3,
        reason: 'root, passive decoration and native editor',
      );
      expect(afterEditor.id, beforeEditor.id);
      expect(afterEditor.parentId, beforeEditor.parentId);
      expect(
        afterEditor.properties['backgroundColor'],
        const NativeColorValue(0xFF445566),
      );
      expect(
        afterEditor.properties['borderColor'],
        const NativeColorValue(0xFF445566),
      );
      expect(
        afterEditor.properties['contentPaddingTop'],
        const NativeDoubleValue(12),
      );
      for (final name in const [
        'text',
        'selectionBase',
        'selectionExtent',
        'composingStart',
        'composingEnd',
      ]) {
        expect(afterEditor.properties[name], beforeEditor.properties[name]);
      }
      expect(root.changeSet.removedNodeIds, isEmpty);
      expect(root.changeSet.propertyChangedNodeIds, {beforeEditor.id});
    });

    test('Host edit event updates controller and invokes onChanged', () {
      final controller = TextEditingController(text: 'Initial');
      String? changedText;
      final root = NativeControlRoot(
        child: TextField(
          controller: controller,
          onChanged: (text) => changedText = text,
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final editorId = _editorNode(snapshot).id;

      // Simulate native host sending an edit event
      final payload = _encodeEditPayload('Typed text', 10, 10, -1, -1);

      root.dispatchEvent(
        NativeEventDescriptor(nodeId: editorId, eventType: 'edit'),
        payload,
      );

      expect(controller.text, 'Typed text');
      expect(controller.selection.baseOffset, 10);
      expect(controller.selection.extentOffset, 10);
      expect(changedText, 'Typed text');
    });

    test(
      'native selection is adopted without replay during unrelated dirtiness',
      () {
        const initialText = 'Autofocus should put the caret here';
        const nativeText =
            'Autofocus should put the caret here while this field stays lengthy';
        final controller = TextEditingController(text: initialText);
        final focusNode = FocusNode();
        final root = NativeControlRoot(
          child: TextField(controller: controller, focusNode: focusNode),
        ).createElement();

        root.mount(null, null);
        root.layoutNode.attach(LayoutOwner());
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
        final snapshot1 = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final editorId = _editorNode(snapshot1).id;

        root.dispatchEvent(
          NativeEventDescriptor(nodeId: editorId, eventType: 'edit'),
          _encodeEditPayload(nativeText, 0, 9, -1, -1),
        );

        // A handle drag produces several native ranges. The latest range is
        // observable through the controller, but none of those transient
        // ranges becomes a command back to the horizontally scrolling field.
        root.dispatchEvent(
          NativeEventDescriptor(nodeId: editorId, eventType: 'edit'),
          _encodeEditPayload(nativeText, 0, nativeText.length, -1, -1),
        );
        expect(controller.selection.baseOffset, 0);
        expect(controller.selection.extentOffset, nativeText.length);

        // Unrelated focus dirtiness must not replay the adopted native range.
        root.dispatchEvent(
          NativeEventDescriptor(nodeId: editorId, eventType: 'focusChange'),
          Uint8List.fromList([1]),
        );
        final snapshot2 = root.materialiseIncremental(snapshot1);
        final properties = snapshot2[editorId]!.properties;
        expect(properties['text'], const NativeStringValue(nativeText));
        expect(properties['selectionBase'], const NativeIntValue(0));
        expect(
          properties['selectionExtent'],
          const NativeIntValue(nativeText.length),
        );
        final observations = root.captureNativeObservations(snapshot1);
        final mutations = const NativeDiffer()
            .diff(
              previous: observations.snapshot,
              next: snapshot2,
              changeSet: root.changeSet,
            )
            .mutations;
        expect(
          mutations.whereType<SetPropertyMutation>().where(
            (m) => [
              'text',
              'selectionBase',
              'selectionExtent',
              'composingStart',
              'composingEnd',
            ].contains(m.name),
          ),
          isEmpty,
        );
        observations.acknowledge();
        root.acknowledgePendingMutations();

        // A subsequent controller change is explicitly Dart-authored and must
        // replace that command projection.
        controller.selection = const TextSelection(
          baseOffset: 0,
          extentOffset: 16,
        );
        final snapshot3 = root.materialiseIncremental(snapshot2);
        final commanded = snapshot3[editorId]!.properties;
        expect(commanded['selectionBase'], const NativeIntValue(0));
        expect(commanded['selectionExtent'], const NativeIntValue(16));
      },
    );

    test('Binary wire payload decodes properly in host edit event', () {
      final controller = TextEditingController(text: 'Start');
      final root = NativeControlRoot(
        child: TextField(controller: controller),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final editorId = _editorNode(snapshot).id;

      final encoded = _encodeEditPayload('Binary text', 6, 11, 0, 6);

      root.dispatchEvent(
        NativeEventDescriptor(nodeId: editorId, eventType: 'edit'),
        encoded,
      );

      expect(controller.text, 'Binary text');
      expect(controller.selection.baseOffset, 6);
      expect(controller.selection.extentOffset, 11);
      expect(controller.value.composing.start, 0);
      expect(controller.value.composing.end, 6);
      expect(
        () => root.dispatchEvent(
          NativeEventDescriptor(nodeId: editorId, eventType: 'edit'),
          'not binary',
        ),
        throwsFormatException,
      );
    });

    test('Host submit invokes onEditingComplete before onSubmitted', () {
      final controller = TextEditingController(text: 'Submitted text');
      final callbacks = <String>[];
      final root = NativeControlRoot(
        child: TextField(
          controller: controller,
          onEditingComplete: () => callbacks.add('complete'),
          onSubmitted: (text) => callbacks.add('submit:$text'),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final editorId = _editorNode(snapshot).id;

      root.dispatchEvent(
        NativeEventDescriptor(nodeId: editorId, eventType: 'submit'),
        _encodeSubmitPayload('Submitted text'),
      );

      expect(callbacks, ['complete', 'submit:Submitted text']);
    });

    test('Default completion clears composing and unfocuses before submit', () {
      final controller = TextEditingController.fromValue(
        const TextEditingValue(
          text: 'hello',
          selection: TextSelection.collapsed(offset: 5),
          composing: TextRange(start: 0, end: 5),
        ),
      );
      final focusNode = FocusNode();
      bool? focusedDuringSubmit;
      TextRange? composingDuringSubmit;
      final root = NativeControlRoot(
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) {
            focusedDuringSubmit = focusNode.hasFocus;
            composingDuringSubmit = controller.value.composing;
          },
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final editorId = _editorNode(snapshot).id;
      expect(focusNode.hasFocus, isTrue);
      var scheduledFlushes = 0;
      root.onWorkScheduled = () => scheduledFlushes++;

      root.dispatchEvent(
        NativeEventDescriptor(nodeId: editorId, eventType: 'submit'),
        _encodeSubmitPayload('hello'),
      );

      expect(focusedDuringSubmit, isFalse);
      expect(composingDuringSubmit, TextRange.empty);
      expect(focusNode.hasFocus, isFalse);
      expect(
        scheduledFlushes,
        greaterThan(0),
        reason: 'the native unfocus property must be committed after submit',
      );
    });

    test(
      'Next traverses in tree order, skips ineligible fields, and preserves editors',
      () {
        final firstController = TextEditingController.fromValue(
          const TextEditingValue(
            text: 'first',
            selection: TextSelection(baseOffset: 1, extentOffset: 4),
            composing: TextRange(start: 0, end: 5),
          ),
        );
        final disabledController = TextEditingController.fromValue(
          const TextEditingValue(
            text: 'disabled',
            selection: TextSelection.collapsed(offset: 3),
          ),
        );
        final blockedController = TextEditingController.fromValue(
          const TextEditingValue(
            text: 'blocked',
            selection: TextSelection.collapsed(offset: 2),
          ),
        );
        final lastController = TextEditingController.fromValue(
          const TextEditingValue(
            text: 'last',
            selection: TextSelection(baseOffset: 1, extentOffset: 3),
          ),
        );
        final firstFocus = FocusNode();
        final disabledFocus = FocusNode();
        final blockedFocus = FocusNode(canRequestFocus: false);
        final lastFocus = FocusNode();
        bool? firstFocusedDuringSubmit;
        bool? lastFocusedDuringSubmit;
        final root = NativeControlRoot(
          child: Column(
            children: [
              SizedBox(
                width: 200,
                height: 48,
                child: TextField(
                  controller: firstController,
                  focusNode: firstFocus,
                  autofocus: true,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) {
                    firstFocusedDuringSubmit = firstFocus.hasFocus;
                    lastFocusedDuringSubmit = lastFocus.hasFocus;
                  },
                ),
              ),
              SizedBox(
                width: 200,
                height: 48,
                child: TextField(
                  controller: disabledController,
                  focusNode: disabledFocus,
                  enabled: false,
                ),
              ),
              SizedBox(
                width: 200,
                height: 48,
                child: TextField(
                  controller: blockedController,
                  focusNode: blockedFocus,
                ),
              ),
              SizedBox(
                width: 200,
                height: 48,
                child: TextField(
                  controller: lastController,
                  focusNode: lastFocus,
                ),
              ),
            ],
          ),
        ).createElement();

        root.mount(null, null);
        root.layoutNode.attach(LayoutOwner());
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 192)));
        final before = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final beforeEditors = _editorNodes(before);
        final firstEditorId = beforeEditors[0].id;
        final lastEditorId = beforeEditors[3].id;

        root.dispatchEvent(
          NativeEventDescriptor(nodeId: firstEditorId, eventType: 'submit'),
          _encodeSubmitPayload('first'),
        );
        final after = root.materialiseIncremental(before);
        expect(root.stagePendingMutations(), <NativeMutation>[
          SetPropertyMutation(
            id: firstEditorId,
            name: 'isFocused',
            value: const NativeBoolValue(false),
          ),
          SetPropertyMutation(
            id: lastEditorId,
            name: 'isFocused',
            value: const NativeBoolValue(true),
          ),
          SetPropertyMutation(
            id: lastEditorId,
            name: 'selectionBase',
            value: const NativeIntValue(1),
          ),
          SetPropertyMutation(
            id: lastEditorId,
            name: 'selectionExtent',
            value: const NativeIntValue(3),
          ),
        ]);
        root.acknowledgePendingMutations();

        expect(
          root.changeSet.propertyChangedNodeIds
              .where((id) => id == firstEditorId || id == lastEditorId)
              .toList(),
          <NativeNodeId>[lastEditorId, firstEditorId],
          reason: 'The destination focus mutation must precede stale unfocus.',
        );
        expect(firstFocusedDuringSubmit, isFalse);
        expect(lastFocusedDuringSubmit, isTrue);
        expect(firstFocus.hasFocus, isFalse);
        expect(disabledFocus.hasFocus, isFalse);
        expect(blockedFocus.hasFocus, isFalse);
        expect(lastFocus.hasFocus, isTrue);
        expect(firstController.value.composing, TextRange.empty);
        expect(
          firstController.selection,
          const TextSelection(baseOffset: 1, extentOffset: 4),
        );
        expect(
          lastController.selection,
          const TextSelection(baseOffset: 1, extentOffset: 3),
        );
        for (final id in beforeEditors.map((node) => node.id)) {
          expect(after[id]!.id, before[id]!.id);
          expect(after[id]!.properties['text'], before[id]!.properties['text']);
          expect(
            after[id]!.properties['selectionBase'],
            before[id]!.properties['selectionBase'],
          );
          expect(
            after[id]!.properties['selectionExtent'],
            before[id]!.properties['selectionExtent'],
          );
        }
      },
    );

    test(
      'Next transfers focus when more than one field requests autofocus',
      () {
        final firstFocus = FocusNode();
        final secondFocus = FocusNode();
        final root = NativeControlRoot(
          child: Column(
            children: [
              SizedBox(
                width: 200,
                height: 48,
                child: TextField(
                  focusNode: firstFocus,
                  autofocus: true,
                  textInputAction: TextInputAction.next,
                ),
              ),
              SizedBox(
                width: 200,
                height: 48,
                child: TextField(
                  focusNode: secondFocus,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                ),
              ),
            ],
          ),
        ).createElement();

        root.mount(null, null);
        root.layoutNode.attach(LayoutOwner());
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 96)));
        final before = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final beforeEditors = _editorNodes(before);
        final firstEditorId = beforeEditors[0].id;
        final secondEditorId = beforeEditors[1].id;

        expect(firstFocus.hasFocus, isTrue);
        expect(secondFocus.hasFocus, isFalse);
        expect(
          before[firstEditorId]!.properties['isFocused'],
          const NativeBoolValue(true),
        );
        expect(
          before[secondEditorId]!.properties['isFocused'],
          const NativeBoolValue(false),
        );

        root.dispatchEvent(
          NativeEventDescriptor(nodeId: firstEditorId, eventType: 'submit'),
          _encodeSubmitPayload('first'),
        );
        final after = root.materialiseIncremental(before);

        expect(firstFocus.hasFocus, isFalse);
        expect(secondFocus.hasFocus, isTrue);
        expect(
          after[firstEditorId]!.properties['isFocused'],
          const NativeBoolValue(false),
        );
        expect(
          after[secondEditorId]!.properties['isFocused'],
          const NativeBoolValue(true),
        );
        expect(after[firstEditorId]!.id, before[firstEditorId]!.id);
        expect(after[secondEditorId]!.id, before[secondEditorId]!.id);
      },
    );

    test('Previous wraps and ignores a field removed before submission', () {
      final firstFocus = FocusNode();
      final removedFocus = FocusNode();
      final lastFocus = FocusNode();
      const firstKey = ValueKey<String>('first');
      const removedKey = ValueKey<String>('removed');
      const lastKey = ValueKey<String>('last');

      NativeControlRoot build({required bool includeMiddle}) =>
          NativeControlRoot(
            child: Column(
              children: [
                SizedBox(
                  key: firstKey,
                  width: 200,
                  height: 48,
                  child: TextField(focusNode: firstFocus),
                ),
                if (includeMiddle)
                  SizedBox(
                    key: removedKey,
                    width: 200,
                    height: 48,
                    child: TextField(focusNode: removedFocus),
                  ),
                SizedBox(
                  key: lastKey,
                  width: 200,
                  height: 48,
                  child: TextField(
                    focusNode: lastFocus,
                    autofocus: true,
                    textInputAction: TextInputAction.previous,
                  ),
                ),
              ],
            ),
          );

      final root = build(includeMiddle: true).createElement();
      root.mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 144)));
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final beforeEditors = _editorNodes(before);
      final firstEditorId = beforeEditors[0].id;
      final removedEditorId = beforeEditors[1].id;
      final lastEditorId = beforeEditors[2].id;
      expect(lastFocus.hasFocus, isTrue);

      root.update(build(includeMiddle: false));
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 96)));
      final withoutMiddle = root.materialiseIncremental(before);
      expect(removedFocus.hasFocus, isFalse);

      root.dispatchEvent(
        NativeEventDescriptor(nodeId: lastEditorId, eventType: 'submit'),
        _encodeSubmitPayload('last'),
      );
      final after = root.materialiseIncremental(withoutMiddle);

      expect(firstFocus.hasFocus, isTrue);
      expect(lastFocus.hasFocus, isFalse);
      expect(after[firstEditorId]!.id, before[firstEditorId]!.id);
      expect(after[lastEditorId]!.id, before[lastEditorId]!.id);
      expect(after[removedEditorId], isNull);
    });

    test('Next retains focus when there is no other eligible destination', () {
      final controller = TextEditingController.fromValue(
        const TextEditingValue(
          text: 'hello',
          selection: TextSelection.collapsed(offset: 5),
          composing: TextRange(start: 0, end: 5),
        ),
      );
      final focusNode = FocusNode();
      final root = NativeControlRoot(
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          autofocus: true,
          textInputAction: TextInputAction.next,
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final editorId = _editorNode(snapshot).id;

      root.dispatchEvent(
        NativeEventDescriptor(nodeId: editorId, eventType: 'submit'),
        _encodeSubmitPayload('hello'),
      );

      expect(controller.value.composing, TextRange.empty);
      expect(focusNode.hasFocus, isTrue);
    });

    test('Multiline newline is not treated as submit', () {
      var submitted = false;
      var completed = false;
      final root = NativeControlRoot(
        child: TextField(
          maxLines: null,
          textInputAction: TextInputAction.newline,
          onEditingComplete: () => completed = true,
          onSubmitted: (_) => submitted = true,
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));
      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final editorId = _editorNode(snapshot).id;

      root.dispatchEvent(
        NativeEventDescriptor(nodeId: editorId, eventType: 'submit'),
        _encodeSubmitPayload('line'),
      );

      expect(submitted, isFalse);
      expect(completed, isFalse);
    });

    test('TextInputType matches the class-like Flutter numeric surface', () {
      expect(TextInputType.values, hasLength(13));
      expect(TextInputType.name.index, 8);
      expect(TextInputType.streetAddress.index, 9);
      expect(TextInputType.none.index, 10);
      expect(TextInputType.webSearch.index, 11);
      expect(TextInputType.twitter.index, 12);
      const numeric = TextInputType.numberWithOptions(
        signed: true,
        decimal: true,
      );
      expect(numeric.index, 2);
      expect(numeric.signed, isTrue);
      expect(numeric.decimal, isTrue);
      expect(numeric, isNot(TextInputType.number));
      expect(
        numeric.toString(),
        'TextInputType(name: TextInputType.number, signed: true, decimal: true)',
      );
    });

    test('capitalization wire codes follow the pinned public order', () {
      expect(TextCapitalization.words.indexCode, 0);
      expect(TextCapitalization.sentences.indexCode, 1);
      expect(TextCapitalization.characters.indexCode, 2);
      expect(TextCapitalization.none.indexCode, 3);
    });

    test('submit payload is length-prefixed, Unicode-safe, and strict', () {
      final submitted = <String>[];
      final root = NativeControlRoot(
        child: TextField(onSubmitted: submitted.add),
      ).createElement()..mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final editorId = _editorNode(snapshot).id;
      root.dispatchEvent(
        NativeEventDescriptor(nodeId: editorId, eventType: 'submit'),
        _encodeSubmitPayload('héllo 👨‍👩‍👦'),
      );
      expect(submitted, ['héllo 👨‍👩‍👦']);
      expect(
        () => root.dispatchEvent(
          NativeEventDescriptor(nodeId: editorId, eventType: 'submit'),
          Uint8List.fromList([5, 0, 0, 0, 65]),
        ),
        throwsFormatException,
      );
      expect(
        () => root.dispatchEvent(
          NativeEventDescriptor(nodeId: editorId, eventType: 'submit'),
          'not binary',
        ),
        throwsFormatException,
      );
    });

    test('FocusNode requestFocus and native focusChange synchronise', () {
      final focusNode = FocusNode();
      var focusNotificationCount = 0;
      focusNode.addListener(() => focusNotificationCount++);

      final root = NativeControlRoot(
        child: TextField(focusNode: focusNode),
      ).createElement();

      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
      final snapshot1 = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final editorId = _editorNode(snapshot1).id;

      expect(
        snapshot1[editorId]!.properties['isFocused'],
        const NativeBoolValue(false),
      );
      expect(focusNode.hasFocus, isFalse);

      // Call requestFocus() in Dart
      focusNode.requestFocus();
      expect(focusNode.hasFocus, isTrue);
      expect(focusNotificationCount, 1);

      final snapshot2 = root.materialiseIncremental(snapshot1);
      expect(
        snapshot2[editorId]!.properties['isFocused'],
        const NativeBoolValue(true),
      );

      // Simulate native host dispatching focusChange(false) (user tapped elsewhere)
      root.dispatchEvent(
        NativeEventDescriptor(nodeId: editorId, eventType: 'focusChange'),
        Uint8List.fromList([0]),
      );

      expect(focusNode.hasFocus, isFalse);
      expect(focusNotificationCount, 2);

      final snapshot3 = root.materialiseIncremental(snapshot2);
      expect(
        snapshot3[editorId]!.properties['isFocused'],
        const NativeBoolValue(false),
      );
    });

    test('focusChange wire payload is strict', () {
      final root = const NativeControlRoot(child: TextField()).createElement();
      root.mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final descriptor = NativeEventDescriptor(
        nodeId: _editorNode(snapshot).id,
        eventType: 'focusChange',
      );

      expect(
        () => root.dispatchEvent(descriptor, Uint8List(0)),
        throwsFormatException,
      );
      expect(
        () => root.dispatchEvent(descriptor, Uint8List.fromList([2])),
        throwsFormatException,
      );
      expect(
        () => root.dispatchEvent(descriptor, Uint8List.fromList([1, 0])),
        throwsFormatException,
      );
    });

    test('FocusNode canRequestFocus false unfocuses the native client', () {
      final focusNode = FocusNode();
      final root = NativeControlRoot(
        child: TextField(focusNode: focusNode),
      ).createElement();
      root.mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
      root.materialiseIncremental(const NativeTreeSnapshot.empty());

      focusNode.requestFocus();
      expect(focusNode.hasFocus, isTrue);

      focusNode.canRequestFocus = false;
      expect(focusNode.hasFocus, isFalse);

      focusNode.requestFocus();
      expect(focusNode.hasFocus, isFalse);
    });

    test(
      'Replacing a FocusNode transfers observation and unmount clears it',
      () {
        final first = FocusNode();
        final second = FocusNode();
        final root = NativeControlRoot(
          child: TextField(focusNode: first, autofocus: true),
        ).createElement();
        root.mount(null, null);
        root.layoutNode.attach(LayoutOwner());
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
        final before = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        expect(first.hasFocus, isTrue);

        root.update(NativeControlRoot(child: TextField(focusNode: second)));
        root.materialiseIncremental(before);
        expect(first.hasFocus, isFalse);
        expect(second.hasFocus, isTrue);

        root.update(const NativeControlRoot(child: SizedBox.shrink()));
        expect(second.hasFocus, isFalse);
      },
    );

    test('Disabled TextField cannot gain focus and disabling clears focus', () {
      final disabledFocus = FocusNode();
      final disabledRoot = NativeControlRoot(
        child: TextField(
          focusNode: disabledFocus,
          enabled: false,
          autofocus: true,
        ),
      ).createElement();
      disabledRoot.mount(null, null);
      disabledRoot.layoutNode.attach(LayoutOwner());
      disabledRoot.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
      disabledRoot.materialiseIncremental(const NativeTreeSnapshot.empty());

      expect(disabledFocus.hasFocus, isFalse);
      disabledFocus.requestFocus();
      expect(disabledFocus.hasFocus, isFalse);

      final focusNode = FocusNode();
      final root = NativeControlRoot(
        child: TextField(focusNode: focusNode, autofocus: true),
      ).createElement();
      root.mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      expect(focusNode.hasFocus, isTrue);

      root.update(
        NativeControlRoot(
          child: TextField(focusNode: focusNode, enabled: false),
        ),
      );
      expect(focusNode.hasFocus, isFalse);
      final after = root.materialiseIncremental(before);
      final editorId = _editorNode(before).id;
      expect(
        after[editorId]!.properties['isFocused'],
        const NativeBoolValue(false),
      );
    });

    test('Autofocus triggers native focus on mount', () {
      final focusNode = FocusNode();
      final root = NativeControlRoot(
        child: TextField(focusNode: focusNode, autofocus: true),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );

      expect(focusNode.hasFocus, isTrue);
      expect(
        _editorNode(snapshot).properties['isFocused'],
        const NativeBoolValue(true),
      );
    });

    test(
      'focused growing editor reveals changed height but not capped edits',
      () async {
        final controller = TextEditingController(text: 'line');
        final focus = FocusNode();
        final root = NativeControlRoot(
          measurementService: _FlutterOracleTextMeasure(),
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(300, 300),
              viewInsets: EdgeInsets.only(bottom: 100),
            ),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const SizedBox(height: 150),
                  TextField(
                    controller: controller,
                    focusNode: focus,
                    minLines: 1,
                    maxLines: 5,
                    decoration: null,
                    style: const TextStyle(fontSize: 20),
                  ),
                  const SizedBox(height: 150),
                ],
              ),
            ),
          ),
        ).createElement()..mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 300)));
        focus.requestFocus();
        await Future<void>.delayed(Duration.zero);
        root.stagePendingMutations();
        root.acknowledgePendingMutations();
        for (final count in [2, 5, 6, 7]) {
          controller.text = List.filled(count, 'line').join('\n');
          owner.flushLayout();
          await Future<void>.delayed(Duration.zero);
          final requests = root
              .stagePendingMutations()
              .whereType<EnsureVisibleMutation>()
              .toList();
          expect(requests.length, count <= 5 ? 1 : 0, reason: '$count lines');
          root.acknowledgePendingMutations();
        }
        root.deactivate();
        root.unmount();
        controller.dispose();
        focus.dispose();
      },
    );

    test(
      'focused field scrolls above keyboard viewInsets in SingleChildScrollView',
      () async {
        final scheduler = DeterministicScheduler();
        final focusNode = FocusNode();

        NativeControlRoot buildRoot(EdgeInsets viewInsets) {
          return NativeControlRoot(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: MediaQuery(
                data: MediaQueryData(
                  size: const Size(100, 200),
                  viewInsets: viewInsets,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 120),
                      SizedBox(
                        height: 40,
                        child: TextField(focusNode: focusNode),
                      ),
                      const SizedBox(height: 160),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        final root = buildRoot(EdgeInsets.zero).createElement();
        root.assignScheduler(scheduler);
        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(100, 200)));

        // Controllerless SingleChildScrollView intentionally does not stream
        // ordinary native scroll events back to Dart.
        expect(root.stagePendingMutations(), isEmpty);

        focusNode.requestFocus();
        await Future<void>.delayed(Duration.zero);
        expect(focusNode.hasFocus, isTrue);
        final focusRequest = root
            .stagePendingMutations()
            .whereType<EnsureVisibleMutation>()
            .single;
        expect(focusRequest, isA<EnsureVisibleMutation>());
        root.acknowledgePendingMutations();

        // The field occupies y=120..160. With Flutter-compatible 20px
        // scrollPadding its requested rectangle is y=100..180. An 80px
        // keyboard leaves only y=0..120 unobscured. Dart sends geometry and
        // the native scroll host decides from its actual physical offset.
        root.update(buildRoot(const EdgeInsets.only(bottom: 80)));
        scheduler.flush();
        await Future<void>.delayed(Duration.zero);

        final pending = root.stagePendingMutations();
        expect(pending.length, 1);
        expect(pending.single, isA<EnsureVisibleMutation>());
        final reveal = pending.single as EnsureVisibleMutation;
        expect(reveal.descendantRect, const Rect.fromLTWH(0, 120, 100, 40));
        expect(reveal.scrollPadding, const EdgeInsets.all(20));
        expect(reveal.viewportInsets, const EdgeInsets.only(bottom: 80));
        expect(reveal.animated, isTrue);
        expect(reveal.duration, const Duration(milliseconds: 250));
        expect(reveal.curveId, 3);
      },
    );

    test(
      'controllerless SingleChildScrollView does not move an already-visible focused field',
      () async {
        final scheduler = DeterministicScheduler();
        final focusNode = FocusNode();

        NativeControlRoot buildRoot(EdgeInsets viewInsets) {
          return NativeControlRoot(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: MediaQuery(
                data: MediaQueryData(
                  size: const Size(100, 200),
                  viewInsets: viewInsets,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 120),
                      SizedBox(
                        height: 40,
                        child: TextField(focusNode: focusNode),
                      ),
                      const SizedBox(height: 160),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        final root = buildRoot(EdgeInsets.zero).createElement();
        root.assignScheduler(scheduler);
        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(100, 200)));

        focusNode.requestFocus();
        await Future<void>.delayed(Duration.zero);
        expect(
          root
              .stagePendingMutations()
              .whereType<EnsureVisibleMutation>()
              .single,
          isA<EnsureVisibleMutation>(),
        );
        root.acknowledgePendingMutations();

        // Dart must not guess from a stale logical offset. It sends one native
        // request; native-host tests prove an already-visible target causes no
        // offset or animation change.
        root.update(buildRoot(const EdgeInsets.only(bottom: 80)));
        scheduler.flush();
        await Future<void>.delayed(Duration.zero);

        final pending = root.stagePendingMutations();
        expect(pending.single, isA<EnsureVisibleMutation>());
        expect(pending.whereType<ScrollToMutation>(), isEmpty);
      },
    );

    test(
      'focused ListView child also scrolls above keyboard viewInsets',
      () async {
        final scheduler = DeterministicScheduler();
        final focusNode = FocusNode();
        final scrollController = ScrollController();

        NativeControlRoot buildRoot(EdgeInsets viewInsets) {
          return NativeControlRoot(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: MediaQuery(
                data: MediaQueryData(
                  size: const Size(100, 200),
                  viewInsets: viewInsets,
                ),
                child: ListView.builder(
                  controller: scrollController,
                  itemExtent: 50,
                  itemCount: 10,
                  itemBuilder: (context, index) {
                    if (index == 2) {
                      return TextField(focusNode: focusNode);
                    }
                    return Text('Item $index');
                  },
                ),
              ),
            ),
          );
        }

        final root = buildRoot(EdgeInsets.zero).createElement();
        root.assignScheduler(scheduler);
        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(100, 200)));

        expect(root.stagePendingMutations().single, isA<ScrollToMutation>());
        root.acknowledgePendingMutations();

        focusNode.requestFocus();
        await Future<void>.delayed(Duration.zero);
        expect(focusNode.hasFocus, isTrue);
        expect(scrollController.offset, 0.0);
        expect(
          root
              .stagePendingMutations()
              .whereType<EnsureVisibleMutation>()
              .single,
          isA<EnsureVisibleMutation>(),
        );
        root.acknowledgePendingMutations();

        // Item 2 occupies y=100..150; default 20px scrollPadding expands it to
        // y=80..170. With 80px of bottom IME occlusion, reveal by 50px.
        root.update(buildRoot(const EdgeInsets.only(bottom: 80)));
        scheduler.flush();

        // LazyScrollView.update() deliberately invalidates its layout even when
        // the numeric retained range is unchanged. Match NativelyEngine.flush()
        // ordering here: rebuild first, then resolve layout, then allow the
        // deferred ensure-visible microtask to read settled geometry.
        owner.flushLayout();
        await Future<void>.delayed(Duration.zero);

        // Native animation owns the transition; the controller updates from
        // native scroll callbacks rather than teleporting optimistically.
        expect(scrollController.offset, 0.0);
        final pending = root.stagePendingMutations();
        expect(pending.length, 1);
        final reveal = pending.single as EnsureVisibleMutation;
        expect(reveal.descendantRect, const Rect.fromLTWH(0, 100, 100, 50));
        expect(reveal.scrollPadding, const EdgeInsets.all(20));
        expect(reveal.viewportInsets, const EdgeInsets.only(bottom: 80));
        expect(reveal.animated, isTrue);
        expect(reveal.duration, const Duration(milliseconds: 250));
        expect(reveal.curveId, 3);
      },
    );

    test(
      'a rebuilt autofocus editor does not retake focus after focus moved on',
      () async {
        final other = FocusNode();
        late FocusNode autofocused;

        NativeControlRoot buildRoot({required bool showFirst}) {
          return NativeControlRoot(
            child: Column(
              children: [
                if (showFirst)
                  SizedBox(
                    key: const ValueKey('autofocus'),
                    width: 200,
                    height: 48,
                    child: TextField(
                      focusNode: autofocused = FocusNode(),
                      autofocus: true,
                    ),
                  ),

                SizedBox(
                  key: const ValueKey('other'),
                  width: 200,
                  height: 48,
                  child: TextField(focusNode: other),
                ),
              ],
            ),
          );
        }

        final root = buildRoot(showFirst: true).createElement();
        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);

        void layout() {
          root.layoutNode.layout(BoxConstraints.tight(const Size(200, 96)));
          owner.flushLayout();
        }

        layout();
        await Future<void>.delayed(Duration.zero);
        expect(autofocused.hasFocus, isTrue);

        // The user moves on, then dismisses the keyboard (Done): the platform
        // ends editing and reports the loss, which releases the focus slot.
        other.requestFocus();
        await Future<void>.delayed(Duration.zero);
        final editors = _editorNodes(
          root.materialiseIncremental(const NativeTreeSnapshot.empty()),
        );
        root.dispatchEvent(
          NativeEventDescriptor(
            nodeId: editors[1].id,
            eventType: 'focusChange',
          ),
          Uint8List.fromList([0]),
        );
        await Future<void>.delayed(Duration.zero);
        expect(other.hasFocus, isFalse);

        // A lazy list disposes the autofocus editor and later rebuilds it.
        root.update(buildRoot(showFirst: false));
        layout();
        root.update(buildRoot(showFirst: true));
        layout();
        await Future<void>.delayed(Duration.zero);

        // Flutter's FocusScopeNode.autofocus applies only while the scope has
        // no focused child; this page has already had focus.
        expect(autofocused.hasFocus, isFalse);
        expect(other.hasFocus, isFalse);
      },
    );

    test(
      'focused lazy child stays mounted while scrolled far out of range',
      () async {
        final focusNode = FocusNode();
        final scrollController = ScrollController();
        final root = NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,

            child: ListView.builder(
              controller: scrollController,
              primary: false,
              itemExtent: 50,
              itemCount: 1000,
              itemBuilder: (context, index) {
                if (index == 0) return TextField(focusNode: focusNode);

                return Text('Item $index');
              },
            ),
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);

        void layout() {
          root.layoutNode.layout(BoxConstraints.tight(const Size(100, 200)));
          owner.flushLayout();
        }

        layout();
        focusNode.requestFocus();
        await Future<void>.delayed(Duration.zero);
        expect(focusNode.hasFocus, isTrue);

        LazyScrollViewElement viewport() {
          LazyScrollViewElement? found;
          void visit(Element element) {
            if (element is LazyScrollViewElement) found = element;
            element.visitChildren(visit);
          }

          visit(root);
          return found!;
        }

        int mountedEditors() {
          var count = 0;
          void visit(Element element) {
            if (element.widget is TextField) count++;
            element.visitChildren(visit);
          }

          visit(root);
          return count;
        }

        // The platform owns the first responder: removing the focused editor
        // would end editing. Only that one row is kept, not the 600 rows
        // between it and the viewport.
        scrollController.jumpTo(30000);
        layout();
        expect(mountedEditors(), 1);
        expect(focusNode.hasFocus, isTrue);
        expect(viewport().mountedElementCount, lessThan(20));

        // Once focus moves away the row is released on the next range sync.
        focusNode.unfocus();
        scrollController.jumpTo(30050);
        layout();
        expect(mountedEditors(), 0);
      },
    );

    test(
      'focused lazy child kept out of range follows its key to a new index',
      () async {
        final focusNode = FocusNode();
        final scrollController = ScrollController();
        final controller = TextEditingController();

        NativeControlRoot buildRoot({required bool inserted}) {
          final editorIndex = inserted ? 1 : 0;

          return NativeControlRoot(
            child: Directionality(
              textDirection: TextDirection.ltr,

              child: ListView.builder(
                controller: scrollController,
                primary: false,
                itemExtent: 50,
                itemCount: inserted ? 1001 : 1000,
                findChildIndexCallback: (key) =>
                    key == const ValueKey('editor') ? editorIndex : null,
                itemBuilder: (context, index) {
                  if (index == editorIndex) {
                    return TextField(
                      key: const ValueKey('editor'),
                      controller: controller,
                      focusNode: focusNode,
                    );
                  }

                  return Text('Item $index');
                },
              ),
            ),
          );
        }

        final root = buildRoot(inserted: false).createElement();
        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);

        void layout() {
          root.layoutNode.layout(BoxConstraints.tight(const Size(100, 200)));
          owner.flushLayout();
        }

        Element? editor() {
          Element? found;
          void visit(Element element) {
            if (element.widget is TextField) found = element;
            element.visitChildren(visit);
          }

          visit(root);
          return found;
        }

        layout();
        focusNode.requestFocus();
        await Future<void>.delayed(Duration.zero);

        // A draft with a selection inside an IME composition.
        controller.value = const TextEditingValue(
          text: 'Draft message',
          selection: TextSelection(baseOffset: 6, extentOffset: 13),
          composing: TextRange(start: 6, end: 13),
        );
        scrollController.jumpTo(30000);
        layout();

        final before = editor();
        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final editorNode = _editorNode(snapshot).id;
        final editingProperties = {
          for (final name in [
            'text',
            'selectionBase',
            'selectionExtent',
            'composingStart',
            'composingEnd',
          ])
            name: snapshot[editorNode]!.properties[name],
        };
        expect(before, isNotNull);
        expect(focusNode.hasFocus, isTrue);
        expect(
          editingProperties['text'],
          const NativeStringValue('Draft message'),
        );
        expect(editingProperties['composingStart'], const NativeIntValue(6));

        // A keyed insertion moves the editor to index 1. Retention follows the
        // key, as reconciliation does, so its Element, State and native editor
        // survive and the platform keeps editing.
        root.update(buildRoot(inserted: true));
        layout();

        expect(identical(editor(), before), isTrue);
        expect(focusNode.hasFocus, isTrue);
        expect(controller.value.text, 'Draft message');
        expect(
          controller.value.selection,
          const TextSelection(baseOffset: 6, extentOffset: 13),
        );
        expect(controller.value.composing, const TextRange(start: 6, end: 13));

        final next = root.materialiseIncremental(snapshot);
        expect(_editorNode(next).id, editorNode);
        expect(root.changeSet.removedNodeIds, isNot(contains(editorNode)));

        // Nothing is replayed over the platform's live editing state.
        expect(
          root.changeSet.propertyChangedNodeIds,
          isNot(contains(editorNode)),
        );
        for (final entry in editingProperties.entries) {
          expect(next[editorNode]!.properties[entry.key], entry.value);
        }
      },
    );

    test('Rebuild preserves NativeNodeId and emits minimal mutations', () {
      final controller = TextEditingController(text: 'Hello');
      final root = NativeControlRoot(
        child: TextField(controller: controller),
      ).createElement();

      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));

      final snapshot1 = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final nodeId = _editorNode(snapshot1).id;
      expect(
        snapshot1[nodeId]!.properties['text'],
        const NativeStringValue('Hello'),
      );

      // Programmatic text update
      controller.text = 'Hello World';

      // Perform framework flush
      final snapshot2 = root.materialiseIncremental(snapshot1);

      // Node ID must be preserved
      expect(snapshot2[nodeId]!.viewType, const NativeViewType('UITextField'));
      expect(
        snapshot2[nodeId]!.properties['text'],
        const NativeStringValue('Hello World'),
      );
      expect(root.changeSet.propertyChangedNodeIds, {nodeId});
      expect(root.changeSet.removedNodeIds, isEmpty);
      expect(root.changeSet.isFullRebuild, isFalse);
    });
  });
}

bool _isTextEditor(NativeNode node) =>
    node.viewType == const NativeViewType('UITextField') ||
    node.viewType == const NativeViewType('NativelyTextView');

List<NativeNode> _editorNodes(NativeTreeSnapshot snapshot) {
  final nodes = snapshot.nodes.values.where(_isTextEditor).toList();
  nodes.sort((left, right) => left.id.compareTo(right.id));
  return nodes;
}

NativeNode _editorNode(NativeTreeSnapshot snapshot) =>
    _editorNodes(snapshot).single;

NativeNode _decorationNode(NativeTreeSnapshot snapshot, NativeNode editor) =>
    editor;

Uint8List _encodeEditPayload(
  String text,
  int selectionBase,
  int selectionExtent,
  int composingStart,
  int composingEnd,
) {
  final textBytes = utf8.encode(text);
  final bytes = Uint8List(4 + textBytes.length + 16);
  final data = ByteData.sublistView(bytes);
  data.setUint32(0, textBytes.length, Endian.little);
  bytes.setRange(4, 4 + textBytes.length, textBytes);
  var offset = 4 + textBytes.length;
  for (final value in [
    selectionBase,
    selectionExtent,
    composingStart,
    composingEnd,
  ]) {
    data.setInt32(offset, value, Endian.little);
    offset += 4;
  }
  return bytes;
}

Uint8List _encodeSubmitPayload(String text) {
  final textBytes = utf8.encode(text);
  final bytes = Uint8List(4 + textBytes.length);
  ByteData.sublistView(bytes).setUint32(0, textBytes.length, Endian.little);
  bytes.setRange(4, bytes.length, textBytes);
  return bytes;
}

final class _RecordingTextMeasure extends IntrinsicMeasurementService {
  final List<MeasurementRequest> requests = <MeasurementRequest>[];

  @override
  MeasurementResult measure(MeasurementRequest request) {
    requests.add(request);
    final glyphWidth = request.fontSize * 0.5 * request.textScaleFactor;
    final unwrappedWidth = request.content.length * glyphWidth;
    final lineHeight = request.fontSize * 1.2 * request.textScaleFactor;
    final wraps =
        request.wrappingMode == 'wrap' &&
        request.maxWidth.isFinite &&
        request.maxWidth > 0;
    final lineCount = wraps
        ? (unwrappedWidth / request.maxWidth).ceil().clamp(1, 1000000)
        : 1;
    final visibleLineCount = request.maxLines == null
        ? lineCount
        : lineCount.clamp(1, request.maxLines!);
    return MeasurementResult(
      size: Size(
        wraps ? unwrappedWidth.clamp(0, request.maxWidth) : unwrappedWidth,
        lineHeight * visibleLineCount,
      ),
    );
  }

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList(growable: false);
}

final class _FlutterOracleTextMeasure extends IntrinsicMeasurementService {
  final List<MeasurementRequest> requests = <MeasurementRequest>[];

  @override
  MeasurementResult measure(MeasurementRequest request) {
    requests.add(request);
    final glyphWidth = request.fontSize * 0.5 * request.textScaleFactor;
    final lineHeight = request.fontSize * 1.5 * request.textScaleFactor;
    final paragraphs = request.content.split('\n');
    var lineCount = 0;
    var widestLine = 0.0;
    for (final paragraph in paragraphs) {
      final width = paragraph.length * glyphWidth;
      widestLine = width > widestLine ? width : widestLine;
      final wraps =
          request.wrappingMode == 'wrap' &&
          request.maxWidth.isFinite &&
          request.maxWidth > 0;
      lineCount += wraps
          ? (width / request.maxWidth).ceil().clamp(1, 1000000)
          : 1;
    }
    final visibleLineCount = request.maxLines == null
        ? lineCount
        : lineCount.clamp(1, request.maxLines!);
    return MeasurementResult(
      size: Size(
        request.maxWidth.isFinite
            ? widestLine.clamp(0, request.maxWidth)
            : widestLine,
        lineHeight * visibleLineCount,
      ),
    );
  }

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList(growable: false);
}

File _flutterGeometryFixture() {
  var directory = Directory.current.absolute;
  while (true) {
    final candidate = File(
      '${directory.path}/tool/flutter_text_field_oracle/fixtures/'
      'text_field_geometry.json',
    );
    if (candidate.existsSync()) return candidate;
    final parent = directory.parent;
    if (parent.path == directory.path) {
      throw StateError(
        'Could not locate the Flutter TextField oracle fixture.',
      );
    }
    directory = parent;
  }
}
