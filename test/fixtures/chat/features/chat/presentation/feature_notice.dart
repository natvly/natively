import 'package:natively/natively.dart';

class FeatureNotice extends StatelessWidget {
  const FeatureNotice({super.key, required this.feature});

  final String feature;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(feature)),

      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),

          child: Text(
            '$feature are unavailable in this example. '
            'This fictional conversation stays in memory; no device media, '
            'recording, calls or uploads are accessed.',
            style: const TextStyle(fontSize: 18),
          ),
        ),
      ),
    );
  }
}
