// ignore_for_file: avoid_print
import 'dart:async' show Timer;
import 'dart:io' show Platform;
import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: _ProgressPage()));

class _ProgressPage extends StatefulWidget {
  const _ProgressPage();

  @override
  State<_ProgressPage> createState() => _ProgressState();
}

class _ProgressState extends State<_ProgressPage> {
  final _search = AppBarSearchController();
  Timer? _statusUpdate;
  bool _dark = false, _rtl = false, _large = false, _styled = false;
  bool _overflow = false, _visible = true, _enabled = true;
  int _step = 0, _activation = 0, _generation = 0;

  @override
  void dispose() {
    _statusUpdate?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final values = <double?>[null, .25, .75, 2, -.5];
    final value = Platform.isAndroid ? values[_step % values.length] : null;
    final generation = _generation;
    final media = MediaQuery.of(context);
    return Theme(
      data: ThemeData(brightness: _dark ? Brightness.dark : Brightness.light),
      child: MediaQuery(
        data: media.copyWith(
          platformBrightness: _dark ? Brightness.dark : Brightness.light,
          textScaleFactor: _large ? 2 : 1,
        ),
        child: Directionality(
          textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(
            appBar: AppBar(
              leading: const CircularProgressIndicator(
                semanticsLabel: 'Connecting',
              ),
              title: const _ProgressTitle(),
              actions: [
                if (_overflow)
                  for (var i = 0; i < 7; i++)
                    TextButton(
                      key: ValueKey('neighbor$i'),
                      onPressed: () => setState(() {
                        _activation++;
                        print('PROGRESS neighbor=$i count=$_activation');
                      }),
                      child: Text('Neighbor $i'),
                    ),
                if (_visible)
                  CircularProgressIndicator(
                    key: const ValueKey('status'),
                    value: value,
                    color: _styled ? const Color(0xffbb2200) : null,
                    semanticsLabel: 'Uploading',
                    semanticsValue: 'Step $_step',
                  ),
                TextButton(
                  onPressed: _enabled
                      ? () => setState(() {
                          _activation += generation == 0 ? 1 : 10;
                          print(
                            'PROGRESS current generation=$generation count=$_activation',
                          );
                        })
                      : null,
                  child: const Text('Save'),
                ),
              ],
              search: AppBarSearch(
                controller: _search,
                hintText: 'Find documents',
                results: const Center(child: Text('Search documents')),
              ),
            ),
            body: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Uploading: step $_step; activations $_activation'),
                    if (_visible)
                      CircularProgressIndicator(
                        key: const ValueKey('body'),
                        value: value,
                        color: _styled ? const Color(0xffbb2200) : null,
                        backgroundColor: _styled && Platform.isAndroid
                            ? const Color(0xffdddddd)
                            : null,
                        strokeWidth: _styled && Platform.isAndroid ? 3 : null,
                        trackGap: _styled && Platform.isAndroid ? 2 : null,
                        semanticsLabel: 'Uploading documents',
                        padding: const EdgeInsets.all(8),
                      ),
                    TextButton(
                      onPressed: () => setState(() => _step++),
                      child: const Text('Next value'),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _styled = !_styled),
                      child: const Text('Style / clear'),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _dark = !_dark),
                      child: const Text('Light / dark'),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _rtl = !_rtl),
                      child: const Text('LTR / RTL'),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _large = !_large),
                      child: const Text('Text scale'),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _overflow = !_overflow),
                      child: const Text('Overflow'),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _visible = !_visible),
                      child: const Text('Remove / insert'),
                    ),
                    TextButton(
                      onPressed: () {
                        _statusUpdate?.cancel();
                        _statusUpdate = Timer(const Duration(seconds: 8), () {
                          if (mounted) setState(() => _step++);
                        });
                      },
                      child: const Text('Arm status update'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).push<void>(
                        NativePageRoute<void>(
                          builder: (_) => const _ProgressDetail(),
                        ),
                      ),
                      child: const Text('Navigate'),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        _generation++;
                        _enabled = !_enabled;
                      }),
                      child: const Text('Callback / enabled'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressTitle extends StatelessWidget {
  const _ProgressTitle();

  @override
  Widget build(BuildContext context) => const Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('Documents'),
      SizedBox(width: 8),
      CircularProgressIndicator(semanticsLabel: ''),
    ],
  );
}

class _ProgressDetail extends StatelessWidget {
  const _ProgressDetail();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const AppBar(title: Text('Progress detail')),
    body: SafeArea(
      child: Column(
        children: [
          const CircularProgressIndicator(semanticsLabel: 'Detail loading'),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Return'),
          ),
        ],
      ),
    ),
  );
}
