import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  group('SelectableText Widget and Reconciliation Tests', () {
    test('SelectableText creates a native node of type UITextView', () {
      final root = const NativeControlRoot(
        child: SelectableText('Hello Selectable'),
      ).createElement();

      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));

      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );

      expect(snapshot.nodeCount, 2);
      final textNode = snapshot[const NativeNodeId(1)]!;
      expect(textNode.viewType, const NativeViewType('UITextView'));
      expect(
        textNode.properties['text'],
        const NativeStringValue('Hello Selectable'),
      );
    });

    test(
      'Ordinary Text creates UILabel and remains distinct from SelectableText',
      () {
        final root = const NativeControlRoot(
          child: Text('Plain Text'),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        final textNode = snapshot[const NativeNodeId(1)]!;
        expect(textNode.viewType, const NativeViewType('UILabel'));
        expect(
          textNode.viewType,
          isNot(equals(const NativeViewType('UITextView'))),
        );
      },
    );

    test('SelectableText passes styled properties and text alignment', () {
      final root = const NativeControlRoot(
        child: SelectableText(
          'Styled',
          style: TextStyle(
            color: Color(0xFF0000FF),
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
      ).createElement();

      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));

      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );

      final textNode = snapshot[const NativeNodeId(1)]!;
      expect(textNode.properties['text'], const NativeStringValue('Styled'));
      expect(
        textNode.properties['textColor'],
        const NativeColorValue(0xFF0000FF),
      );
      expect(textNode.properties['fontSize'], const NativeDoubleValue(24.0));
      expect(textNode.properties['fontWeight'], const NativeIntValue(700));
      expect(
        textNode.properties['textAlign'],
        const NativeIntValue(2),
      ); // center
      expect(textNode.properties['textDirection'], const NativeIntValue(1));
    });

    test('Directionality resolves TextAlign start and end correctly', () {
      // LTR: start -> left (0), end -> right (1)
      final ltrRoot = const NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SelectableText('LTR', textAlign: TextAlign.start),
        ),
      ).createElement();
      ltrRoot.mount(null, null);
      ltrRoot.layoutNode.attach(LayoutOwner());
      ltrRoot.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));
      final ltrSnapshot = ltrRoot.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      expect(
        ltrSnapshot[const NativeNodeId(1)]!.properties['textAlign'],
        const NativeIntValue(0),
      );
      expect(
        ltrSnapshot[const NativeNodeId(1)]!.properties['textDirection'],
        const NativeIntValue(1),
      );

      // RTL: start -> right (1), end -> left (0)
      final rtlRoot = const NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: SelectableText('RTL', textAlign: TextAlign.start),
        ),
      ).createElement();
      rtlRoot.mount(null, null);
      rtlRoot.layoutNode.attach(LayoutOwner());
      rtlRoot.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));
      final rtlSnapshot = rtlRoot.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      expect(
        rtlSnapshot[const NativeNodeId(1)]!.properties['textAlign'],
        const NativeIntValue(1),
      );
      expect(
        rtlSnapshot[const NativeNodeId(1)]!.properties['textDirection'],
        const NativeIntValue(0),
      );
    });

    test(
      'SelectableText exposes admitted native interaction and semantics properties',
      () {
        var taps = 0;
        final root = NativeControlRoot(
          child: SelectableText(
            'Native options',
            enableInteractiveSelection: false,
            semanticsLabel: 'Accessible native options',
            onTap: () => taps++,
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(220, 60)));

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final textNode = snapshot[const NativeNodeId(1)]!;

        expect(
          textNode.properties['interactiveSelectionEnabled'],
          const NativeBoolValue(false),
        );
        expect(
          textNode.properties['semanticsLabel'],
          const NativeStringValue('Accessible native options'),
        );
        expect(textNode.eventTypes, contains('onTap'));
        expect(
          (root.child as NativeControlElement).control is SelectableText,
          isTrue,
        );
        final widget =
            (root.child as NativeControlElement).control as SelectableText;
        expect(widget.selectionEnabled, isFalse);

        root.dispatchEvent(
          const NativeEventDescriptor(
            nodeId: NativeNodeId(1),
            eventType: 'onTap',
          ),
        );
        expect(taps, 1);
      },
    );

    test(
      'SelectableText.rich exposes the same admitted interaction surface',
      () {
        final root = const NativeControlRoot(
          child: SelectableText.rich(
            TextSpan(text: 'Rich selectable'),
            enableInteractiveSelection: false,
            semanticsLabel: 'Rich accessibility label',
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(220, 60)));

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final textNode = snapshot[const NativeNodeId(1)]!;
        expect(
          textNode.properties['interactiveSelectionEnabled'],
          const NativeBoolValue(false),
        );
        expect(
          textNode.properties['semanticsLabel'],
          const NativeStringValue('Rich accessibility label'),
        );
      },
    );

    test(
      'SelectableText interaction/semantics updates preserve node identity and remove event state',
      () {
        var taps = 0;
        final root = NativeControlRoot(
          child: SelectableText(
            'Stable native selectable text',
            onTap: () => taps++,
            semanticsLabel: 'Initial semantics',
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(260, 60)));

        final snapshot1 = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        const nodeId = NativeNodeId(1);
        expect(snapshot1[nodeId]!.eventTypes, contains('onTap'));
        expect(
          snapshot1[nodeId]!.properties['semanticsLabel'],
          const NativeStringValue('Initial semantics'),
        );

        root.update(
          const NativeControlRoot(
            child: SelectableText(
              'Stable native selectable text',
              enableInteractiveSelection: false,
            ),
          ),
        );

        final snapshot2 = root.materialiseIncremental(snapshot1);
        expect(snapshot2[nodeId]!.viewType, const NativeViewType('UITextView'));
        expect(
          snapshot2[nodeId]!.properties['interactiveSelectionEnabled'],
          const NativeBoolValue(false),
        );
        expect(
          snapshot2[nodeId]!.properties.containsKey('semanticsLabel'),
          isFalse,
        );
        expect(snapshot2[nodeId]!.eventTypes, isNot(contains('onTap')));
        expect(root.changeSet.removedNodeIds, isEmpty);

        root.dispatchEvent(
          const NativeEventDescriptor(nodeId: nodeId, eventType: 'onTap'),
        );
        expect(taps, 0);
      },
    );

    test(
      'Unrelated parent rebuild preserves NativeNodeId and emits zero property changes',
      () {
        final root = NativeControlRoot(
          child: Container(
            color: const Color(0xFFFFFFFF),
            child: const SelectableText('Stable Message'),
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 100)));

        final snapshot1 = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        expect(snapshot1.nodeCount, 3);
        final selectableIdBefore = const NativeNodeId(2);
        expect(
          snapshot1[selectableIdBefore]!.viewType,
          const NativeViewType('UITextView'),
        );

        // Update parent container's color without changing the child SelectableText
        root.update(
          NativeControlRoot(
            child: Container(
              color: const Color(0xFFEEEEEE),
              child: const SelectableText('Stable Message'),
            ),
          ),
        );

        final snapshot2 = root.materialiseIncremental(snapshot1);

        // SelectableText node ID must remain identical
        expect(
          snapshot2[selectableIdBefore]!.viewType,
          const NativeViewType('UITextView'),
        );
        // Container node changed property, but SelectableText node must NOT be in propertyChangedNodeIds
        expect(root.changeSet.propertyChangedNodeIds, {const NativeNodeId(1)});
        expect(
          root.changeSet.propertyChangedNodeIds.contains(selectableIdBefore),
          isFalse,
        );
        expect(root.changeSet.removedNodeIds, isEmpty);
        expect(
          identical(
            snapshot1[selectableIdBefore],
            snapshot2[selectableIdBefore],
          ),
          isTrue,
        );
      },
    );

    test(
      'Updating text property on SelectableText produces minimal property mutation',
      () {
        final root = const NativeControlRoot(
          child: SelectableText('Initial Text'),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));

        final snapshot1 = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        root.update(
          const NativeControlRoot(child: SelectableText('Updated Text')),
        );

        final snapshot2 = root.materialiseIncremental(snapshot1);

        expect(root.changeSet.isFullRebuild, isFalse);
        expect(root.changeSet.propertyChangedNodeIds, {const NativeNodeId(1)});
        expect(
          snapshot2[const NativeNodeId(1)]!.properties['text'],
          const NativeStringValue('Updated Text'),
        );
      },
    );

    test(
      'Replacing SelectableText disposes native view according to reconciliation rules',
      () {
        final root = const NativeControlRoot(
          child: SelectableText('Will be removed'),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));

        final snapshot1 = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        expect(snapshot1.nodeCount, 2);

        // Replace SelectableText with a Container
        root.update(
          NativeControlRoot(child: Container(color: const Color(0xFF000000))),
        );
        owner.flushLayout();

        final snapshot2 = root.materialiseIncremental(snapshot1);
        // Incompatible widget replacement triggers full rebuild, replacing SelectableText (node 1) with Container (node 2)
        expect(root.changeSet.isFullRebuild, isTrue);
        expect(snapshot2[const NativeNodeId(1)], isNull);
        expect(
          snapshot2[const NativeNodeId(2)]!.viewType,
          const NativeViewType('UIView'),
        );
      },
    );
  });
}
