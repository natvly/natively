import 'package:natively/natively.dart';
import 'package:natively_engine/natively_engine.dart' show ProductionDirtyQueue;
import 'package:natively_layout/natively_layout.dart' show LayoutOwner;
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart'
    show NativeControlRoot, NativeControlRootElement;
// ignore: implementation_imports
import 'package:natively_widgets/src/implicit_animation_clock.dart';
import 'package:test/test.dart';

void main() {
  test('matches pinned growth, shrink, alignment and sibling geometry', () {
    var completions = 0;
    final fixture = _Fixture(onEnd: () => completions++);
    final original = fixture.content.id;
    final clip = fixture.boundary.id;
    expect(fixture.height, 40);
    expect(
      fixture.boundary.properties['clipBehavior'],
      const NativeValue.int(0),
    );

    fixture.setHeight(120);
    expect(fixture.height, 40);
    expect(fixture.content.frame, const Rect.fromLTWH(0, -80, 80, 120));
    expect(
      fixture.boundary.properties['clipBehavior'],
      const NativeValue.int(1),
    );
    expect(fixture.content.id, original);

    fixture.advance(0);
    fixture.advance(250);
    expect(fixture.height, 60);
    expect(fixture.sibling.frame.top, 60);
    expect(fixture.content.frame.top, -60);
    expect(completions, 0);
    fixture.advance(1001, acknowledge: false);
    expect(fixture.sibling.frame.top, 120);
    expect(completions, 0);
    fixture.flush();
    expect(completions, 1);
    expect(fixture.boundary.id, clip);
    expect(
      fixture.boundary.properties['clipBehavior'],
      const NativeValue.int(0),
    );

    fixture.setHeight(40);
    fixture.advance(1100);
    fixture.advance(1350);
    expect(fixture.height, 100);
    expect(fixture.sibling.frame.top, 100);
    expect(fixture.content.frame.top, 60);
    expect(
      fixture.boundary.properties['clipBehavior'],
      const NativeValue.int(0),
    );
    fixture.advance(2101);
    expect(fixture.height, 40);
    expect(fixture.content.id, original);
    expect(completions, 2);
  });

  test('follows an unstable child without a false completion', () {
    var completions = 0;
    final fixture = _Fixture(onEnd: () => completions++);
    fixture.setHeight(120);
    expect(fixture.height, 40);
    fixture.setHeight(160);
    expect(fixture.height, 160);
    fixture.setHeight(190);
    expect(fixture.height, 190);
    fixture.advance(0);
    fixture.advance(100);
    fixture.advance(1400);
    expect(completions, 0);

    fixture.setHeight(30);
    fixture.advance(1500);
    fixture.advance(1750);
    expect(fixture.height, 150);
  });

  test('retargets from displayed geometry and cancels the old completion', () {
    var completions = 0;
    final fixture = _Fixture(onEnd: () => completions++);
    fixture.setHeight(120);
    fixture.advance(0);
    fixture.advance(250);
    expect(fixture.height, 60);
    fixture.setHeight(100);
    expect(fixture.height, 60);
    fixture.advance(260);
    fixture.advance(510);
    expect(fixture.height, 70);
    expect(completions, 0);
    fixture.advance(1261);
    expect(fixture.height, 100);
    expect(completions, 1);
  });

  test('no-frame fallback and zero duration commit the endpoint once', () {
    for (final (hasClock, duration) in [
      (false, const Duration(seconds: 1)),
      (true, Duration.zero),
    ]) {
      var completions = 0;
      final fixture = _Fixture(
        hasClock: hasClock,
        duration: duration,
        onEnd: () => completions++,
      );
      fixture.setHeight(120, acknowledge: false);
      expect(fixture.height, 120);
      expect(fixture.requests, 0);
      expect(completions, 0);
      fixture.flush();
      fixture.flush();
      expect(completions, 1);
    }
  });

  test('retiring the widget suppresses an uncommitted completion', () {
    var completions = 0;
    final fixture = _Fixture(onEnd: () => completions++);
    fixture.setHeight(120);
    fixture.advance(0);
    fixture.advance(1001, acknowledge: false);
    fixture.root.update(const NativeControlRoot(child: SizedBox()));
    fixture.flush();
    expect(completions, 0);
  });

  test('Clip.none stays virtual while the child grows', () {
    final fixture = _Fixture(clip: Clip.none);
    fixture.setHeight(120);
    expect(fixture.content.parentId, fixture.snapshot.rootNode!.id);
    expect(fixture.sibling.frame.top, 40);
    expect(fixture.content.frame.top, -80);
  });
}

