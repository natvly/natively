import 'dart:async';

import 'package:natively/natively.dart';

// Application-runtime acceptance for ADR-0025. Removing A changes the actual
// Element tree; B remains mounted, and recreating A allocates a new lifetime.
void main() => runApp(const _RetirementFixture());

class _RetirementFixture extends StatefulWidget {
  const _RetirementFixture();

  @override
  State<_RetirementFixture> createState() => _RetirementFixtureState();
}

class _RetirementFixtureState extends State<_RetirementFixture> {
  bool showA = true;
  int generation = 0;
  String resultA = 'pending';
  String resultB = 'pending';
  int disposedARoot = 0;
  int disposedADetail = 0;
  int? disposedAWhileNativeHeld;
  Timer? _retireTimer;

  void _retireA() {
    if (!showA) return;
    _retireTimer?.cancel();
    _retireTimer = null;
    final disposedBeforeRetirement = disposedARoot + disposedADetail;
    setState(() => showA = false);
    Timer(const Duration(milliseconds: 200), () {
      if (!mounted) return;
      setState(() {
        disposedAWhileNativeHeld =
            disposedARoot + disposedADetail - disposedBeforeRetirement;
      });
    });
  }

  void _recreateA() {
    setState(() {
      generation++;
      showA = true;
    });
  }

  void _routeDisposed(String owner, bool detail) {
    if (owner != 'A') return;
    if (detail) {
      disposedADetail++;
    } else {
      disposedARoot++;
    }
    Timer.run(() {
      if (mounted) setState(() {});
    });
  }

  void _scheduleRetireA() {
    if (!showA || _retireTimer != null) return;
    _scheduleRetireAAfter(const Duration(seconds: 16));
  }

  void _scheduleRetireAAfter(Duration delay) {
    if (!showA) return;
    _retireTimer?.cancel();
    setState(() {
      _retireTimer = Timer(delay, () {
        _retireTimer = null;
        if (mounted) _retireA();
      });
    });
  }

  @override
  void dispose() {
    _retireTimer?.cancel();
    super.dispose();
  }

  void _result(String owner, String? value) {
    if (!mounted) return;
    setState(() {
      if (owner == 'A') {
        resultA = value ?? 'null';
      } else {
        resultB = value ?? 'null';
      }
    });
  }

  Widget _buildAContent() {
    if (!showA) return const Center(child: Text('A retired'));

    return Navigator(
      key: ValueKey('A-$generation'),
      onGenerateInitialRoutes: (_, _) => [
        NativePageRoute<String>(
          builder: (_) => _RoutePage(
            owner: 'A',
            detail: false,
            onResult: _result,
            onDisposed: _routeDisposed,
            retireSoon: () =>
                _scheduleRetireAAfter(const Duration(milliseconds: 120)),
          ),
        ),
      ],
    );
  }

  Widget _buildBContent() => Navigator(
    key: const ValueKey('B'),
    onGenerateInitialRoutes: (_, _) => [
      NativePageRoute<String>(
        builder: (_) => _RoutePage(
          owner: 'B',
          detail: false,
          onResult: _result,
          onDisposed: _routeDisposed,
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    child: SafeArea(
      child: Column(
        children: [
          _RetirementButton(
            title: showA ? 'Remove A' : 'Recreate A',
            onPressed: showA ? _retireA : _recreateA,
          ),

          _RetirementButton(
            title: !showA
                ? 'A retired'
                : _retireTimer == null
                ? 'Remove A in 16 seconds'
                : 'A retirement scheduled',
            onPressed: _scheduleRetireA,
          ),

          Text('A result: $resultA; B result: $resultB'),

          Text(
            'A disposed: root=$disposedARoot detail=$disposedADetail; '
            'during lease=$disposedAWhileNativeHeld',
          ),

          Expanded(child: _buildAContent()),

          Expanded(child: _buildBContent()),
        ],
      ),
    ),
  );
}

class _RetirementButton extends StatelessWidget {
  const _RetirementButton({required this.title, required this.onPressed});

  final String title;
  final void Function() onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 300,
    height: 56,
    child: Button(title: title, onPressed: onPressed),
  );
}

class _RoutePage extends StatefulWidget {
  const _RoutePage({
    required this.owner,
    required this.detail,
    required this.onResult,
    required this.onDisposed,
    this.retireSoon,
  });

  final String owner;
  final bool detail;
  final void Function(String owner, String? result) onResult;
  final void Function(String owner, bool detail) onDisposed;
  final void Function()? retireSoon;

  @override
  State<_RoutePage> createState() => _RoutePageState();
}

class _RoutePageState extends State<_RoutePage> {
  late final TextEditingController editor = TextEditingController(
    text: '${widget.owner} retained',
  );
  final FocusNode focus = FocusNode();

  @override
  void initState() {
    super.initState();
    focus.addListener(_refreshFocusStatus);
  }

  void _refreshFocusStatus() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.onDisposed(widget.owner, widget.detail);
    focus.removeListener(_refreshFocusStatus);
    editor.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    alignment: Alignment.center,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 250,
          height: 56,
          child: Button(
            title: widget.detail
                ? 'Pop ${widget.owner} detail'
                : 'Push ${widget.owner} detail',
            onPressed: () {
              if (widget.detail) {
                Navigator.of(context).pop<String>('done');
              } else {
                Navigator.of(context)
                    .push<String>(
                      NativePageRoute<String>(
                        builder: (_) => _RoutePage(
                          owner: widget.owner,
                          detail: true,
                          onResult: widget.onResult,
                          onDisposed: widget.onDisposed,
                          retireSoon: widget.retireSoon,
                        ),
                      ),
                    )
                    .then((value) => widget.onResult(widget.owner, value));
              }
            },
          ),
        ),

        if (widget.retireSoon != null)
          SizedBox(
            width: 250,
            height: 56,
            child: Button(
              title: widget.detail ? 'Pop A then retire' : 'Push A then retire',
              onPressed: () {
                if (widget.detail) {
                  Navigator.of(context).pop<String>('done');
                } else {
                  Navigator.of(context)
                      .push<String>(
                        NativePageRoute<String>(
                          builder: (_) => _RoutePage(
                            owner: widget.owner,
                            detail: true,
                            onResult: widget.onResult,
                            onDisposed: widget.onDisposed,
                            retireSoon: widget.retireSoon,
                          ),
                        ),
                      )
                      .then((value) => widget.onResult(widget.owner, value));
                }
                widget.retireSoon?.call();
              },
            ),
          ),

        if (widget.detail)
          SizedBox(
            width: 250,
            height: 60,
            child: TextField(controller: editor, focusNode: focus),
          ),

        if (widget.detail) Text('Editor focus: ${focus.hasFocus}'),
      ],
    ),
  );
}
