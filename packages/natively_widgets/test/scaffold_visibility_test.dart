import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/navigation/presentation_root.dart';
import 'package:test/test.dart';

void main() {
  test(
    'resize-false reveal excludes only actual viewport keyboard overlap',
    () async {
      final focus = FocusNode();
      final root =
          NativeControlRoot(
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: MediaQuery(
                  data: const MediaQueryData(
                    size: Size(400, 800),
                    viewInsets: EdgeInsets.only(bottom: 300),
                  ),
                  child: Scaffold(
                    resizeToAvoidBottomInset: false,
                    appBar: const SizedBox(height: 80),
                    bottomNavigationBar: const SizedBox(height: 48),
                    body: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 500),
                          SizedBox(
                            height: 40,
                            child: TextField(focusNode: focus),
                          ),
                          const SizedBox(height: 400),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ).createElement()
            ..assignScheduler(DeterministicScheduler())
            ..mount(null, null);
      addTearDown(() {
        root.deactivate();
        root.unmount();
        focus.dispose();
      });
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      focus.requestFocus();
      await Future<void>.delayed(Duration.zero);
      final reveal = root
          .stagePendingMutations()
          .whereType<EnsureVisibleMutation>()
          .single;
      // Viewport is root 80..752; keyboard occupies 500..800. Intersection=252.
      expect(reveal.viewportInsets, const EdgeInsets.only(bottom: 252));
      expect(reveal.descendantRect, const Rect.fromLTWH(0, 500, 400, 40));
    },
  );

  for (final lazy in [false, true]) {
    test(
      'resize, zero residual insets, unchanged rebuild / lazy=$lazy',
      () async {
        final scheduler = DeterministicScheduler();
        final focus = FocusNode();
        Widget scroll() => lazy
            ? ListView(
                itemExtent: 50,
                children: [
                  const SizedBox(height: 50),
                  SizedBox(height: 50, child: TextField(focusNode: focus)),
                  const SizedBox(height: 50),
                  const SizedBox(height: 50),
                  const SizedBox(height: 50),
                ],
              )
            : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 50),
                    SizedBox(height: 50, child: TextField(focusNode: focus)),
                    const SizedBox(height: 150),
                  ],
                ),
              );
        NativeControlRoot build(double inset) => NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: MediaQuery(
              data: MediaQueryData(
                size: const Size(100, 200),
                viewInsets: EdgeInsets.only(bottom: inset),
              ),
              child: Scaffold(body: scroll()),
            ),
          ),
        );
        final root = build(0).createElement()
          ..assignScheduler(scheduler)
          ..mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(100, 200)));
        root.acknowledgePendingMutations();
        focus.requestFocus();
        await Future<void>.delayed(Duration.zero);
        expect(
          root.stagePendingMutations().whereType<EnsureVisibleMutation>(),
          hasLength(1),
        );
        root.acknowledgePendingMutations();

        root.update(build(80));
        scheduler.flush();
        owner.flushLayout();
        await Future<void>.delayed(Duration.zero);
        final reveal = root
            .stagePendingMutations()
            .whereType<EnsureVisibleMutation>()
            .single;
        expect(
          reveal.viewportInsets,
          EdgeInsets.zero,
          reason:
              'The viewport already ends at root y=120, above the keyboard.',
        );
        expect(reveal.descendantRect, const Rect.fromLTWH(0, 50, 100, 50));
        root.acknowledgePendingMutations();

        root.update(build(80));
        scheduler.flush();
        owner.flushLayout();
        await Future<void>.delayed(Duration.zero);
        expect(
          root.stagePendingMutations().whereType<EnsureVisibleMutation>(),
          isEmpty,
        );
        root.deactivate();
        root.unmount();
        focus.dispose();
      },
    );
  }

  test(
    'moved viewport origin with unchanged dimensions reveals once',
    () async {
      final scheduler = DeterministicScheduler();
      final focus = FocusNode();
      final scroll = SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: 40, child: TextField(focusNode: focus)),
            const SizedBox(height: 900),
          ],
        ),
      );
      NativeControlRoot build(double top, double bottom) => NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(400, 800),
              viewInsets: EdgeInsets.only(bottom: 100),
            ),
            child: Padding(
              padding: EdgeInsets.only(top: top, bottom: bottom),
              child: scroll,
            ),
          ),
        ),
      );
      final root = build(40, 40).createElement()
        ..assignScheduler(scheduler)
        ..mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      focus.requestFocus();
      await Future<void>.delayed(Duration.zero);
      expect(
        root
            .stagePendingMutations()
            .whereType<EnsureVisibleMutation>()
            .single
            .viewportInsets,
        const EdgeInsets.only(bottom: 60),
      );
      root.acknowledgePendingMutations();
      root.update(build(80, 0));
      scheduler.flush();
      owner.flushLayout();
      await Future<void>.delayed(Duration.zero);
      expect(
        root
            .stagePendingMutations()
            .whereType<EnsureVisibleMutation>()
            .single
            .viewportInsets,
        const EdgeInsets.only(bottom: 100),
      );
      root.acknowledgePendingMutations();
      root.update(build(80, 0));
      scheduler.flush();
      owner.flushLayout();
      await Future<void>.delayed(Duration.zero);
      expect(
        root.stagePendingMutations().whereType<EnsureVisibleMutation>(),
        isEmpty,
      );
      root.deactivate();
      root.unmount();
      focus.dispose();
    },
  );

  for (final resize in [true, false]) {
    test(
      'presentation boundary uses its original local occlusion / resize=$resize',
      () async {
        final focus = FocusNode();
        final root =
            NativeControlRoot(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: MediaQuery(
                    data: const MediaQueryData(
                      size: Size(400, 800),
                      viewInsets: EdgeInsets.only(bottom: 300),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 50),
                        NavigationPresentationRoot(
                          key: const ValueKey('sheet'),
                          environment: const MediaQueryData(
                            size: Size(400, 500),
                            viewInsets: EdgeInsets.only(bottom: 120),
                          ),
                          textDirection: TextDirection.ltr,
                          content: Scaffold(
                            resizeToAvoidBottomInset: resize,
                            appBar: const SizedBox(height: 40),
                            bottomNavigationBar: const SizedBox(height: 30),
                            body: SingleChildScrollView(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const SizedBox(height: 250),
                                  SizedBox(
                                    height: 40,
                                    child: TextField(focusNode: focus),
                                  ),
                                  const SizedBox(height: 400),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ).createElement()
              ..assignScheduler(DeterministicScheduler())
              ..mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
        focus.requestFocus();
        await Future<void>.delayed(Duration.zero);
        final reveal = root
            .stagePendingMutations()
            .whereType<EnsureVisibleMutation>()
            .single;
        expect(reveal.descendantRect, const Rect.fromLTWH(0, 250, 400, 40));
        expect(
          reveal.viewportInsets,
          resize ? EdgeInsets.zero : const EdgeInsets.only(bottom: 90),
        ); // viewport 40..470, visible <=380.
        root.deactivate();
        root.unmount();
        focus.dispose();
      },
    );
  }
}
