import 'dart:convert';
import 'dart:io';

import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: DecorationSources()));
}

class DecorationSources extends StatefulWidget {
  const DecorationSources({super.key});

  @override
  State<DecorationSources> createState() => _DecorationSourcesState();
}

class _DecorationSourcesState extends State<DecorationSources> {
  // An encoded PNG, used here as repeatable stand-in data for a generated image.
  final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGOo3/nrPwAHHwMyDiqMOQAAAABJRU5ErkJggg==',
  );

  File? _file;
  Directory? _tempDirectory;

  @override
  void dispose() {
    _tempDirectory?.deleteSync(recursive: true);
    super.dispose();
  }

  void _writeLocalFile() {
    final directory = _tempDirectory ??= Directory.systemTemp.createTempSync(
      'natively-',
    );
    final file = File('${directory.path}/swatch.png')..writeAsBytesSync(_png);

    setState(() => _file = file);
  }

  @override
  Widget build(BuildContext context) {
    final file = _file;

    return Scaffold(
      appBar: const AppBar(title: Text('Image sources')),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,

          children: [
            const Text('Stretch the center of a 64 × 64 managed asset'),

            const DecorationSample(
              image: AssetImage('assets/sample.png'),
              centerSlice: Rect.fromLTRB(16, 16, 48, 48),
            ),

            const Text('Decode bytes in a decoration'),

            DecorationSample(image: MemoryImage(_png)),

            TextButton(
              onPressed: _writeLocalFile,

              child: const Text('Write and display local file'),
            ),

            if (file != null) DecorationSample(image: FileImage(file.path)),
          ],
        ),
      ),
    );
  }
}

class DecorationSample extends StatelessWidget {
  const DecorationSample({super.key, required this.image, this.centerSlice});

  final ImageProvider image;
  final Rect? centerSlice;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 174,
      height: 60,

      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFF1F3761),
          image: DecorationImage(
            image: image,
            centerSlice: centerSlice,
            fit: BoxFit.fill,
          ),
        ),
      ),
    );
  }
}