class _Fixture {
  _Fixture({
    bool hasClock = true,
    Duration duration = const Duration(seconds: 1),
    Clip clip = Clip.hardEdge,
    void Function()? onEnd,
  }) {
    clock = ImplicitAnimationClock(
      requestDisplayFrame: hasClock ? () => requests++ : null,
      scheduleTurn: _turns.add,
    );
    root =
        NativeControlRoot(
            child: ImplicitAnimationClockScope(
              clock: clock,

              child: _SizeCase(
                height: _height,
                duration: duration,
                clip: clip,
                onEnd: onEnd,
              ),
            ),
          ).createElement()
          ..assignScheduler(_builds)
          ..mount(null, null);
    _owner.rootNode = root.layoutNode;
    _owner.stageRootConstraints(
      const BoxConstraints.tightFor(width: 200, height: 300),
    );
    flush();
    addTearDown(() {
      root.deactivate();
      root.unmount();
      clock.close();
      _height.dispose();
    });
  }

  late final NativeControlRootElement root;
  late final ImplicitAnimationClock clock;
  final _height = ValueNotifier<double>(40);
  final _owner = LayoutOwner();
  final _builds = ProductionDirtyQueue();
  final _turns = <void Function()>[];

  var _committed = const NativeTreeSnapshot.empty();
  late NativeTreeSnapshot snapshot;
  int requests = 0;

  NativeNode get content => _colored(const NativeColorValue(0xffff0000));
  NativeNode get sibling => _colored(const NativeColorValue(0xff0000ff));
  NativeNode get boundary => snapshot[content.parentId!]!;
  double get height => boundary.frame.height;

  NativeNode _colored(NativeColorValue color) => snapshot.nodes.values
      .singleWhere((node) => node.properties['backgroundColor'] == color);

  void setHeight(double height, {bool acknowledge = true}) {
    _height.value = height;
    flush(acknowledge: acknowledge);
  }

  void advance(int milliseconds, {bool acknowledge = true}) {
    clock.advance(Duration(milliseconds: milliseconds));
    flush(acknowledge: acknowledge);
  }

  void flush({bool acknowledge = true}) {
    _builds.flush();
    _owner.flushLayout();
    snapshot = root.materialiseIncremental(_committed);
    if (!acknowledge) return;

    root.acknowledgePendingMutations(snapshot: snapshot);
    _committed = snapshot;
    clock.didCommit();
    for (final turn in _turns.toList()) {
      _turns.remove(turn);
      turn();
    }
  }
}

class _SizeCase extends StatelessWidget {
  const _SizeCase({
    required this.height,
    required this.duration,
    required this.clip,
    this.onEnd,
  });

  final ValueListenable<double> height;
  final Duration duration;
  final Clip clip;
  final void Function()? onEnd;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        textDirection: TextDirection.ltr,
        mainAxisSize: MainAxisSize.min,

        children: [
          AnimatedSize(
            alignment: Alignment.bottomRight,
            duration: duration,
            reverseDuration: const Duration(milliseconds: 100),
            clipBehavior: clip,
            onEnd: onEnd,

            child: ValueListenableBuilder<double>(
              valueListenable: height,
              child: const DecoratedBox(
                decoration: BoxDecoration(color: Color(0xffff0000)),
              ),
              builder: (context, extent, child) =>
                  SizedBox(width: 80, height: extent, child: child),
            ),
          ),

          const SizedBox(
            width: 20,
            height: 20,

            child: DecoratedBox(
              decoration: BoxDecoration(color: Color(0xff0000ff)),
            ),
          ),
        ],
      ),
    );
  }
}
