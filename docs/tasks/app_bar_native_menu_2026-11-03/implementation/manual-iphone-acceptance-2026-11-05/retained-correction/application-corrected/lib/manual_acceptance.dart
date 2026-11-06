import 'dart:io';
import 'dart:async';

import 'package:natively/natively.dart';
import 'package:natively_widgets/natively_widgets.dart';

void trace(String value) {
  File('${Directory.systemTemp.path}/navigation-intent.log').writeAsStringSync(
    '${DateTime.now().microsecondsSinceEpoch / 1000000} $value\n',
    mode: FileMode.append,
  );
}

bool overlapMode = true;
int nextState = 0;
MenuController? retiredController;
final observedControllers = <String, MenuController>{};

void main() {
  runZonedGuarded(_start, (error, stack) {
    trace('DIAGNOSTIC ERROR $error\n$stack');
    Zone.root.handleUncaughtError(error, stack);
  });
}

void _start() => runApp(
  NativeApp.router(
    router: Router(
      defaultLocation: '/',
      routes: [
        NativeRoute(
          path: '/',
          builder: (context, state) => const NavigationPage(name: 'A'),
        ),
      ],
    ),
  ),
);

class NavigationPage extends StatefulWidget {
  const NavigationPage({required this.name, super.key});

  final String name;

  @override
  State<NavigationPage> createState() => _NavigationPageState();
}

class _NavigationPageState extends State<NavigationPage> {
  final identity = ++nextState;
  final scroll = ScrollController();
  final leadingMenu = MenuController();
  final avatarMenu = MenuController();
  final bodyMenu = MenuController();
  final bodyAvatarMenu = MenuController();
  final search = AppBarSearchController();
  int generation = 0;
  int selections = 0;
  bool checked = false;
  bool enabled = true;
  bool openingPush = false;
  bool openingPop = false;
  bool rtl = false;
  bool showAnchors = false;
  bool swappedSlots = false;

  String get name => widget.name;
  String get next => name == 'A'
      ? 'B'
      : name == 'B'
      ? 'C'
      : 'D';

  void push(String target) {
    trace('intent push $name->$target state=$identity generation=$generation');
    Navigator.push(
      context,
      NativePageRoute<void>(
        settings: RouteSettings(name: target),
        builder: (context) => NavigationPage(name: target),
      ),
    ).then(
      (_) => trace('result $name<-$target state=$identity'),
      onError: (Object error) => trace('error $error'),
    );
  }

  void selected(String source, int callbackGeneration) {
    trace(
      'selected $name $source generation=$generation callbackGeneration=$callbackGeneration count=${selections + 1}',
    );
    setState(() => selections++);
  }

  void observe(String source, bool open) {
    trace(
      'observation $name $source open=$open state=$identity leading=${leadingMenu.isOpen} avatar=${avatarMenu.isOpen} body=${bodyMenu.isOpen} bodyAvatar=${bodyAvatarMenu.isOpen}',
    );
    trace(
      'all controllers ${observedControllers.entries.map((entry) => '${entry.key}=${entry.value.isOpen}').join(', ')}',
    );
    if (open && openingPop) {
      openingPop = false;
      trace('intent pop $name');
      Navigator.pop(context);
    }
    if (open && openingPush) {
      openingPush = false;
      push(next);
    }
  }

  @override
  void initState() {
    super.initState();
    observedControllers.addAll({
      '$name leading': leadingMenu,
      '$name avatar': avatarMenu,
      '$name body': bodyMenu,
      '$name bodyAvatar': bodyAvatarMenu,
    });
    trace('mount $name state=$identity');
  }

