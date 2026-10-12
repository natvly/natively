import 'dart:async';

import 'package:natively/natively.dart';

int _ingressErrors = 0;
void Function()? _showIngressError;

void main() {
  runZonedGuarded(() => runApp(const NativeApp(home: _ImperativeHome())), (
    error,
    stack,
  ) {
    _ingressErrors++;
    _showIngressError?.call();
  });
}

class _ImperativeHome extends StatefulWidget {
  const _ImperativeHome();

  @override
  State<_ImperativeHome> createState() => _ImperativeHomeState();
}

class _ImperativeHomeState extends State<_ImperativeHome> {
  int taps = 0;

  @override
  void initState() {
    super.initState();
    _showIngressError = () => setState(() {});
  }

  @override
  void dispose() {
    _showIngressError = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    alignment: Alignment.center,
    child: Column(
      mainAxisSize: .min,
      children: [
        Text('Ingress errors $_ingressErrors'),
        Text('Home taps $taps'),
        SizedBox(
          width: 240,
          height: 60,
          child: Button(
            label: 'Tap Home',
            onPressed: () => setState(() => taps++),
          ),
        ),
        SizedBox(
          width: 240,
          height: 60,
          child: Button(
            label: 'Push details',
            onPressed: () => Navigator.of(context).push<void>(
              NativePageRoute<void>(builder: (_) => const _ImperativeDetails()),
            ),
          ),
        ),
      ],
    ),
  );
}

class _ImperativeDetails extends StatelessWidget {
  const _ImperativeDetails();

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    alignment: Alignment.center,
    child: const Text('Imperative details'),
  );
}
