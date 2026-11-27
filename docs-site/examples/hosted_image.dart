import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: ProjectMark()));
}

class ProjectMark extends StatefulWidget {
  const ProjectMark({super.key});

  @override
  State<ProjectMark> createState() => _ProjectMarkState();
}

class _ProjectMarkState extends State<ProjectMark> {
  bool _pinned = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_pinned ? 'Project pinned' : 'Project')),

      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 64, maxHeight: 64),

          child: IconButton(
            tooltip: _pinned ? 'Unpin project' : 'Pin project',
            onPressed: () => setState(() => _pinned = !_pinned),

            icon: Image.asset(
              'assets/sample.png',
              width: 24,
              height: 24,
              excludeFromSemantics: true,
              errorBuilder: (context, error, stack) {
                return const Icon.adaptive(
                  material: Icons.push_pin,
                  sfSymbol: SFSymbols.pin,
                  size: 24,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
