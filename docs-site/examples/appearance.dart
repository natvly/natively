import 'package:natively/natively.dart';

void main() {
  const seed = Color(0xff176b57);

  runApp(
    NativeApp(
      themeMode: ThemeMode.system,
      theme: ThemeData(
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ),
      ),

      home: const AppearancePage(),
    ),
  );
}

class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.colorSchemeOf(context);

    return Scaffold(
      backgroundColor: scheme?.surface,
      appBar: const AppBar(title: Text('Appearance')),

      body: Center(
        child: Text(
          'Theme preview',
          style: TextStyle(color: scheme?.onSurface),
        ),
      ),
    );
  }
}
