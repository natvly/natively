// ignore_for_file: depend_on_referenced_packages
import 'package:natively/natively.dart';

// Separate acceptance application; never replaces an example entrypoint.
void main() => runApp(const NativeApp(home: _IdentityPage()));

class _IdentityPage extends StatefulWidget {
  const _IdentityPage();

  @override
  State<_IdentityPage> createState() => _IdentityState();
}

class _IdentityState extends State<_IdentityPage> {
  int _step = 0;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: _step == 13 ? TextDirection.rtl : TextDirection.ltr,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Progress identity'),
        actions: [_Status(step: _step, label: 'Bar status')],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Step $_step'),
              _Status(step: _step, label: 'Body status'),
              TextButton(
                onPressed: () => setState(() => _step++),
                child: const Text('Next layout'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Status extends StatelessWidget {
  const _Status({required this.step, required this.label});

  final int step;
  final String label;

  @override
  Widget build(BuildContext context) {
    const directional = EdgeInsetsDirectional.fromSTEB(7, 11, 13, 17);
    final padding = switch (step) {
      1 || 7 || 10 || 13 || 14 => directional,
      2 || 8 || 9 => const EdgeInsets.all(2),
      _ => null,
    };
    final constraints = switch (step) {
      4 || 7 || 8 => const BoxConstraints.tightFor(width: 48, height: 48),
      5 || 9 || 11 => const BoxConstraints.tightFor(width: 56, height: 56),
      _ => null,
    };
    return CircularProgressIndicator(
      key: ValueKey(step < 19 ? 'retained' : 'replacement'),
      padding: padding,
      constraints: constraints,
      androidVariant: step == 16 || step == 17
          ? AndroidCircularProgressVariant.wavy
          : null,
      iosStyle: step == 16 || step == 17
          ? IOSActivityIndicatorStyle.large
          : null,
      color: step == 16 || step == 17 ? const Color(0xff006699) : null,
      value: step == 17 ? .5 : null,
      semanticsLabel: label,
      semanticsValue: 'Step $step',
    );
  }
}
