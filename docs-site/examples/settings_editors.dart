import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: SettingsEditors()));
}

class SettingsEditors extends StatelessWidget {
  const SettingsEditors({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: AppBar(title: Text('Account editors')),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(20),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,

            children: [
              Text('Access code'),

              TextField(
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  hintText: 'Enter a demo code',
                  border: OutlineInputBorder(),
                ),
              ),

              Text('Notes'),

              TextField(
                minLines: 2,
                maxLines: 4,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: 'Add a note',
                  border: UnderlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
