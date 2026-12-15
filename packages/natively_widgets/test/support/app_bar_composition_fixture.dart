import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_widgets/natively_widgets.dart';

bool _usesSystemItems(BuildContext context) {
  for (
    Element? element = context as Element;
    element != null;
    element = element.parent
  ) {
    if (element is NativeControlRootElement) {
      return element.measurementContext?.platform == 1;
    }
  }
  return false;
}

class AppBarCompositionFixture extends StatefulWidget {
  const AppBarCompositionFixture({super.key});

  @override
  State<AppBarCompositionFixture> createState() => _CompositionState();
}

class _CompositionState extends State<AppBarCompositionFixture> {
  final _search = AppBarSearchController();
  static const _counts = <int?>[9, 10, 100, null];

  int _step = 0;
  int _leading = 0;
  int _title = 0;
  int _generation = 0;
  int _activations = 0;
  bool _status = true;
  bool _enabled = true;
  bool _selected = false;
  bool _overflow = false;
  bool _rtl = false;
  bool _largeText = false;
  bool _dark = false;
  bool _styled = false;
  bool _largeBar = false;

  void _change(void Function() update) => setState(update);

  void _activate(int generation) => setState(() {
    _activations += generation.isEven ? 1 : 10;
  });

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = _counts[_step % _counts.length];
    final generation = _generation;
    final media = MediaQuery.of(context);
    final status = _status ? 'Available' : null;

