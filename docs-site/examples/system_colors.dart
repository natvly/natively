import 'package:natively/natively.dart';

void main() {
  const seed = Color(0xff176b57);

  runApp(
    NativeApp(
      themeMode: ThemeMode.system,
      theme: ThemeData(
        brightness: Brightness.light,
        useSystemColors: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        useSystemColors: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ),
      ),

      home: const SystemColorsPage(),
    ),
  );
}

class SystemColorsPage extends StatelessWidget {
  const SystemColorsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: scheme?.surface,

      appBar: const AppBar(title: Text('Appearance')),

      body: Center(
        child: Text(
          'System palette preview',
          style: TextStyle(color: scheme?.onSurface),
        ),
      ),
    );
  }
}
