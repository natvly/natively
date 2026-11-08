import 'package:natively/natively.dart';

class LocalDetails extends StatelessWidget {
  const LocalDetails();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: AppBar(title: Text('Local chat details')),

      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(20),

          child: Text(
            'Robin Oak is fictional. Calls, attachments and networking are unavailable. '
            'Go back to inspect retained conversation, draft and scroll state. '
            'Leaving the chat for the lab home disposes this in-memory conversation.',
          ),
        ),
      ),
    );
  }
}