  @override
  void dispose() {
    trace('dispose $name state=$identity');
    observedControllers.removeWhere((key, _) => key.startsWith('$name '));
    retiredController = bodyMenu;
    scroll.dispose();
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final callbackGeneration = generation;
    trace(
      'fixture build $name state=$identity swapped=$swappedSlots enabled=$enabled generation=$generation',
    );

    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Page $name'),
          subtitle: Text(
            'State $identity generation $generation selections $selections',
          ),
          leading: name == 'A'
              ? _MenuTrigger(
                  name: '$name leading ${swappedSlots ? "avatar" : "icon"}',
                  avatar: swappedSlots,
                  controller: leadingMenu,
                  enabled: enabled,
                  checked: checked,
                  onChanged: (value) {
                    trace(
                      'checked $name value=$value generation=$generation callbackGeneration=$callbackGeneration',
                    );
                    setState(() => checked = value ?? false);
                  },
                  onSelected: () => selected('leading', callbackGeneration),
                  onNavigate: () => push(next),
                  onOpen: () => observe('leading', true),
                  onClose: () => observe('leading', false),
                )
              : null,
          search: AppBarSearch(
            controller: search,
            entry: AppBarSearchEntry.icon,
            hintText: 'Search $name',
            resultsBuilder: (context, query) =>
                Center(child: Text('Results $name $query')),
          ),
          actions: [
            IconButton(
              onPressed: () => push(next),
              tooltip: 'Push $next',
              icon: const Icon.adaptive(
                sfSymbol: SFSymbols.plus,
                material: Icons.add,
              ),
            ),
            _MenuTrigger(
              name: '$name action ${swappedSlots ? "icon" : "avatar"}',
              controller: avatarMenu,
              enabled: enabled,
              avatar: !swappedSlots,
              checked: checked,
              onChanged: (value) {
                trace(
                  'checked $name value=$value generation=$generation callbackGeneration=$callbackGeneration',
                );
                setState(() => checked = value ?? false);
              },
              onSelected: () => selected('action', callbackGeneration),
              onNavigate: () => push(next),
              onOpen: () => observe('avatar', true),
              onClose: () => observe('avatar', false),
            ),
          ],
        ),
        body: ListView(
          controller: scroll,
          children: [
            if (overlapMode) ...[
              TextButton(
                onPressed: () {
                  openingPush = name == 'A';
                  openingPop = name != 'A';
                  trace('arm overlap $name push=$openingPush pop=$openingPop');
                },
                child: Text(
                  name == 'A' ? 'Arm opening push' : 'Arm opening return',
                ),
              ),
              SizedBox(
                height: 48,
                child: Row(
                  children: [
                    for (final avatar in [false, true])
                      SizedBox(
                        width: 96,
                        height: 48,
                        child: _MenuTrigger(
                          name: '$name top body ${avatar ? "avatar" : "icon"}',
                          controller: avatar ? bodyAvatarMenu : bodyMenu,
                          enabled: enabled,
                          checked: checked,
                          avatar: avatar,
                          onChanged: (value) =>
                              setState(() => checked = value ?? false),
                          onSelected: () => selected(
                            'top body ${avatar ? "avatar" : "icon"}',
                            callbackGeneration,
                          ),
                          onNavigate: () => push(next),
                          onOpen: () => observe(
                            'top body ${avatar ? "avatar" : "icon"}',
                            true,
                          ),
                          onClose: () => observe(
                            'top body ${avatar ? "avatar" : "icon"}',
                            false,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (showAnchors && !overlapMode)
              const _PositionAnchors(name: 'Top'),
            TextButton(
              onPressed: () => setState(() => swappedSlots = !swappedSlots),
              child: const Text('Swap AppBar icon and avatar'),
            ),
            TextButton(
              onPressed: () => setState(() => rtl = !rtl),
              child: const Text('Toggle direction'),
            ),
            TextButton(
              onPressed: () => setState(() => showAnchors = !showAnchors),
              child: const Text('Remove anchors'),
            ),
            Text(
              'Status $name state $identity generation $generation selections $selections',
            ),
            TextButton(
              onPressed: () => push(next),
              child: Text('Body push $next'),
            ),
            TextButton(
              onPressed: () {
                push(next);
                push('${next}2');
              },
              child: const Text('Push twice'),
            ),
            TextButton(
              onPressed: () => setState(() => generation++),
              child: const Text('Replace callbacks'),
            ),
            TextButton(
              onPressed: () => setState(() => enabled = !enabled),
              child: const Text('Toggle enabled'),
            ),
            TextButton(
              onPressed: () {
                openingPush = true;
                trace('arm opening push $name');
              },
              child: Text(
                overlapMode ? 'Unused ordinary arm' : 'Arm opening push',
              ),
            ),
            TextButton(
              onPressed: () => trace(
                'retention $name state=$identity generation=$generation offset=${scroll.offset}',
              ),
              child: const Text('Inspect retained'),
            ),
            TextButton(
              onPressed: () {
                try {
                  retiredController?.open();
                  trace('stale unexpected open');
                } on StateError {
                  trace('stale detached rejected');
                }
              },
              child: const Text('Probe retired controller'),
            ),
            if (!overlapMode)
              _MenuTrigger(
                name: '$name body',
                controller: bodyMenu,
                enabled: enabled,
                checked: checked,
                onChanged: (value) {
                  trace(
                    'checked $name value=$value generation=$generation callbackGeneration=$callbackGeneration',
                  );
                  setState(() => checked = value ?? false);
                },
                onSelected: () => selected('body', callbackGeneration),
                onNavigate: () {
                  bodyMenu.close();
                  push(next);
                },
                onOpen: () => observe('body', true),
                onClose: () => observe('body', false),
              ),
            if (showAnchors)
              const SizedBox(
                height: 64,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      SizedBox(width: 200),
                      SizedBox(
                        width: 300,
                        child: _PositionAnchors(name: 'Horizontal'),
                      ),
                      SizedBox(width: 200),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 400),
            if (showAnchors) const _PositionAnchors(name: 'Lower'),
            for (var index = 0; index < 60; index++)
              SizedBox(height: 60, child: Text('Scroll $name row $index')),
          ],
        ),
      ),
    );
  }
}

class _MenuTrigger extends StatelessWidget {
  const _MenuTrigger({
    required this.name,
    required this.controller,
    required this.enabled,
    required this.checked,
    required this.onChanged,
    required this.onSelected,
    required this.onNavigate,
    required this.onOpen,
    required this.onClose,
    this.avatar = false,
  });

  final String name;
  final MenuController controller;
  final bool enabled;
  final bool checked;
  final void Function(bool?) onChanged;
  final VoidCallback onSelected;
  final VoidCallback onNavigate;
  final VoidCallback onOpen;
  final VoidCallback onClose;
  final bool avatar;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    controller: controller,
    onOpen: onOpen,
    onClose: onClose,
    menuChildren: [
      MenuItemButton(onPressed: onSelected, child: Text('$name select')),
      MenuItemButton(onPressed: onNavigate, child: Text('$name navigate')),
      CheckboxMenuButton(
        value: checked,
        onChanged: onChanged,
        child: Text('$name checked'),
      ),
      const MenuItemButton(onPressed: null, child: Text('Disabled export')),
      SubmenuButton(
        menuChildren: [
          MenuItemButton(
            onPressed: onNavigate,
            child: Text('$name nested navigate'),
          ),
          MenuItemButton(
            onPressed: onSelected,
            child: Text('$name nested select'),
          ),
        ],
        child: Text('$name More'),
      ),
    ],
    builder: (context, menu, child) => IconButton.filledTonal(
      tooltip: name,
      onPressed: enabled
          ? () {
              trace('callback $name open');
              menu.open();
            }
          : null,
      icon: avatar
          ? const _Avatar()
          : const Icon.adaptive(
              sfSymbol: SFSymbols.ellipsis,
              material: Icons.more_horiz,
            ),
    ),
  );
}

class _Avatar extends StatefulWidget {
  const _Avatar();

  @override
  State<_Avatar> createState() => _AvatarState();
}

class _AvatarState extends State<_Avatar> {
  final identity = ++nextState;

  @override
  Widget build(BuildContext context) => ClipOval(
    child: Container(
      width: 32,
      height: 32,
      color: const Color(0xff2155aa),
      child: Center(
        child: Text(
          'V$identity',
          style: const TextStyle(color: Colors.white, fontSize: 11),
        ),
      ),
    ),
  );
}

class _PositionAnchors extends StatefulWidget {
  const _PositionAnchors({required this.name});
  final String name;

  @override
  State<_PositionAnchors> createState() => _PositionAnchorsState();
}

class _PositionAnchorsState extends State<_PositionAnchors> {
  final icon = MenuController();
  final text = MenuController();
  final avatar = MenuController();
  int selected = 0;
  bool checked = false;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      for (final entry in [(icon, 'icon'), (text, 'text'), (avatar, 'avatar')])
        SizedBox(
          width: entry.$2 == 'text' ? 104 : 48,
          height: 48,
          child: _PositionTrigger(
            controller: entry.$1,
            label: '${widget.name} ${entry.$2}',
            kind: entry.$2,
            checked: checked,
            onChanged: (value) => setState(() => checked = value ?? false),
            onSelected: () {
              selected++;
              trace(
                'position selected ${widget.name} ${entry.$2} count=$selected',
              );
            },
          ),
        ),
    ],
  );
}

class _PositionTrigger extends StatelessWidget {
  const _PositionTrigger({
    required this.controller,
    required this.label,
    required this.kind,
    required this.checked,
    required this.onChanged,
    required this.onSelected,
  });
  final MenuController controller;
  final String label;
  final String kind;
  final bool checked;
  final void Function(bool?) onChanged;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    controller: controller,
    onOpen: () => trace('position open $label'),
    onClose: () => trace('position close $label'),
    menuChildren: [
      MenuItemButton(onPressed: onSelected, child: Text('$label select')),
      CheckboxMenuButton(
        value: checked,
        onChanged: onChanged,
        child: const Text('Checked action'),
      ),
      const MenuItemButton(onPressed: null, child: Text('Disabled export')),
      SubmenuButton(
        menuChildren: [
          MenuItemButton(
            onPressed: onSelected,
            child: Text('$label nested select'),
          ),
        ],
        child: const Text('More'),
      ),
    ],
    builder: (context, menu, child) => kind == 'text'
        ? TextButton(
            onPressed: () {
              trace('position callback $label');
              menu.open();
            },
            child: Text(label),
          )
        : IconButton(
            tooltip: label,
            onPressed: () {
              trace('position callback $label');
              menu.open();
            },
            icon: kind == 'avatar'
                ? const _Avatar()
                : const Icon.adaptive(
                    sfSymbol: SFSymbols.ellipsis,
                    material: Icons.more_vert,
                  ),
          ),
  );
}
