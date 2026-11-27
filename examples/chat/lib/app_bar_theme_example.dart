import 'package:natively/natively.dart';

void main() {
  runApp(const _AppBarThemeExample());
}

enum _Paint { stock, strong, partial, clear }

class _AppBarThemeExample extends StatefulWidget {
  const _AppBarThemeExample();

  @override
  State<_AppBarThemeExample> createState() => _AppBarThemeExampleState();
}

class _AppBarThemeExampleState extends State<_AppBarThemeExample> {
  var _paint = _Paint.stock;

  late final _router = Router(
    defaultLocation: '/',
    routes: [
      NativeRoute(
        path: '/',
        builder: (context, state) {
          return _Page(title: 'Library', expands: true, onPaint: _nextPaint);
        },
      ),

      NativeRoute(
        path: '/details',
        builder: (context, state) {
          return _Page(title: 'Details', overrides: true, onPaint: _nextPaint);
        },
      ),

      NativeRoute(
        path: '/tabs',
        builder: (context, state) {
          return _Tabs(onPaint: _nextPaint);
        },
      ),

      NativeRoute(
        path: '/preview',
        presentation: const .sheet(),
        builder: (context, state) {
          return _Page(title: 'Preview', sheet: true, onPaint: _nextPaint);
        },
      ),
    ],
  );

  void _nextPaint() {
    setState(() {
      final next = (_paint.index + 1) % _Paint.values.length;
      _paint = _Paint.values[next];
    });
  }

  ThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final component = switch (_paint) {
      _Paint.stock || _Paint.clear => const AppBarThemeData(),
      _Paint.strong => AppBarThemeData(
        backgroundColor: dark
            ? const Color(0xff482b6c)
            : const Color(0xffbde3f7),
        foregroundColor: dark
            ? const Color(0xfff3ff00)
            : const Color(0xff142b64),
        shadowColor: dark ? const Color(0xff00f060) : const Color(0xff00855a),
        elevation: 4,
        titleTextStyle: const TextStyle(fontWeight: FontWeight.w700),
        subtitleTextStyle: const TextStyle(fontSize: 14),
        centerTitle: false,
        android: const AndroidAppBarThemeData(
          startPadding: 18,
          endPadding: 12,
          expandedTitleAlignment: AndroidAppBarTitleAlignment.start,
        ),
      ),
      _Paint.partial => const AppBarThemeData(
        foregroundColor: Color(0xfff03a8d),
        titleTextStyle: TextStyle(fontWeight: FontWeight.w400),
      ),
    };

    return ThemeData(
      brightness: brightness,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff44658c),
        brightness: brightness,
      ),
      appBarTheme: component,
    );
  }

  @override
  Widget build(BuildContext context) {
    return NativeApp.router(
      router: _router,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: ThemeMode.system,
    );
  }
}

class _Page extends StatefulWidget {
  const _Page({
    required this.title,
    required this.onPaint,
    this.expands = false,
    this.overrides = false,
    this.sheet = false,
  });

  final String title;
  final void Function() onPaint;
  final bool expands;
  final bool overrides;
  final bool sheet;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  var _paintChanges = 0;
  var _marks = 0;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.brightnessOf(context) == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        titleSize: widget.expands
            ? AppBarTitleSize.large
            : AppBarTitleSize.standard,
        centerTitle: widget.overrides ? true : null,
        elevation: widget.overrides ? 0 : null,
        titleTextStyle: widget.overrides
            ? TextStyle(
                color: dark ? const Color(0xff00cfea) : const Color(0xff772842),
              )
            : null,
        ios: widget.overrides
            ? const IOSAppBarStyle(backIndicatorText: '2')
            : null,

        title: Text(widget.title),

        subtitle: const Text('Native AppBar theme'),

        actions: [
          TextButton(
            onPressed: () {
              widget.onPaint();
              setState(() => _paintChanges++);
            },

            child: Text('Palette $_paintChanges'),
          ),

          IconButton(
            onPressed: () => setState(() => _marks++),
            tooltip: 'Marks $_marks',
            icon: const Icon.adaptive(
              material: Icons.bookmark_outline,
              sfSymbol: SFSymbols.bookmark,
            ),
          ),

          if (widget.sheet)
            TextButton(
              onPressed: () => Navigator.of(context).pop(),

              child: const Text('Done'),
            ),
        ],
      ),

      body: ListView.builder(
        itemCount: widget.expands ? 40 : 5,

        itemBuilder: (context, index) {
          if (index == 0 && widget.expands) {
            return TextButton(
              onPressed: () => Navigator.pushPath(context, '/details'),

              child: const Text('Open details'),
            );
          }
          if (index == 1 && widget.title == 'Library') {
            return TextButton(
              onPressed: () => Navigator.pushPath(context, '/tabs'),

              child: const Text('Open tabs'),
            );
          }
          if (index == 0 && widget.overrides) {
            return TextButton(
              onPressed: () => Navigator.pushPath(context, '/preview'),

              child: const Text('Open preview'),
            );
          }

          return SizedBox(
            height: 54,

            child: Center(child: Text('${widget.title} row $index')),
          );
        },
      ),
    );
  }
}

class _Tabs extends StatefulWidget {
  const _Tabs({required this.onPaint});

  final void Function() onPaint;

  @override
  State<_Tabs> createState() => _TabsState();
}

class _TabsState extends State<_Tabs> {
  var _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,

        children: [
          _Page(title: 'Reading', onPaint: widget.onPaint),

          _Page(title: 'Saved', expands: true, onPaint: widget.onPaint),
        ],
      ),

      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: const [
          NavigationDestination(
            label: 'Reading',

            icon: Icon.adaptive(
              material: Icons.list,
              sfSymbol: SFSymbols.listBullet,
            ),
          ),

          NavigationDestination(
            label: 'Saved',

            icon: Icon.adaptive(
              material: Icons.bookmark,
              sfSymbol: SFSymbols.bookmark,
            ),
          ),
        ],
      ),
    );
  }
}
