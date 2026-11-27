import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: PreferencesPage()));
}

enum PreferenceAspect { density, details }

class ViewPreferences extends InheritedModel<PreferenceAspect> {
  const ViewPreferences({
    super.key,
    required this.compact,
    required this.details,
    required super.child,
  });

  final bool compact;
  final bool details;

  static ViewPreferences of(BuildContext context, PreferenceAspect aspect) {
    return InheritedModel.inheritFrom<ViewPreferences>(
      context,
      aspect: aspect,
    )!;
  }

  @override
  bool updateShouldNotify(ViewPreferences oldWidget) =>
      compact != oldWidget.compact || details != oldWidget.details;

  @override
  bool updateShouldNotifyDependent(
    ViewPreferences oldWidget,
    Set<PreferenceAspect> dependencies,
  ) {
    return (dependencies.contains(PreferenceAspect.density) &&
            compact != oldWidget.compact) ||
        (dependencies.contains(PreferenceAspect.details) &&
            details != oldWidget.details);
  }
}

class PreferencesPage extends StatefulWidget {
  const PreferencesPage({super.key});

  @override
  State<PreferencesPage> createState() => _PreferencesPageState();
}

class _PreferencesPageState extends State<PreferencesPage> {
  bool _compact = false;
  bool _details = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('View preferences')),

      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,

          children: [
            TextButton(
              onPressed: () => setState(() => _compact = !_compact),
              child: const Text('Change density'),
            ),

            TextButton(
              onPressed: () => setState(() => _details = !_details),
              child: const Text('Toggle details'),
            ),

            ViewPreferences(
              compact: _compact,
              details: _details,

              child: const Column(
                spacing: 8,

                children: [DensityReadout(), DetailReadout()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DensityReadout extends StatelessWidget {
  const DensityReadout({super.key});

  @override
  Widget build(BuildContext context) {
    final compact = ViewPreferences.of(
      context,
      PreferenceAspect.density,
    ).compact;
    return Text(compact ? 'Compact rows' : 'Comfortable rows');
  }
}

class DetailReadout extends StatelessWidget {
  const DetailReadout({super.key});

  @override
  Widget build(BuildContext context) {
    final details = ViewPreferences.of(
      context,
      PreferenceAspect.details,
    ).details;
    return Text(details ? 'Details are visible' : 'Details are hidden');
  }
}
