import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: LibraryHeaderPage()));
}

class LibraryHeaderPage extends StatelessWidget {
  const LibraryHeaderPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(
        titleSize: AppBarTitleSize.large,
        ios: IOSAppBarStyle(
          largeTitleDisplayMode: IOSLargeTitleDisplayMode.always,
        ),
        android: AndroidAppBarStyle(
          collapsingSize: AndroidCollapsingSize.large,
          expandedTitleAlignment: AndroidAppBarTitleAlignment.start,
        ),

        title: Text('Library'),
      ),

      body: ListView.builder(
        itemCount: 45,
        itemBuilder: (context, index) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),

            child: Text('Book ${index + 1}'),
          );
        },
      ),
    );
  }
}
