import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: EditProfilePage()));
}

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _emailFocus = FocusNode();

  String _status = '';

  void _save() {
    final name = _name.text.trim();
    final email = _email.text.trim();
    final status = switch ((name.isEmpty, !email.contains('@'))) {
      (true, _) => 'Enter a display name.',
      (_, true) => 'Enter an email address with an @ sign.',
      _ => 'Saved profile for $name.',
    };

    setState(() => _status = status);
    if (name.isNotEmpty && !email.contains('@')) _emailFocus.requestFocus();
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _emailFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Edit profile')),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,

            children: [
              const Text('Display name'),

              TextField(
                controller: _name,
                decoration: const InputDecoration(hintText: 'Display name'),
                textInputAction: TextInputAction.next,
              ),

              const Text('Email'),

              TextField(
                controller: _email,
                focusNode: _emailFocus,
                decoration: const InputDecoration(hintText: 'Email address'),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
              ),

              TextButton(onPressed: _save, child: const Text('Save profile')),

              if (_status.isNotEmpty) Text(_status),
            ],
          ),
        ),
      ),
    );
  }
}
