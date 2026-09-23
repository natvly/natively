import 'dart:convert';
import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  group('TextField Widget and Lifecycle Tests', () {
    test('TextField scrollPadding defaults to Flutter-compatible 20px', () {
      expect(const TextField().scrollPadding, const EdgeInsets.all(20.0));
      expect(
        const TextField(scrollPadding: EdgeInsets.zero).scrollPadding,
        EdgeInsets.zero,
      );
    });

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

      expect(snapshot.nodeCount, 2);
      final textNode = snapshot[const NativeNodeId(1)]!;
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
        child: TextField(maxLines: null),
      ).createElement();

      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));

      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );

      final textNode = snapshot[const NativeNodeId(1)]!;
      expect(textNode.viewType, const NativeViewType('NativelyTextView'));
      expect(
        textNode.properties.containsKey('placeholder'),
        isFalse,
        reason: 'UITextView has no admitted native placeholder property.',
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
      final node = snapshot[const NativeNodeId(1)]!;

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
      root.materialiseIncremental(const NativeTreeSnapshot.empty());

      // Simulate native host sending an edit event
      final payload = _encodeEditPayload('Typed text', 10, 10, -1, -1);

      root.dispatchEvent(
        const NativeEventDescriptor(nodeId: NativeNodeId(1), eventType: 'edit'),
        payload,
      );

      expect(controller.text, 'Typed text');
      expect(controller.selection.baseOffset, 10);
      expect(controller.selection.extentOffset, 10);
      expect(changedText, 'Typed text');
    });

    test(
      'native selection stays out of the Dart command projection during unrelated dirtiness',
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

        root.dispatchEvent(
          const NativeEventDescriptor(
            nodeId: NativeNodeId(1),
            eventType: 'edit',
          ),
          _encodeEditPayload(nativeText, 0, 9, -1, -1),
        );

        // A handle drag produces several native ranges. The latest range is
        // observable through the controller, but none of those transient
        // ranges becomes a command back to the horizontally scrolling field.
        root.dispatchEvent(
          const NativeEventDescriptor(
            nodeId: NativeNodeId(1),
            eventType: 'edit',
          ),
          _encodeEditPayload(nativeText, 0, nativeText.length, -1, -1),
        );
        expect(controller.selection.baseOffset, 0);
        expect(controller.selection.extentOffset, nativeText.length);

        // A later unrelated focus event dirties the same node. Materialisation
        // must retain the last Dart command instead of turning the accepted
        // native range into a delayed command back to the editor.
        root.dispatchEvent(
          const NativeEventDescriptor(
            nodeId: NativeNodeId(1),
            eventType: 'focusChange',
          ),
          Uint8List.fromList([1]),
        );
        final snapshot2 = root.materialiseIncremental(snapshot1);
        final properties = snapshot2[const NativeNodeId(1)]!.properties;
        expect(properties['text'], const NativeStringValue(nativeText));
        expect(properties['selectionBase'], const NativeIntValue(-1));
        expect(properties['selectionExtent'], const NativeIntValue(-1));

        // A subsequent controller change is explicitly Dart-authored and must
        // replace that command projection.
        controller.selection = const TextSelection(
          baseOffset: 0,
          extentOffset: 16,
        );
        final snapshot3 = root.materialiseIncremental(snapshot2);
        final commanded = snapshot3[const NativeNodeId(1)]!.properties;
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
      root.materialiseIncremental(const NativeTreeSnapshot.empty());

      final encoded = _encodeEditPayload('Binary text', 6, 11, 0, 6);

      root.dispatchEvent(
        const NativeEventDescriptor(nodeId: NativeNodeId(1), eventType: 'edit'),
        encoded,
      );

      expect(controller.text, 'Binary text');
      expect(controller.selection.baseOffset, 6);
      expect(controller.selection.extentOffset, 11);
      expect(controller.value.composing.start, 0);
      expect(controller.value.composing.end, 6);
      expect(
        () => root.dispatchEvent(
          const NativeEventDescriptor(
            nodeId: NativeNodeId(1),
            eventType: 'edit',
          ),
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
      root.materialiseIncremental(const NativeTreeSnapshot.empty());

      root.dispatchEvent(
        const NativeEventDescriptor(
          nodeId: NativeNodeId(1),
          eventType: 'submit',
        ),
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
      root.materialiseIncremental(const NativeTreeSnapshot.empty());
      expect(focusNode.hasFocus, isTrue);

      root.dispatchEvent(
        const NativeEventDescriptor(
          nodeId: NativeNodeId(1),
          eventType: 'submit',
        ),
        _encodeSubmitPayload('hello'),
      );

      expect(focusedDuringSubmit, isFalse);
      expect(composingDuringSubmit, TextRange.empty);
      expect(focusNode.hasFocus, isFalse);
    });

    test('Next action retains focus because traversal is not admitted', () {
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
      root.materialiseIncremental(const NativeTreeSnapshot.empty());

      root.dispatchEvent(
        const NativeEventDescriptor(
          nodeId: NativeNodeId(1),
          eventType: 'submit',
        ),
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
      root.materialiseIncremental(const NativeTreeSnapshot.empty());

      root.dispatchEvent(
        const NativeEventDescriptor(
          nodeId: NativeNodeId(1),
          eventType: 'submit',
        ),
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
      root.materialiseIncremental(const NativeTreeSnapshot.empty());
      root.dispatchEvent(
        const NativeEventDescriptor(
          nodeId: NativeNodeId(1),
          eventType: 'submit',
        ),
        _encodeSubmitPayload('héllo 👨‍👩‍👦'),
      );
      expect(submitted, ['héllo 👨‍👩‍👦']);
      expect(
        () => root.dispatchEvent(
          const NativeEventDescriptor(
            nodeId: NativeNodeId(1),
            eventType: 'submit',
          ),
          Uint8List.fromList([5, 0, 0, 0, 65]),
        ),
        throwsFormatException,
      );
      expect(
        () => root.dispatchEvent(
          const NativeEventDescriptor(
            nodeId: NativeNodeId(1),
            eventType: 'submit',
          ),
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

      expect(
        snapshot1[const NativeNodeId(1)]!.properties['isFocused'],
        const NativeBoolValue(false),
      );
      expect(focusNode.hasFocus, isFalse);

      // Call requestFocus() in Dart
      focusNode.requestFocus();
      expect(focusNode.hasFocus, isTrue);
      expect(focusNotificationCount, 1);

      final snapshot2 = root.materialiseIncremental(snapshot1);
      expect(
        snapshot2[const NativeNodeId(1)]!.properties['isFocused'],
        const NativeBoolValue(true),
      );

      // Simulate native host dispatching focusChange(false) (user tapped elsewhere)
      root.dispatchEvent(
        const NativeEventDescriptor(
          nodeId: NativeNodeId(1),
          eventType: 'focusChange',
        ),
        Uint8List.fromList([0]),
      );

      expect(focusNode.hasFocus, isFalse);
      expect(focusNotificationCount, 2);

      final snapshot3 = root.materialiseIncremental(snapshot2);
      expect(
        snapshot3[const NativeNodeId(1)]!.properties['isFocused'],
        const NativeBoolValue(false),
      );
    });

    test('focusChange wire payload is strict', () {
      final root = const NativeControlRoot(child: TextField()).createElement();
      root.mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 48)));
      root.materialiseIncremental(const NativeTreeSnapshot.empty());
      const descriptor = NativeEventDescriptor(
        nodeId: NativeNodeId(1),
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
      expect(
        after[const NativeNodeId(1)]!.properties['isFocused'],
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
        snapshot[const NativeNodeId(1)]!.properties['isFocused'],
        const NativeBoolValue(true),
      );
    });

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
        final focusRequest = root.stagePendingMutations().single;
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
          root.stagePendingMutations().single,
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
          root.stagePendingMutations().single,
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
      const nodeId = NativeNodeId(1);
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
