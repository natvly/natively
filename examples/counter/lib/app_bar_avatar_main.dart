// ignore_for_file: avoid_print
import 'dart:async';
import 'dart:io' show Platform;

import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: _AvatarScreen()));

class _AvatarScreen extends StatefulWidget {
  const _AvatarScreen();

  @override
  State<_AvatarScreen> createState() => _AvatarScreenState();
}

class _AvatarScreenState extends State<_AvatarScreen> {
  final _search = AppBarSearchController();
  int _count = 0;
  int _generation = 0;
  bool _actionLeading = false;
  bool _enabled = true;
  bool _selected = false;
  bool _overflow = false;
  bool _longName = false;
  bool _image = false;
  bool _removed = false;
  bool _rtl = false;
  bool _dark = false;
  bool _largeText = false;
  bool _ordinaryTitle = false;
  bool _largeBar = false;
  bool _styled = false;
  final List<Timer> _overflowTimers = [];

  void _change(void Function() change) => setState(change);

  void _activate(int generation) => setState(() {
    _count += generation.isEven ? 1 : 10;
    print('AVATAR activation=$_count generation=$generation');
  });

  void _armOverflowChanges() {
    for (final timer in _overflowTimers) {
      timer.cancel();
    }
    _overflowTimers.clear();
    for (var phase = 1; phase <= 3; phase++) {
      _overflowTimers.add(
        Timer(Duration(seconds: phase * 12), () {
          if (!mounted) return;
          setState(() {
            _generation++;
            _enabled = phase == 2;
            _selected = phase == 2;
            if (phase == 3) {
              _removed = true;
              _overflow = false;
            }
          });
          print('AVATAR overflow-phase=$phase generation=$_generation');
        }),
      );
    }
  }

