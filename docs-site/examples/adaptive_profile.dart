import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: AdaptiveProfilePage()));
}

class AdaptiveProfilePage extends StatelessWidget {
  const AdaptiveProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 600;

    return Scaffold(
      appBar: const AppBar(title: Text('Profile')),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.fromSTEB(24, 20, 24, 20),

          child: Align(
            alignment: AlignmentDirectional.topStart,

            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 740),

              child: wide
                  ? const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 20,

                      children: [
                        Expanded(
                          child: ProfileSection('About', 'Maya designs maps.'),
                        ),

                        Expanded(
                          child: ProfileSection(
                            'Interests',
                            'Hiking and transit.',
                          ),
                        ),
                      ],
                    )
                  : const Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 16,

                      children: [
                        ProfileSection('About', 'Maya designs maps.'),

                        ProfileSection('Interests', 'Hiking and transit.'),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class ProfileSection extends StatelessWidget {
  const ProfileSection(this.title, this.description, {super.key});

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors?.surfaceContainer,
        border: Border.all(
          color: colors?.outlineVariant ?? const Color(0xff7a8396),
        ),
        borderRadius: const BorderRadius.all(Radius.circular(12)),
      ),

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,

          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),

            Text(description),
          ],
        ),
      ),
    );
  }
}
