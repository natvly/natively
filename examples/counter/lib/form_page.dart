import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively/natively.dart';

class FormPage extends StatelessWidget {
  const FormPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Form'),
        titleSize: .large,

        actions: [
          IconButton(
            icon: const Icon.adaptive(
              sfSymbol: SFSymbols.squareAndArrowDown,
              material: Icons.download_outlined,
            ),
            onPressed: () {},
          ),
        ],
      ),

      body: AutofillGroup(
        child: Form(
          child: ListView(
            keyboardDismissBehavior: .interactive,

            padding: const .only(left: 20, right: 20),

            children: [
              const Text(
                'You can use the arrow keys to navigate between the fields, but you can also drag the keyboard out of the way to see the fields you need to fill in.',
                style: TextStyle(color: Color(0xFF9E9E9E)),
              ),

              const SizedBox(height: 20),

              TextFormField(
                autofillHints: const [AutofillHints.email],
                keyboardType: .emailAddress,
                textInputAction: .next,
                autofocus: true,

                decoration: const InputDecoration(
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
                autofillHints: const [AutofillHints.email],
                keyboardType: .emailAddress,
                textInputAction: .next,

                decoration: const InputDecoration(
                  fillColor: Color(0x1F607D8B),
                  filled: true,

                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0x96607D8B)),
                    borderRadius: .all(.circular(10)),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              TextFormField(
                autofillHints: const [AutofillHints.email],
                keyboardType: .emailAddress,
                textInputAction: .next,

                decoration: const InputDecoration(
                  fillColor: Color(0x1F607D8B),
                  filled: true,

                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0x96607D8B)),
                    borderRadius: .all(.circular(10)),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              TextFormField(
                autofillHints: const [AutofillHints.email],
                keyboardType: .emailAddress,
                textInputAction: .next,

                decoration: const InputDecoration(
                  fillColor: Color(0x1F607D8B),
                  filled: true,

                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0x96607D8B)),
                    borderRadius: .all(.circular(10)),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              TextFormField(
                autofillHints: const [AutofillHints.email],
                keyboardType: .emailAddress,
                textInputAction: .next,

                decoration: const InputDecoration(
                  fillColor: Color(0x1F607D8B),
                  filled: true,

                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0x96607D8B)),
                    borderRadius: .all(.circular(10)),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              TextFormField(
                autofillHints: const [AutofillHints.email],
                keyboardType: .emailAddress,
                textInputAction: .next,

                decoration: const InputDecoration(
                  fillColor: Color(0x1F607D8B),
                  filled: true,

                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0x96607D8B)),
                    borderRadius: .all(.circular(10)),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              TextFormField(
                autofillHints: const [AutofillHints.email],
                keyboardType: .emailAddress,
                textInputAction: .next,

                decoration: const InputDecoration(
                  fillColor: Color(0x1F607D8B),
                  filled: true,

                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0x96607D8B)),
                    borderRadius: .all(.circular(10)),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              TextFormField(
                autofillHints: const [AutofillHints.email],
                keyboardType: .emailAddress,
                textInputAction: .next,

                decoration: const InputDecoration(
                  fillColor: Color(0x1F607D8B),
                  filled: true,

                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0x96607D8B)),
                    borderRadius: .all(.circular(10)),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              TextFormField(
                autofillHints: const [AutofillHints.email],
                keyboardType: .emailAddress,
                textInputAction: .next,

                decoration: const InputDecoration(
                  fillColor: Color(0x1F607D8B),
                  filled: true,

                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0x96607D8B)),
                    borderRadius: .all(.circular(10)),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              TextFormField(
                autofillHints: const [AutofillHints.email],
                keyboardType: .emailAddress,
                textInputAction: .next,

                decoration: const InputDecoration(
                  fillColor: Color(0x1F607D8B),
                  filled: true,

                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0x96607D8B)),
                    borderRadius: .all(.circular(10)),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              TextFormField(
                autofillHints: const [AutofillHints.email],
                keyboardType: .emailAddress,
                textInputAction: .next,

                decoration: const InputDecoration(
                  fillColor: Color(0x1F607D8B),
                  filled: true,

                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0x96607D8B)),
                    borderRadius: .all(.circular(10)),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              TextFormField(
                autofillHints: const [AutofillHints.email],
                keyboardType: .emailAddress,
                textInputAction: .next,

                decoration: const InputDecoration(
                  fillColor: Color(0x1F607D8B),
                  filled: true,

                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0x96607D8B)),
                    borderRadius: .all(.circular(10)),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              TextFormField(
                autofillHints: const [AutofillHints.email],
                keyboardType: .emailAddress,
                textInputAction: .next,

                decoration: const InputDecoration(
                  fillColor: Color(0x1F607D8B),
                  filled: true,

                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0x96607D8B)),
                    borderRadius: .all(.circular(10)),
                  ),
                ),
              ),

              const SizedBox(height: 20),

              TextFormField(
                autofillHints: const [AutofillHints.email],
                keyboardType: .emailAddress,
                textInputAction: .next,

                decoration: const InputDecoration(
                  fillColor: Color(0x1F607D8B),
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

              TextButton(
                child: const Text('Submit'),
                onPressed: () => print('Pressed'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
