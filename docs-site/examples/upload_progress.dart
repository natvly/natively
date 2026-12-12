import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: UploadPage()));
}

class UploadPage extends StatelessWidget {
  const UploadPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: AppBar(title: Text('Upload progress')),

      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,

          children: [
            CircularProgressIndicator(
              value: 0.4,
              color: Color(0xff3680ce),
              strokeWidth: 3,
              trackGap: 2,
              androidVariant: AndroidCircularProgressVariant.wavy,
              iosStyle: IOSActivityIndicatorStyle.large,
              semanticsLabel: 'Uploading files',
              semanticsValue: '4 of 10',
            ),

            Text('4 of 10 files uploaded'),
          ],
        ),
      ),
    );
  }
}
