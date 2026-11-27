import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: ContactPage()));
}

class ContactPage extends StatefulWidget {
  const ContactPage({super.key});

  @override
  State<ContactPage> createState() => _ContactPageState();
}

class _ContactPageState extends State<ContactPage> {
  bool _showDetails = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Contacts')),

      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            ContactRow(
              name: 'Maya Chen',
              subtitle: 'Design lead',
              onDetails: () => setState(() => _showDetails = !_showDetails),
            ),

            if (_showDetails)
              const Padding(
                padding: EdgeInsetsDirectional.only(start: 16, end: 16),

                child: Text('maya@example.com'),
              ),
          ],
        ),
      ),
    );
  }
}

class ContactRow extends StatelessWidget {
  const ContactRow({
    super.key,
    required this.name,
    required this.subtitle,
    required this.onDetails,
  });

  final String name;
  final String subtitle;
  final void Function() onDetails;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),

      // docs:begin finished
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: 12,

        children: [
          const ContactAvatar(),

          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,

              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),

                Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),

          IconButton(
            tooltip: 'Contact details',
            onPressed: onDetails,

            icon: const Icon.adaptive(
              material: Icons.more_horiz,
              sfSymbol: SFSymbols.ellipsis,
            ),
          ),
        ],
      ),
      // docs:end finished
    );
  }
}

class ContactAvatar extends StatelessWidget {
  const ContactAvatar({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: const BoxDecoration(
        color: Color(0xffe4eeff),
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),

      child: const Center(
        child: Text(
          'MC',
          style: TextStyle(
            color: Color(0xff193767),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
