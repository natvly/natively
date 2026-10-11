import 'dart:io';

import 'package:natively/natively.dart';

import 'form_screen.dart';
import 'text_input_surface.dart';

void main() {
  runApp(const NativeApp(home: _Home()));
}

class _Home extends StatefulWidget {
  const _Home();

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  String? result;

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    alignment: .center,

    child: Column(
      mainAxisSize: .min,
      children: [
        SizedBox(
          width: 240,
          height: 60,
          child: Button(
            label: result == null ? 'Push details' : 'Push again ($result)',

            onPressed: () async {
              if (const bool.fromEnvironment('NATIVELY_NAV_BENCH')) {
                stdout.writeln(
                  'NAV_BENCH_CALLBACK_US ${DateTime.now().microsecondsSinceEpoch}',
                );
              }

              Navigator.of(context).push(
                NativePageRoute(
                  settings: const RouteSettings(name: 'Form Screen'),

                  builder: (context) => const FormScreen(),
                ),
              );

              // if (mounted) setState(() => result = value);
            },
          ),
        ),

        SizedBox(
          width: 240,
          height: 60,
          child: Button(
            label: 'Open Form 2',

            onPressed: () async {
              Navigator.of(context).push(
                NativePageRoute(
                  settings: const RouteSettings(name: 'Text Input Surface'),

                  builder: (context) => const DecoratedBox(
                    decoration: BoxDecoration(color: Colors.white),
                    child: TextInputAcceptanceSurface(),
                  ),
                ),
              );

              // if (mounted) setState(() => result = value);
            },
          ),
        ),
      ],
    ),
  );
}
