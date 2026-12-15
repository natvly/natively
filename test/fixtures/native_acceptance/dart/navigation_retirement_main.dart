import 'dart:async';

import 'package:natively/natively.dart';
import 'package:natively/testing.dart' show activeSessionForTesting;

const _gateERecoveryTest = bool.fromEnvironment('NATIVELY_GATE_E_RECOVERY');

// Application-runtime acceptance for ADR-0025. Removing A changes the actual
// Element tree; B remains mounted, and recreating A allocates a new lifetime.
void main() => runRetirementFixture();

void runRetirementFixture({bool recreateDuringHeldBack = false}) =>
    runApp(_RetirementFixture(recreateDuringHeldBack: recreateDuringHeldBack));

class _RetirementFixture extends StatefulWidget {
  const _RetirementFixture({required this.recreateDuringHeldBack});

  final bool recreateDuringHeldBack;

  @override
  State<_RetirementFixture> createState() => _RetirementFixtureState();
}

class _RetirementFixtureState extends State<_RetirementFixture> {
  bool showA = true;
  int generation = 0;
  String resultA = 'pending';
  String resultA2 = 'pending';
  String resultB = 'pending';
  int disposedARoot = 0;
  int disposedADetail = 0;
  int disposedA2Root = 0;
  int disposedA2Detail = 0;
  int? disposedAWhileNativeHeld;
  Timer? _retireTimer;
  Timer? _idleTimer;
  String _idleTraffic = 'not measured';
  String _publishedNodeIds = 'not captured';
  int _publishedCaptureCount = 0;

  void _observeIdleTraffic() {
    if (_idleTimer != null) return;
    setState(() => _idleTraffic = 'settling');

    _idleTimer = Timer(const Duration(milliseconds: 500), () {
      final session = activeSessionForTesting;
      if (!mounted || session == null) {
        _idleTimer = null;
        return;
      }

      final commitsBefore = session.consumer.commitCallCount;
      final eventsBefore = session.eventBridge.dispatchCount;
      final started = DateTime.now();

      _idleTimer = Timer(const Duration(seconds: 6), () {
        _idleTimer = null;
        if (!mounted || !identical(activeSessionForTesting, session)) return;

        final elapsed = DateTime.now().difference(started).inMilliseconds;
        final commits = session.consumer.commitCallCount - commitsBefore;
        final events = session.eventBridge.dispatchCount - eventsBefore;
        setState(() {
          _idleTraffic = '${elapsed}ms commits=$commits events=$events';
        });
      });
    });
  }

  void _capturePublishedSnapshot() {
    final snapshot = activeSessionForTesting?.engine.committedSnapshot;
    final ids = snapshot?.nodes.keys.map((id) => id.value).toList()?..sort();
    setState(() {
      _publishedNodeIds = ids?.join(',') ?? 'no session';
      _publishedCaptureCount++;
    });
  }

  void _queryPublicationStatus() {
    activeSessionForTesting?.rootElement.requestPublicationStatus();
  }

  void _retireA() {
    if (!showA) return;
    _retireTimer?.cancel();
    _retireTimer = null;
    final disposedBeforeRetirement = disposedARoot + disposedADetail;
    setState(() {
      if (widget.recreateDuringHeldBack) {
        // The new key retires old A and mounts A2 in one logical replacement.
        generation++;
      } else {
        showA = false;
      }
    });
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
    if (owner == 'A2') {
      if (detail) {
        disposedA2Detail++;
      } else {
        disposedA2Root++;
      }
      Timer.run(() {
        if (mounted) setState(() {});
      });
      return;
    }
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
    _idleTimer?.cancel();
    super.dispose();
  }

  void _result(String owner, String? value) {
    if (!mounted) return;
    setState(() {
      if (owner == 'A') {
        resultA = value ?? 'null';
      } else if (owner == 'A2') {
        resultA2 = value ?? 'null';
      } else {
        resultB = value ?? 'null';
      }
    });
  }

  Widget _buildAContent() {
    if (!showA) return const Center(child: Text('A retired'));

    final owner = widget.recreateDuringHeldBack && generation > 0 ? 'A2' : 'A';

    return Navigator(
      key: ValueKey('A-$generation'),
      onGenerateInitialRoutes: (_, _) => [
        NativePageRoute<String>(
          builder: (_) => _RoutePage(
            owner: owner,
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

          if (widget.recreateDuringHeldBack)
            Text(
              'A2 result: $resultA2; A2 disposed: root=$disposedA2Root '
              'detail=$disposedA2Detail',
            ),

          Text(
            'A disposed: root=$disposedARoot detail=$disposedADetail; '
            'during lease=$disposedAWhileNativeHeld',
          ),

          _RetirementButton(
            title: 'Observe idle for 6 seconds',
            onPressed: _observeIdleTraffic,
          ),

          Text('Idle traffic: $_idleTraffic'),

          if (_gateERecoveryTest) ...[
            _RetirementButton(
              title: 'Capture published snapshot',
              onPressed: _capturePublishedSnapshot,
            ),
            _RetirementButton(
              title: 'Query publication status',
              onPressed: _queryPublicationStatus,
            ),
            SizedBox(
              height: 20,
              child: Text('Gate E published ids: $_publishedNodeIds'),
            ),
            Text('Gate E capture count: $_publishedCaptureCount'),
          ],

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
    child: TextButton(child: Text(title), onPressed: onPressed),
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
  int editCallbacks = 0;
  int submitCallbacks = 0;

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
          child: TextButton(
            child: Text(
              widget.detail
                  ? 'Pop ${widget.owner} detail'
                  : 'Push ${widget.owner} detail',
            ),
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
            child: TextButton(
              child: Text(
                widget.detail ? 'Pop A then retire' : 'Push A then retire',
              ),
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
            child: TextField(
              controller: editor,
              focusNode: focus,
              onChanged: (_) => setState(() => editCallbacks++),
              onSubmitted: (_) => setState(() => submitCallbacks++),
            ),
          ),

        if (widget.detail) Text('Editor focus: ${focus.hasFocus}'),
        if (widget.detail)
          Text(
            '${widget.owner} editor state: ${editor.text}; '
            'edits=$editCallbacks submits=$submitCallbacks',
          ),
      ],
    ),
  );
}
