import 'package:natively/natively.dart';

class Images extends StatelessWidget {
  const Images({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: .min,
        spacing: 10,
        children: [
          Container(
            width: 250,
            height: 120,
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage('assets/sitting.jpg'),
                fit: .cover,
              ),

              borderRadius: .all(.circular(16)),
              color: Colors.red,
            ),
          ),

          Container(
            width: 250,
            height: 120,
            decoration: BoxDecoration(
              border: .all(color: Colors.green, width: 5),
              image: const DecorationImage(
                image: NetworkImage(
                  'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcRXCfVzG1K2Ee42JTm0o0yAmbpLfnCKrxhWPHrK6DfO3Q&s',
                ),
                fit: .cover,
              ),

              borderRadius: const .all(.circular(16)),
              color: Colors.red,
            ),
          ),
        ],
      ),
    );
  }
}