    return MediaQuery(
      data: media.copyWith(
        textScaleFactor: _largeText ? 2 : 1,
        platformBrightness: _dark ? Brightness.dark : Brightness.light,
      ),

      child: Directionality(
        textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,

        child: Scaffold(
          appBar: AppBar(
            leading: _leading == 0
                ? const _Logo()
                : _leading == 1
                ? _StatusAvatar(status: _status)
                : _ProfileAction(
                    enabled: _enabled,
                    selected: _selected,
                    status: _status,
                    styled: _styled,
                    onPressed: () => _activate(generation),
                  ),
            title: _title == 2
                ? const Text('Workspace')
                : _title == 0
                ? _LogoTitle(styled: _styled)
                : _CountTitle(count: count, status: status, styled: _styled),
            titleSize: _title == 2 && _largeBar
                ? AppBarTitleSize.large
                : AppBarTitleSize.standard,
            actions: [
              _UnreadAction(
                key: const ValueKey('inbox-action'),
                count: count,
                enabled: _enabled,
                selected: _selected,
                styled: _styled,
                onPressed: () => _activate(generation),
              ),

              if (_overflow)
                for (var index = 0; index < 8; index++)
                  _UnreadAction(
                    key: ValueKey('extra-$index'),
                    name: 'Inbox $index',
                    count: count,
                    enabled: _enabled,
                    selected: _selected,
                    styled: _styled,
                    onPressed: () => _activate(generation),
                  ),
            ],
            search: AppBarSearch(
              controller: _search,
              entry: AppBarSearchEntry.icon,
              hintText: 'Find messages',
              results: _SearchResults(controller: _search),
            ),
          ),

          body: SingleChildScrollView(
            child: SafeArea(
              child: Column(
                children: [
                  Text(
                    'Composition activations $_activations · generation $_generation',
                  ),

                  Text('Count ${count ?? "none"} · status ${status ?? "none"}'),

                  TextButton(
                    onPressed: () => _change(() => _step++),

                    child: const Text('Next count'),
                  ),

                  TextButton(
                    onPressed: () => _change(() => _status = !_status),

                    child: const Text('Toggle status'),
                  ),

                  TextButton(
                    onPressed: () =>
                        _change(() => _leading = (_leading + 1) % 3),

                    child: const Text('Next leading'),
                  ),

                  TextButton(
                    onPressed: () => _change(() => _title = (_title + 1) % 3),

                    child: const Text('Next title'),
                  ),

                  TextButton(
                    onPressed: () => _change(() => _generation++),

                    child: const Text('Replace callback'),
                  ),

                  TextButton(
                    onPressed: () => _change(() => _enabled = !_enabled),

                    child: const Text('Toggle enabled'),
                  ),

                  TextButton(
                    onPressed: () => _change(() => _selected = !_selected),

                    child: const Text('Toggle selected'),
                  ),

                  TextButton(
                    onPressed: () => _change(() => _styled = !_styled),

                    child: const Text('Toggle styling'),
                  ),

                  TextButton(
                    onPressed: () => _change(() => _overflow = !_overflow),

                    child: const Text('Toggle overflow'),
                  ),

                  TextButton(
                    onPressed: _search.open,

                    child: const Text('Open search'),
                  ),

                  TextButton(
                    onPressed: () => _change(() => _rtl = !_rtl),

                    child: const Text('Toggle RTL'),
                  ),

                  TextButton(
                    onPressed: () => _change(() => _largeText = !_largeText),

                    child: const Text('Toggle larger text'),
                  ),

                  TextButton(
                    onPressed: () => _change(() => _dark = !_dark),

                    child: const Text('Toggle dark'),
                  ),

                  TextButton(
                    onPressed: () => _change(() => _largeBar = !_largeBar),

                    child: const Text('Toggle large ordinary bar'),
                  ),

                  for (var index = 0; index < 36; index++)
                    Text('Message $index'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.square(
      dimension: 28,

      child: DecoratedBox(
        decoration: BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/composition_logo.png'),
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }
}

class _StatusAvatar extends StatefulWidget {
  const _StatusAvatar({required this.status});

  final bool status;

  @override
  State<_StatusAvatar> createState() => _StatusAvatarState();
}

class _StatusAvatarState extends State<_StatusAvatar> {
  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 32,

      child: Stack(
        clipBehavior: Clip.hardEdge,

        children: [
          const ClipOval(
            child: DecoratedBox(
              decoration: BoxDecoration(color: Color(0xFF00695C)),

              child: Center(
                child: Text(
                  'AB',
                  semanticsLabel: '',
                  style: TextStyle(fontSize: 12, color: Colors.white),
                ),
              ),
            ),
          ),

          if (widget.status)
            const PositionedDirectional(
              end: 0,
              bottom: 0,
              width: 8,
              height: 8,

              child: ClipOval(
                child: DecoratedBox(
                  decoration: BoxDecoration(color: Color(0xFF2E7D32)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProfileAction extends StatelessWidget {
  const _ProfileAction({
    required this.status,
    required this.enabled,
    required this.selected,
    required this.styled,
    required this.onPressed,
  });

  final bool status, enabled, selected, styled;
  final void Function() onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.filled(
      tooltip: 'Open Alex profile${status ? ", available" : ""}',
      onPressed: enabled ? onPressed : null,
      isSelected: selected,
      style: styled
          ? IconButton.styleFrom(backgroundColor: const Color(0xFF455A64))
          : null,

      icon: _usesSystemItems(context)
          ? const Icon.adaptive(
              material: Icons.person,
              sfSymbol: SFSymbols.person,
            )
          : _StatusAvatar(status: status),
    );
  }
}

class _UnreadAction extends StatelessWidget {
  const _UnreadAction({
    super.key,
    this.name = 'Open inbox',
    required this.count,
    required this.enabled,
    required this.selected,
    required this.styled,
    required this.onPressed,
  });

  final String name;
  final int? count;
  final bool enabled, selected, styled;
  final void Function() onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.filled(
      tooltip: '$name${count == null ? "" : ", $count unread"}',
      onPressed: enabled ? onPressed : null,
      isSelected: selected,
      style: styled
          ? IconButton.styleFrom(backgroundColor: const Color(0xFF455A64))
          : null,

      icon: _usesSystemItems(context)
          ? const Icon.adaptive(material: Icons.inbox, sfSymbol: SFSymbols.tray)
          : _UnreadContent(count: count, styled: styled),
    );
  }
}

class _UnreadContent extends StatefulWidget {
  const _UnreadContent({required this.count, required this.styled});

  final int? count;
  final bool styled;

  @override
  State<_UnreadContent> createState() => _UnreadContentState();
}

class _UnreadContentState extends State<_UnreadContent> {
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,

      children: [
        const SizedBox.square(
          dimension: 24,

          child: DecoratedBox(
            decoration: BoxDecoration(
              image: DecorationImage(
                image: AssetImage('assets/composition_inbox.png'),
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),

        if (widget.count != null) ...[
          const SizedBox(width: 4),

          _CountPill(
            count: widget.count!,
            styled: widget.styled,
            decorative: true,
          ),
        ],
      ],
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({
    required this.count,
    required this.styled,
    this.decorative = false,
  });

  final int count;
  final bool styled, decorative;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: styled
            ? const Color(0xFF6A1B9A)
            : decorative
            ? Colors.white
            : null,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF757575)),
      ),

      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),

        child: Text(
          '$count',
          semanticsLabel: decorative ? '' : '$count unread',
          style: TextStyle(
            fontSize: 12,
            color: styled
                ? Colors.white
                : decorative
                ? Colors.black
                : null,
          ),
        ),
      ),
    );
  }
}

class _LogoTitle extends StatelessWidget {
  const _LogoTitle({required this.styled});

  final bool styled;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,

      children: [
        const _Logo(),

        const SizedBox(width: 6),
        Flexible(
          child: Text(
            'Natively',
            style: TextStyle(color: styled ? const Color(0xFF6A1B9A) : null),
          ),
        ),
      ],
    );
  }
}

class _CountTitle extends StatelessWidget {
  const _CountTitle({
    required this.count,
    required this.status,
    required this.styled,
  });

  final int? count;
  final String? status;
  final bool styled;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,

      children: [
        Flexible(
          child: Text(
            'Inbox${status == null ? "" : " · $status"}',
            style: TextStyle(color: styled ? const Color(0xFF6A1B9A) : null),
          ),
        ),

        if (count != null) ...[
          const SizedBox(width: 4),

          _CountPill(count: count!, styled: styled),
        ],
      ],
    );
  }
}

class _SearchResults extends StatelessWidget {
  const _SearchResults({required this.controller});

  final AppBarSearchController controller;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,

        children: [
          const Text('Search messages'),

          TextButton(
            onPressed: controller.close,

            child: const Text('Close search'),
          ),
        ],
      ),
    );
  }
}
