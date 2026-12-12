import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('omitting pixels still loads; first frame replaces initials', (
    tester,
  ) async {
    final provider = _ControlledProvider();
    final frames = <(int?, bool)>[];

    await tester.pumpWidget(
      _OracleApp(
        child: _BuilderAvatar(provider: provider, frames: frames),
      ),
    );

    expect(provider.loads, 1);
    expect(find.text('BE'), findsOneWidget);
    expect(find.byType(RawImage), findsNothing);
    expect(frames.last, (null, false));
    expect(find.bySemanticsLabel('Profile photograph'), findsNothing);
    expect(tester.getSize(find.byType(_BuilderAvatar)), const Size(48, 48));

    await _ready(tester, provider);
    await tester.pump();

    expect(find.text('BE'), findsNothing);
    expect(find.byType(RawImage), findsOneWidget);
    expect(frames.last, (0, false));
    expect(find.bySemanticsLabel('Profile photograph'), findsOneWidget);
    expect(provider.loads, 1);
    expect(tester.getSize(find.byType(_BuilderAvatar)), const Size(48, 48));
  });

  testWidgets('latest error builder replaces frame output and owns semantics', (
    tester,
  ) async {
    final provider = _ControlledProvider();
    final frames = <(int?, bool)>[];

    await tester.pumpWidget(
      _OracleApp(
        child: _BuilderAvatar(provider: provider, frames: frames),
      ),
    );
    final state = tester.state(find.byType(Image));
    await tester.pumpWidget(
      _OracleApp(
        child: _BuilderAvatar(
          provider: provider,
          frames: frames,
          failureText: 'Current failure widget',
        ),
      ),
    );
    final frameCallsBeforeFailure = frames.length;
    provider.fail(Exception('controlled decode failure'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Current failure widget'), findsOneWidget);
    expect(find.text('BE'), findsNothing);
    expect(find.byType(RawImage), findsNothing);
    expect(find.bySemanticsLabel('Profile photograph'), findsNothing);
    expect(frames.length, frameCallsBeforeFailure);
    expect(tester.state(find.byType(Image)), same(state));
    expect(provider.loads, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('source replacement retains State and ignores detached streams', (
    tester,
  ) async {
    // Distinct controlled streams test widget semantics, not HTTP/cache identity.
    final firstA = _ControlledProvider();
    final sourceB = _ControlledProvider();
    final nextA = _ControlledProvider();
    final frames = <(int?, bool)>[];

    await tester.pumpWidget(
      _OracleApp(
        child: _BuilderAvatar(provider: firstA, frames: frames),
      ),
    );
    final state = tester.state(find.byType(Image));
    await tester.pumpWidget(
      _OracleApp(
        child: _BuilderAvatar(provider: sourceB, frames: frames),
      ),
    );
    await tester.pumpWidget(
      _OracleApp(
        child: _BuilderAvatar(provider: nextA, frames: frames),
      ),
    );
    await _ready(tester, firstA);
    await tester.pump();
    expect(find.text('BE'), findsOneWidget);
    expect(frames.last, (null, false));

    await _ready(tester, nextA, width: 30, height: 90);
    await tester.pump();
    sourceB.fail(Exception('stale B failure'));
    await tester.pump();

    final pixels = tester.widget<RawImage>(find.byType(RawImage));
    expect(pixels.image!.width, 30);
    expect(pixels.image!.height, 90);
    expect(find.text('Failure'), findsNothing);
    expect(frames.last, (0, false));
    expect(tester.state(find.byType(Image)), same(state));
    expect(tester.takeException(), isNull);
    expect([firstA.loads, sourceB.loads, nextA.loads], [1, 1, 1]);
  });

  testWidgets('Image dimensions do not constrain a builder replacement', (
    tester,
  ) async {
    final provider = _ControlledProvider();
    await tester.pumpWidget(
      _OracleApp(child: _ReplacementSizeExample(provider: provider)),
    );
    expect(tester.getSize(find.byType(Image)), const Size(80, 30));

    await _ready(tester, provider);
    await tester.pump();
    expect(tester.getSize(find.byType(Image)), const Size(11, 7));
  });

  testWidgets('ordinary button has one named action and latest callback', (
    tester,
  ) async {
    final provider = _ControlledProvider();
    final failure = _ControlledProvider();
    var oldCalls = 0;
    var currentCalls = 0;

    await tester.pumpWidget(
      _OracleApp(
        child: _ButtonExample(provider: provider, onPressed: () => oldCalls++),
      ),
    );
    _expectSoleButton(tester, enabled: true);
    await tester.tap(find.byType(IconButton));
    expect(oldCalls, 1);

    await tester.pumpWidget(
      _OracleApp(
        child: _ButtonExample(
          provider: provider,
          onPressed: () => currentCalls++,
        ),
      ),
    );
    await _ready(tester, provider);
    await tester.pump();
    _expectSoleButton(tester, enabled: true);
    await tester.tap(find.byType(IconButton));
    expect(oldCalls, 1);
    expect(currentCalls, 1);

    await tester.pumpWidget(
      _OracleApp(
        child: _ButtonExample(
          provider: failure,
          onPressed: () => currentCalls++,
        ),
      ),
    );
    expect(find.text('BE'), findsOneWidget);
    expect(find.byType(RawImage), findsNothing);
    failure.fail(Exception('controlled HTTP failure'));
    await tester.pump();
    await tester.pump();
    _expectSoleButton(tester, enabled: true);
    await tester.tap(find.byType(IconButton));
    expect(currentCalls, 2);

    await tester.pumpWidget(
      _OracleApp(child: _ButtonExample(provider: failure, onPressed: null)),
    );
    _expectSoleButton(tester, enabled: false);
    await tester.tap(find.byType(IconButton));
    expect(currentCalls, 2);
  });

  testWidgets('loading progress null does not distinguish pending from ready', (
    tester,
  ) async {
    final provider = _ControlledProvider();
    final observed = <(int?, ImageChunkEvent?)>[];
    await tester.pumpWidget(
      _OracleApp(
        child: _LoadingContractImage(provider: provider, observed: observed),
      ),
    );
    expect(observed.last, (null, null));

    await _ready(tester, provider);
    await tester.pump();
    expect(observed.last, (0, null));
  });

  testWidgets('frame builder can wrap the supplied image child', (
    tester,
  ) async {
    final provider = _ControlledProvider();
    await tester.pumpWidget(
      _OracleApp(child: _WrappedImage(provider: provider)),
    );
    expect(find.byType(RawImage), findsOneWidget);
    expect(tester.getSize(find.byType(Image)), const Size(27, 23));

    await _ready(tester, provider);
    await tester.pump();
    expect(tester.getSize(find.byType(Image)), const Size(27, 23));
    expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
  });
}

void _expectSoleButton(WidgetTester tester, {required bool enabled}) {
  var buttons = 0;
  var tapActions = 0;
  final labels = <String>[];

  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (data.flagsCollection.isButton) buttons++;
    if (data.hasAction(ui.SemanticsAction.tap)) tapActions++;
    if (data.label.isNotEmpty) labels.add(data.label);
    if (data.tooltip.isNotEmpty) labels.add(data.tooltip);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(
    tester.binding.renderViews.single.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  expect(buttons, 1);
  expect(tapActions, enabled ? 1 : 0);
  expect(labels, contains('Open profile'));
  expect(labels.any((label) => label.contains('Profile photograph')), isFalse);
  expect(labels.any((label) => label.contains('BE')), isFalse);
}

Future<void> _ready(
  WidgetTester tester,
  _ControlledProvider provider, {
  int width = 120,
  int height = 60,
}) async {
  final image = await tester.runAsync(
    () => createTestImage(width: width, height: height, cache: false),
  );
  provider.ready(image!);
}

class _ControlledProvider extends ImageProvider<_ControlledProvider> {
  final _result = Completer<ImageInfo>();
  int loads = 0;

  @override
  Future<_ControlledProvider> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _ControlledProvider key,
    ImageDecoderCallback decode,
  ) {
    loads++;
    return OneFrameImageStreamCompleter(_result.future);
  }

  void ready(ui.Image image) => _result.complete(ImageInfo(image: image));

  void fail(Object error) => _result.completeError(error);
}

class _OracleApp extends StatelessWidget {
  const _OracleApp({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(body: Center(child: child)),
  );
}

class _BuilderAvatar extends StatelessWidget {
  const _BuilderAvatar({
    required this.provider,
    this.frames,
    this.failureText = 'Failure',
    this.decorative = false,
  });

  final ImageProvider provider;
  final List<(int?, bool)>? frames;
  final String failureText;
  final bool decorative;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 48,
    height: 48,
    child: ClipOval(
      child: Image(
        key: const ValueKey('stable-image'),
        image: provider,
        fit: BoxFit.cover,
        semanticLabel: 'Profile photograph',
        excludeFromSemantics: decorative,
        frameBuilder: (context, child, frame, synchronous) {
          frames?.add((frame, synchronous));
          return frame == null
              ? Text('BE', semanticsLabel: decorative ? '' : 'Profile initials')
              : child;
        },
        errorBuilder: (context, error, stack) =>
            Text(failureText, semanticsLabel: decorative ? '' : failureText),
      ),
    ),
  );
}

class _ReplacementSizeExample extends StatelessWidget {
  const _ReplacementSizeExample({required this.provider});

  final ImageProvider provider;

  @override
  Widget build(BuildContext context) => Image(
    image: provider,
    width: 11,
    height: 7,
    frameBuilder: (context, child, frame, synchronous) =>
        frame == null ? const SizedBox(width: 80, height: 30) : child,
  );
}

class _ButtonExample extends StatelessWidget {
  const _ButtonExample({required this.provider, required this.onPressed});

  final ImageProvider provider;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 64,
    height: 64,
    child: IconButton(
      tooltip: 'Open profile',
      onPressed: onPressed,
      icon: _BuilderAvatar(provider: provider, decorative: true),
    ),
  );
}

class _LoadingContractImage extends StatelessWidget {
  const _LoadingContractImage({required this.provider, required this.observed});

  final ImageProvider provider;
  final List<(int?, ImageChunkEvent?)> observed;

  @override
  Widget build(BuildContext context) {
    int? currentFrame;

    return Image(
      image: provider,
      frameBuilder: (context, child, frame, synchronous) {
        currentFrame = frame;
        return child;
      },
      loadingBuilder: (context, child, progress) {
        observed.add((currentFrame, progress));
        return child;
      },
    );
  }
}

class _WrappedImage extends StatelessWidget {
  const _WrappedImage({required this.provider});

  final ImageProvider provider;

  @override
  Widget build(BuildContext context) => Image(
    image: provider,
    width: 11,
    height: 7,
    frameBuilder: (context, child, frame, synchronous) =>
        Padding(padding: const EdgeInsets.all(8), child: child),
  );
}
