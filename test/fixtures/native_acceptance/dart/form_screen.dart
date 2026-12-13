import 'package:natively/natively.dart';
import 'package:natively_widgets/natively_widgets.dart';

class FormScreen extends StatefulWidget {
  const FormScreen({super.key});

  @override
  State<FormScreen> createState() => _FormScreenState();
}

class _FormScreenState extends State<FormScreen> {
  int _editorLines = 5;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,

      child: AutofillGroup(
        child: Form(
          child: ListView(
            keyboardDismissBehavior: .onDrag,

            padding: const EdgeInsets.all(20).copyWith(
              top: MediaQuery.viewPaddingOf(context).top + 20,
              bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
            ),
            children: [
              const Text(
                'Form',
                style: TextStyle(fontSize: 30, fontWeight: .bold),
              ),

              const SizedBox(height: 10),

              const Text(
                'You can use the arrow keys to navigate between the fields, but you can also drag the keyboard out of the way to see the fields you need to fill in.',
                style: TextStyle(color: Color(0xFF9E9E9E)),
              ),

              const SizedBox(height: 20),

              TextFormField(
                autofillHints: [AutofillHints.email],
                keyboardType: .emailAddress,
                textInputAction: .next,
                autofocus: true,

                decoration: const InputDecoration(
                  // contentPadding: .symmetric(horizontal: 20),
                  fillColor: Color(0x1F607D8B),
                  hintText: 'Email',
                  filled: true,

                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0x96607D8B)),
                    borderRadius: .all(.circular(10)),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              TextFormField(
                autofillHints: [AutofillHints.password],
                keyboardType: .visiblePassword,
                textInputAction: .done,
                obscureText: true,

                decoration: const InputDecoration(
                  fillColor: Color(0x1F607D8B),
                  hintText: 'Password',
                  filled: true,

                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0x96607D8B)),
                    borderRadius: .all(.circular(10)),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              const Text('Fixed five-line viewport / type transition'),
              TextField(
                // minLines: ,
                maxLines: _editorLines,

                // textInputAction: .newline,
                decoration: const InputDecoration(
                  hintText: 'Paste a large paragraph here',
                  fillColor: Color(0x1F607D8B),
                  filled: true,

                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0x96607D8B)),
                    borderRadius: .all(.circular(10)),
                  ),
                ),
              ),

              SizedBox(
                height: 50,
                child: TextButton(
                  child: Text(
                    'Switch editor: $_editorLines → ${_editorLines == 5 ? 1 : 5}',
                  ),
                  onPressed: () => setState(() {
                    _editorLines = _editorLines == 5 ? 1 : 5;
                  }),
                ),
              ),
              const SizedBox(height: 20),
              const Text('Grow from one to five lines'),
              const TextField(
                minLines: 1,
                maxLines: 5,
                decoration: InputDecoration(
                  hintText: 'Enter seven lines',
                  fillColor: Color(0x1F607D8B),
                  contentPadding: .all(12),

                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0x96607D8B)),
                    borderRadius: .all(.circular(10)),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text('Two-line minimum with independent hint style'),
              TextFormField(
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(
                  hintText: 'Enter your message',
                  hintStyle: TextStyle(color: Color(0xFF607D8B), fontSize: 18),
                  fillColor: Color(0x1F607D8B),
                  contentPadding: .all(12),

                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0x96607D8B)),
                    borderRadius: .all(.circular(10)),
                  ),
                ),
              ),

              const SizedBox(height: 30),

              SizedBox(
                height: 50,
                child: TextButton(
                  child: const Text('Submit'),
                  onPressed: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
