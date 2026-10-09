// Stage 1 runtime acceptance entrypoint; uses the existing Counter and host query.
import 'dart:convert';
import 'dart:developer';
import 'dart:ffi';

import 'package:natively/natively.dart';
import 'package:natively/testing.dart';
import 'package:natively_framework/natively_framework.dart'
    show StatefulElement;
import 'package:natively_widgets/src/native_control.dart';

import 'counter.dart';

Color acceptanceBackground() => Colors.white;

void main() {
  runApp(const _ThemeAcceptance());
  registerExtension('ext.natively.themeEvidence', (_, parameters) async {
    final session = activeSessionForTesting!;
    final pointers = <String, int>{};
    CounterState? counter;
    final getView = DynamicLibrary.process()
        .lookupFunction<
          Pointer<Void> Function(Uint64),
          Pointer<Void> Function(int)
        >('natively_ios_get_view');
    void visit(Element element) {
      if (element is NativeHostElement) {
        final address = getView(element.nativeId.value).address;
        if (address != 0) pointers['${element.nativeId.value}'] = address;
      }
      if (element is StatefulElement && element.state is CounterState) {
        counter = element.state as CounterState;
      }
      element.visitChildren(visit);
    }

    visit(session.rootElement);
    if (parameters['increment'] == 'true') {
      counter!.setState(() => counter!.count++);
    }
    return ServiceExtensionResponse.result(
      jsonEncode({
        'views': pointers,
        'state': identityHashCode(counter),
        'count': counter!.count,
        'background': acceptanceBackground().value,
        'brightness': session.currentMediaQueryData.platformBrightness.name,
        'contrast': session.currentMediaQueryData.highContrast,
        'motion': session.currentMediaQueryData.disableAnimations,
        'epoch': session.rootElement.navigationSessionEpoch,
      }),
    );
  });
}

class _ThemeAcceptance extends StatelessWidget {
  const _ThemeAcceptance();

  @override
  Widget build(BuildContext context) => Theme(
    data: ThemeData(
      brightness: MediaQuery.platformBrightnessOf(context),
      backgroundColor: acceptanceBackground(),
    ),
    child: const _ThemedCounter(),
  );
}

class _ThemedCounter extends StatelessWidget {
  const _ThemedCounter();

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(color: Theme.backgroundColorOf(context)),
    child: const Counter(),
  );
}
