import 'dart:typed_data';

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  group('ScrollController', () {
    test('initial state and attachment lifecycle', () {
      final controller = ScrollController(initialScrollOffset: 25.0);
      expect(controller.hasClients, isFalse);
      expect(controller.initialScrollOffset, equals(25.0));
      expect(() => controller.offset, throwsA(isA<StateError>()));
      expect(() => controller.jumpTo(10.0), throwsA(isA<StateError>()));

      final root = NativeControlRoot(
        child: SingleChildScrollView(
          controller: controller,
          child: const SizedBox(width: 100, height: 500),
        ),
      ).createElement();
      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(100, 200)));

      expect(controller.hasClients, isTrue);
      expect(controller.offset, equals(25.0));

      // Initial layout queued the initial scroll offset mutation to native!
      final initialMutations = root.takePendingMutations();
      expect(initialMutations.length, equals(1));
      expect(initialMutations.first, isA<ScrollToMutation>());
      expect((initialMutations.first as ScrollToMutation).offset, equals(25.0));
      root.acknowledgePendingMutations();

      controller.jumpTo(150.0);
      expect(controller.offset, equals(150.0));

      final pending = root.takePendingMutations();
      expect(pending.length, equals(1));
      expect(pending.first, isA<ScrollToMutation>());
      final mutation = pending.first as ScrollToMutation;
      expect(mutation.offset, equals(150.0));
      expect(mutation.animated, isFalse);
      root.acknowledgePendingMutations();

      controller.dispose();
      expect(controller.isDisposed, isTrue);
      expect(() => controller.offset, throwsA(isA<StateError>()));
      expect(() => controller.jumpTo(50.0), throwsA(isA<StateError>()));
    });

    test(
      'attaching a zero-offset controller queues native synchronisation',
      () {
        final owner = LayoutOwner();
        final root = NativeControlRoot(
          child: const SingleChildScrollView(
            child: SizedBox(width: 100, height: 600),
          ),
        ).createElement();
        root.mount(null, null);
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(100, 200)));

        final controller = ScrollController();
        root.update(
          NativeControlRoot(
            child: SingleChildScrollView(
              controller: controller,
              child: const SizedBox(width: 100, height: 600),
            ),
          ),
        );

        final pending = root.stagePendingMutations();
        expect(pending.length, equals(1));
        expect(pending.single, isA<ScrollToMutation>());
        expect((pending.single as ScrollToMutation).offset, equals(0.0));
        root.acknowledgePendingMutations();
        expect(controller.offset, equals(0.0));
      },
    );

    test('failed staged scroll command preserves callbacks across retry', () {
      final root = NativeControlRoot(
        child: const SingleChildScrollView(
          child: SizedBox(width: 100, height: 600),
        ),
      ).createElement();
      root.mount(null, null);

      var successCalls = 0;
      var failureCalls = 0;
      const mutation = ScrollToMutation(
        id: NativeNodeId(1),
        offset: 120.0,
        animated: false,
      );

      root.queueMutation(
        mutation,
        onSuccess: () => successCalls++,
        onFailure: () => failureCalls++,
      );

      expect(root.stagePendingMutations(), equals([mutation]));
      root.rollbackPendingMutations();
      expect(failureCalls, equals(1));
      expect(successCalls, equals(0));

      // A second failed attempt must still have the original callbacks.
      expect(root.stagePendingMutations(), equals([mutation]));
      root.rollbackPendingMutations();
      expect(failureCalls, equals(2));
      expect(successCalls, equals(0));

      // A later successful retry acknowledges the original success callback
      // exactly once and clears the staged command.
      expect(root.stagePendingMutations(), equals([mutation]));
      root.acknowledgePendingMutations();
      expect(successCalls, equals(1));
      expect(failureCalls, equals(2));
      expect(root.stagePendingMutations(), isEmpty);
    });

    test('jumpTo rolls back on failed commit and converges on retry', () {
      final controller = ScrollController();
      final root = NativeControlRoot(
        child: SingleChildScrollView(
          controller: controller,
          child: const SizedBox(width: 100, height: 600),
        ),
      ).createElement();
      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(100, 200)));

      // Acknowledge the initial zero-offset native synchronisation first.
      expect(root.stagePendingMutations().single, isA<ScrollToMutation>());
      root.acknowledgePendingMutations();
      expect(controller.offset, equals(0.0));

      controller.jumpTo(120.0);
      expect(controller.offset, equals(120.0));
      expect(
        (root.stagePendingMutations().single as ScrollToMutation).offset,
        equals(120.0),
      );

      // Failed native commit rolls the optimistic Dart value back, but the
      // staged command and callbacks remain retryable.
      root.rollbackPendingMutations();
      expect(controller.offset, equals(0.0));

      expect(
        (root.stagePendingMutations().single as ScrollToMutation).offset,
        equals(120.0),
      );
      root.acknowledgePendingMutations();

      // Success after retry converges the controller even in a test host that
      // does not emit a native scroll event synchronously.
      expect(controller.offset, equals(120.0));
      expect(root.stagePendingMutations(), isEmpty);
    });

    test('jumpTo clamps within [0.0, maxScrollExtent]', () {
      final controller = ScrollController();
      final root = NativeControlRoot(
        child: SingleChildScrollView(
          controller: controller,
          child: const SizedBox(width: 100, height: 600),
        ),
      ).createElement();
      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(100, 200)));

      expect(controller.position.maxScrollExtent, equals(400.0));

      controller.jumpTo(-50.0);
      expect(controller.offset, equals(0.0));

      controller.jumpTo(1000.0);
      expect(controller.offset, equals(400.0));
    });

    test('listeners receive scroll updates', () {
      final controller = ScrollController();
      var notifications = 0;
      controller.addListener(() => notifications++);

      final root = NativeControlRoot(
        child: SingleChildScrollView(
          controller: controller,
          child: const SizedBox(width: 100, height: 1000),
        ),
      ).createElement();
      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(100, 300)));

      controller.jumpTo(120.0);
      expect(notifications, equals(1));

      // Native scroll event dispatch
      final scrollNodeId = const NativeNodeId(1);

      final payload = ByteData(8)..setFloat64(0, 250.0, Endian.little);
      root.dispatchEvent(
        NativeEventDescriptor(nodeId: scrollNodeId, eventType: 'scroll'),
        payload.buffer.asUint8List(),
      );

      expect(controller.offset, equals(250.0));
      expect(notifications, equals(2));
    });
  });

  group('SingleChildScrollView', () {
    test('construction and default properties', () {
      const scroll = SingleChildScrollView(
        child: SizedBox(width: 50, height: 200),
      );
      expect(scroll.scrollDirection, equals(Axis.vertical));
      expect(scroll.reverse, isFalse);
      expect(scroll.padding, isNull);
      expect(scroll.controller, isNull);
      expect(scroll.viewType, equals(const NativeViewType('UIScrollView')));
    });

    test('layout produces correct content extent for vertical scrolling', () {
      final root = NativeControlRoot(
        child: const SingleChildScrollView(
          child: SizedBox(width: 300, height: 1500),
        ),
      ).createElement();
      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));

      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final scrollNode = snapshot[const NativeNodeId(1)]!;
      expect(scrollNode.viewType, equals(const NativeViewType('UIScrollView')));
      expect(scrollNode.frame, equals(const Rect.fromLTWH(0, 0, 400, 800)));
      expect(
        scrollNode.properties['contentWidth'],
        equals(const NativeValue.double(400.0)),
      );
      expect(
        scrollNode.properties['contentHeight'],
        equals(const NativeValue.double(1500.0)),
      );
      expect(
        scrollNode.properties['scrollDirection'],
        equals(const NativeValue.int(0)),
      );
    });

    test('layout produces correct content extent for horizontal scrolling', () {
      final root = NativeControlRoot(
        child: const SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: 2500, height: 400),
        ),
      ).createElement();
      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(500, 600)));

      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final scrollNode = snapshot[const NativeNodeId(1)]!;
      expect(scrollNode.viewType, equals(const NativeViewType('UIScrollView')));
      expect(scrollNode.frame, equals(const Rect.fromLTWH(0, 0, 500, 600)));
      expect(
        scrollNode.properties['contentWidth'],
        equals(const NativeValue.double(2500.0)),
      );
      expect(
        scrollNode.properties['contentHeight'],
        equals(const NativeValue.double(600.0)),
      );
      expect(
        scrollNode.properties['scrollDirection'],
        equals(const NativeValue.int(1)),
      );
    });

    test('padding insets child and contributes to content extent', () {
      final root = NativeControlRoot(
        child: const SingleChildScrollView(
          padding: EdgeInsets.all(20.0),
          child: SizedBox(width: 200, height: 1000),
        ),
      ).createElement();
      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 500)));

      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final scrollNode = snapshot[const NativeNodeId(1)]!;
      expect(
        scrollNode.properties['contentWidth'],
        equals(const NativeValue.double(300.0)),
      );
      expect(
        scrollNode.properties['contentHeight'],
        equals(const NativeValue.double(1040.0)),
      );

      final childNode = snapshot[const NativeNodeId(2)];
      if (childNode != null) {
        expect(childNode.frame.left, equals(20.0));
        expect(childNode.frame.top, equals(20.0));
      }
    });

    test(
      'Directionality RTL property is reflected in horizontal scrolling',
      () {
        final root = NativeControlRoot(
          child: const Directionality(
            textDirection: TextDirection.rtl,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(width: 800, height: 300),
            ),
          ),
        ).createElement();
        root.mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(400, 300)));

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final scrollNode = snapshot[const NativeNodeId(1)]!;
        expect(
          scrollNode.properties['textDirection'],
          equals(const NativeValue.int(0)),
        );
      },
    );

    test('native identity is retained across content extent changes', () {
      final root = NativeControlRoot(
        child: const SingleChildScrollView(
          child: SizedBox(width: 200, height: 800),
        ),
      ).createElement();
      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));

      final firstSnapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final firstScrollNode = firstSnapshot[const NativeNodeId(1)]!;
      expect(firstScrollNode.id, equals(const NativeNodeId(1)));
      expect(
        firstScrollNode.properties['contentHeight'],
        equals(const NativeValue.double(800.0)),
      );

      // Update child height to 1600
      root.update(
        NativeControlRoot(
          child: const SingleChildScrollView(
            child: SizedBox(width: 200, height: 1600),
          ),
        ),
      );
      owner.flushLayout();

      final secondSnapshot = root.materialiseIncremental(firstSnapshot);
      final secondScrollNode = secondSnapshot[const NativeNodeId(1)]!;

      // Identity MUST be preserved!
      expect(secondScrollNode.id, equals(firstScrollNode.id));
      expect(
        secondScrollNode.properties['contentHeight'],
        equals(const NativeValue.double(1600.0)),
      );
    });

    test(
      'SingleChildScrollView event subscription reflects controller presence',
      () {
        // 1. Without controller -> callbacks is empty (no native scroll event)
        final noControllerRoot = NativeControlRoot(
          child: const SingleChildScrollView(
            child: SizedBox(width: 100, height: 600),
          ),
        ).createElement();
        noControllerRoot.mount(null, null);

        final noControllerElement = noControllerRoot
            .findDescendantElement<SingleChildScrollViewElement>()!;
        expect(noControllerElement.callbacks, isEmpty);

        // 2. With controller -> callbacks contains 'scroll'
        final controller = ScrollController();
        final withControllerRoot = NativeControlRoot(
          child: SingleChildScrollView(
            controller: controller,
            child: const SizedBox(width: 100, height: 600),
          ),
        ).createElement();
        withControllerRoot.mount(null, null);

        final withControllerElement = withControllerRoot
            .findDescendantElement<SingleChildScrollViewElement>()!;
        expect(withControllerElement.callbacks.containsKey('scroll'), isTrue);
      },
    );

    test(
      'EdgeInsetsDirectional re-resolves correctly on ambient Directionality change',
      () {
        final owner = LayoutOwner();
        final controller = ScrollController();

        NativeControlRoot buildTree(TextDirection dir) {
          return NativeControlRoot(
            child: Directionality(
              textDirection: dir,
              child: SingleChildScrollView(
                controller: controller,
                padding: const EdgeInsetsDirectional.only(
                  start: 35.0,
                  top: 10.0,
                ),
                child: SizedBox(
                  width: 200,
                  height: 48,
                  child: Button(title: 'Probe', onPressed: () {}),
                ),
              ),
            ),
          );
        }

        // 1. LTR layout: start is left
        final root = buildTree(TextDirection.ltr).createElement();
        root.mount(null, null);
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));

        final ltrSnapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final ltrChildNode = ltrSnapshot.nodes.values.firstWhere(
          (n) => n.viewType.value == 'UIButton',
        );
        expect(ltrChildNode.frame.left, equals(35.0));
        expect(ltrChildNode.frame.top, equals(10.0));

        // 2. Update to RTL: rebuilds and re-resolves start as right
        root.update(buildTree(TextDirection.rtl));
        owner.flushLayout();

        final rtlSnapshot = root.materialiseIncremental(ltrSnapshot);
        final rtlChildNode = rtlSnapshot.nodes.values.firstWhere(
          (n) => n.viewType.value == 'UIButton',
        );
        // In RTL with 300 viewport width, content width = 235, right inset = 35 -> left = 0
        expect(rtlChildNode.frame.left, equals(0.0));
        expect(rtlChildNode.frame.top, equals(10.0));
      },
    );

    test(
      'content extent shrinking below current offset clamps controller.offset',
      () {
        final owner = LayoutOwner();
        final controller = ScrollController();

        NativeControlRoot buildTree(double childHeight) {
          return NativeControlRoot(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: SingleChildScrollView(
                controller: controller,
                child: SizedBox(width: 200, height: childHeight),
              ),
            ),
          );
        }

        final root = buildTree(1000.0).createElement();
        root.mount(null, null);
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 400)));

        // Viewport: 400, Content: 1000 -> maxScrollExtent: 600
        expect(controller.position.maxScrollExtent, equals(600.0));

        controller.jumpTo(500.0);
        expect(controller.offset, equals(500.0));

        // Now update child height to 500.0 -> maxScrollExtent becomes 100.0
        root.update(buildTree(500.0));
        owner.flushLayout();

        // Controller offset must be clamped down to 100.0!
        expect(controller.offset, equals(100.0));
        expect(controller.position.maxScrollExtent, equals(100.0));

        // Shrink content below the viewport entirely. maxScrollExtent becomes
        // exactly zero and the logical position must clamp to zero as well.
        root.update(buildTree(300.0));
        owner.flushLayout();
        expect(controller.position.maxScrollExtent, equals(0.0));
        expect(controller.offset, equals(0.0));
      },
    );
  });
}

extension on Element {
  T? findDescendantElement<T extends Element>() {
    T? found;
    void visit(Element e) {
      if (found != null) return;
      if (e is T) {
        found = e;
        return;
      }
      e.visitChildren(visit);
    }

    visitChildren(visit);
    return found;
  }
}
