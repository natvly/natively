import 'package:natively_engine/natively_engine.dart';
import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  test('the reported square and independent child frames survive encoding', () {
    const empty = NativeTreeSnapshot.empty();
    final root = const NativeControlRoot(
      child: SizedBox.square(
        dimension: 60,

        child: DecoratedBox(
          decoration: BoxDecoration(color: Color(0x3341F523), shape: .circle),

          child: Stack(
            alignment: Alignment.topLeft,

            children: [
              Positioned(
                left: 2,
                top: 2,
                width: 6,
                height: 6,

                child: DecoratedBox(
                  decoration: BoxDecoration(color: Color(0xFFFF0000)),
                ),
              ),
            ],
          ),
        ),
      ),
    ).createElement();
    root.mount(null, null);
    root.layoutNode.attach(LayoutOwner());
    root.layoutNode.layout(const BoxConstraints());

    final snapshot = root.materialiseIncremental(empty);
    final box = snapshot.nodes.values.singleWhere(
      (node) => node.properties['shape'] == const NativeIntValue(1),
    );
    final childId = box.children.single;
    final batch = const NativeDiffer().diff(previous: empty, next: snapshot);
    final bytes = const BinaryMutationBatchEncoder().encode(batch);
    final commands = const BinaryMutationBatchDecoder().decode(bytes).mutations;

    expect(
      commands,
      contains(
        SetFrameMutation(id: box.id, frame: const Rect.fromLTWH(0, 0, 60, 60)),
      ),
    );
    expect(
      commands,
      contains(
        SetFrameMutation(id: childId, frame: const Rect.fromLTWH(2, 2, 6, 6)),
      ),
    );
    expect(
      commands.whereType<SetPropertyMutation>().where(
        (command) => command.id == box.id,
      ),
      unorderedEquals([
        SetPropertyMutation(
          id: box.id,
          name: 'backgroundColor',
          value: const NativeColorValue(0x3341F523),
        ),
        SetPropertyMutation(
          id: box.id,
          name: 'shape',
          value: const NativeIntValue(1),
        ),
      ]),
    );
  });
}
