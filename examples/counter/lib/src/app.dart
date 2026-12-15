import 'package:natively/natively.dart';

import 'screens/home_screen.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return const NativeApp(home: HomeScreen());
  }
}