  @override
  void dispose() {
    for (final timer in _overflowTimers) {
      timer.cancel();
    }
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final generation = _generation;
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        platformBrightness: _dark ? Brightness.dark : Brightness.light,
        textScaleFactor: _largeText ? 2 : 1,
      ),
      child: Directionality(
        textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          appBar: AppBar(
            title: _ordinaryTitle
                ? const Text('People')
                : _AvatarHeading(longName: _longName, generation: generation),
            titleSize: _ordinaryTitle && _largeBar
                ? AppBarTitleSize.large
                : AppBarTitleSize.standard,
            leading: _removed
                ? null
                : _actionLeading
                ? _AvatarAction(
                    key: const ValueKey('leading-action'),
                    name: 'Leading profile',
                    enabled: _enabled,
                    selected: _selected,
                    image: _image,
                    styled: _styled,
                    generation: generation,
                    onPressed: () => _activate(generation),
                  )
                : _RetainedAvatar(
                    key: const ValueKey('decorative-leading'),
                    image: _image,
                    generation: generation,
                  ),
            actions: [
              if (!_removed)
                _AvatarAction(
                  key: const ValueKey('profile-action'),
                  name: 'Open profile $generation',
                  enabled: _enabled,
                  selected: _selected,
                  image: _image,
                  styled: _styled,
                  generation: generation,
                  onPressed: () => _activate(generation),
                ),
              if (_overflow)
                for (var index = 0; index < 8; index++)
                  _AvatarAction(
                    key: ValueKey('extra-$index'),
                    name: 'Person $index generation $generation',
                    enabled: _enabled,
                    selected: _selected,
                    image: false,
                    styled: _styled,
                    generation: generation,
                    onPressed: () => _activate(generation),
                  ),
            ],
            search: AppBarSearch(
              controller: _search,
              entry: AppBarSearchEntry.icon,
              hintText: 'Find people',
              results: _AvatarSearchResults(controller: _search),
            ),
          ),
          body: SafeArea(
            child: ListView(
              children: [
                Text('Activations $_count · generation $generation'),
                TextButton(
                  onPressed: () => _change(() => _generation++),
                  child: const Text('Update content and callback'),
                ),
                TextButton(
                  onPressed: () =>
                      _change(() => _actionLeading = !_actionLeading),
                  child: const Text('Toggle actionable leading'),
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
                  onPressed: () => _change(() => _overflow = !_overflow),
                  child: const Text('Toggle overflow'),
                ),
                TextButton(
                  onPressed: () => _change(() => _longName = !_longName),
                  child: const Text('Toggle long name'),
                ),
                TextButton(
                  onPressed: () => _change(() => _image = !_image),
                  child: const Text('Toggle image'),
                ),
                TextButton(
                  onPressed: () => _change(() => _removed = !_removed),
                  child: const Text('Remove or restore avatars'),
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
                  onPressed: () => _change(() => _dark = !_dark),
                  child: const Text('Toggle dark'),
                ),
                TextButton(
                  onPressed: () => _change(() => _largeText = !_largeText),
                  child: const Text('Toggle larger text'),
                ),
                TextButton(
                  onPressed: () =>
                      _change(() => _ordinaryTitle = !_ordinaryTitle),
                  child: const Text('Toggle ordinary title'),
                ),
                TextButton(
                  onPressed: () => _change(() => _largeBar = !_largeBar),
                  child: const Text('Toggle large ordinary bar'),
                ),
                TextButton(
                  onPressed: () => _change(() => _styled = !_styled),
                  child: const Text('Toggle native styling'),
                ),
                TextButton(
                  onPressed: _armOverflowChanges,
                  child: const Text('Arm overflow changes'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AvatarAction extends StatelessWidget {
  const _AvatarAction({
    super.key,
    required this.name,
    required this.enabled,
    required this.selected,
    required this.image,
    required this.styled,
    required this.generation,
    required this.onPressed,
  });

  final String name;
  final bool enabled, selected, image, styled;
  final int generation;
  final void Function() onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.filled(
      tooltip: name,
      onPressed: enabled ? onPressed : null,
      isSelected: selected,
      style: styled
          ? IconButton.styleFrom(backgroundColor: const Color(0xFF2E7D32))
          : null,

      icon: Platform.isIOS
          ? const Icon.adaptive(
              material: Icons.person,
              sfSymbol: SFSymbols.person,
            )
          : _RetainedAvatar(
              key: const ValueKey('avatar'),
              image: image,
              generation: generation,
            ),
    );
  }
}

class _RetainedAvatar extends StatefulWidget {
  const _RetainedAvatar({
    super.key,
    required this.image,
    required this.generation,
  });

  final bool image;
  final int generation;

  @override
  State<_RetainedAvatar> createState() => _RetainedAvatarState();
}

class _RetainedAvatarState extends State<_RetainedAvatar> {
  static int _next = 0;
  late final int identity;

  @override
  void initState() {
    super.initState();
    identity = ++_next;
    print('AVATAR mount=$identity');
  }

  @override
  void didUpdateWidget(covariant _RetainedAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    print('AVATAR update=$identity generation=${widget.generation}');
  }

  @override
  void dispose() {
    print('AVATAR dispose=$identity');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 32,
    height: 32,
    child: widget.image
        ? const _ImageAvatar()
        : _InitialsAvatar(initials: widget.generation.isEven ? 'AB' : 'CD'),
  );
}

class _InitialsAvatar extends StatelessWidget {
  const _InitialsAvatar({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 32,
    height: 32,
    child: ClipOval(
      child: DecoratedBox(
        decoration: const BoxDecoration(color: Color(0xFF00695C)),
        child: Center(
          child: Text(
            initials,
            semanticsLabel: '',
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ),
      ),
    ),
  );
}

class _ImageAvatar extends StatelessWidget {
  const _ImageAvatar();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 32,
    height: 32,
    child: ClipOval(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color(0xFF00695C),
          image: DecorationImage(
            image: AssetImage('assets/running 5.jpg'),
            fit: BoxFit.cover,
          ),
        ),
      ),
    ),
  );
}

class _AvatarHeading extends StatelessWidget {
  const _AvatarHeading({required this.longName, required this.generation});

  final bool longName;
  final int generation;

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.of(context).textScaleFactor > 1;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _InitialsAvatar(
          initials: largeText
              ? (generation.isEven ? 'A' : 'C')
              : (generation.isEven ? 'AB' : 'CD'),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                longName
                    ? 'Alexandra Beatrice a deliberately long profile name'
                    : largeText
                    ? 'Alex'
                    : 'Alex Brown',
                style: const TextStyle(fontSize: 16),
              ),
              if (!largeText)
                const Text('Available', style: TextStyle(fontSize: 11)),
            ],
          ),
        ),
      ],
    );
  }
}

class _AvatarSearchResults extends StatelessWidget {
  const _AvatarSearchResults({required this.controller});

  final AppBarSearchController controller;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Search people'),
        TextButton(
          onPressed: controller.close,
          child: const Text('Close search'),
        ),
      ],
    ),
  );
}
