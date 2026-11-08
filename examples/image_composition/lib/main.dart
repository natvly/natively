import 'dart:convert';
import 'dart:io';

import 'package:natively/natively.dart';

import 'fixture_bytes.dart';

Future<void> main() async {
  const origin = String.fromEnvironment('IMAGE_ACCEPTANCE_ORIGIN');
  if (origin.isNotEmpty) {
    runApp(const NativeApp(home: ImageLab(baseUrl: origin)));
    return;
  }

  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    final path = request.uri.path;
    if (path.contains('slow')) {
      await Future<void>.delayed(const Duration(seconds: 3));
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 700));
    }
    if (path.contains('failure')) {
      request.response.statusCode = HttpStatus.serviceUnavailable;
    } else if (path.contains('invalid')) {
      request.response.write('Controlled invalid image bytes');
    } else {
      request.response.headers.contentType = ContentType('image', 'png');
      request.response.add(
        base64Decode(path.contains('square') ? squarePng : widePng),
      );
    }
    await request.response.close();
  });
  runApp(NativeApp(home: ImageLab(baseUrl: 'http://127.0.0.1:${server.port}')));
}

class ImageLab extends StatefulWidget {
  const ImageLab({super.key, required this.baseUrl});

  final String baseUrl;

  @override
  State<ImageLab> createState() => _ImageLabState();
}

class _ImageLabState extends State<ImageLab> {
  int _source = 0;
  int _pressed = 0;
  bool _enabled = true;
  bool _large = false;
  bool _rtl = false;
  bool _visible = true;
  bool _dark = false;
  bool _largeText = false;
  bool _assetAvatars = false;

  static const _paths = [
    'slow-a',
    'square-b',
    'slow-a',
    'failure',
    'invalid',
    'wide',
  ];

  @override
  Widget build(BuildContext context) {
    final url = '${widget.baseUrl}/${_paths[_source]}';
    final extent = _large ? 72.0 : 48.0;
    return MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaleFactor: _largeText ? 1.6 : 1),

      child: Directionality(
        textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,

        child: Theme(
          data: ThemeData(
            brightness: _dark ? Brightness.dark : Brightness.light,
          ),

          child: Scaffold(
            appBar: AppBar(
              title: const Text('Image composition'),
              titleSize: AppBarTitleSize.large,

              leading: ProfileAvatar(
                asset: _assetAvatars ? null : 'assets/square.png',
                url: url,
                extent: 32,
              ),

              actions: [
                ProfileAction(
                  url: url,
                  asset: _assetAvatars ? 'assets/square.png' : null,
                  enabled: _enabled,
                  visible: _visible,
                  onPressed: () => setState(() => _pressed++),
                ),
              ],
            ),

            body: ListView(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),

                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Text(
                        'Source ${_source + 1}: ${_paths[_source]} · Opened $_pressed',
                      ),

                      TextButton(
                        onPressed: () => setState(
                          () => _source = (_source + 1) % _paths.length,
                        ),

                        child: const Text('Next source'),
                      ),

                      TextButton(
                        onPressed: () => setState(() => _enabled = !_enabled),

                        child: Text(
                          _enabled
                              ? 'Disable profile buttons'
                              : 'Enable profile buttons',
                        ),
                      ),

                      TextButton(
                        onPressed: () => setState(() => _large = !_large),

                        child: const Text('Resize avatars'),
                      ),

                      TextButton(
                        onPressed: () => setState(() => _rtl = !_rtl),

                        child: const Text('Toggle direction'),
                      ),

                      TextButton(
                        onPressed: () => setState(() => _dark = !_dark),

                        child: const Text('Toggle theme'),
                      ),

                      TextButton(
                        onPressed: () => setState(() => _visible = !_visible),

                        child: const Text('Remove / reinsert images'),
                      ),

                      TextButton(
                        onPressed: () =>
                            setState(() => _largeText = !_largeText),

                        child: const Text('Toggle text size'),
                      ),

                      const Text(
                        'Network circle: initials while loading / failed',
                      ),

                      TextButton(
                        onPressed: () =>
                            setState(() => _assetAvatars = !_assetAvatars),

                        child: Text(
                          _assetAvatars
                              ? 'Use network avatars'
                              : 'Use asset avatars',
                        ),
                      ),

                      ProfileAvatar(
                        url: url,
                        asset: _assetAvatars ? 'assets/square.png' : null,
                        extent: extent,
                        visible: _visible,
                      ),

                      const SizedBox(height: 12),

                      const Text('Body button: one native action'),

                      SizedBox(
                        width: 48,
                        height: 48,

                        child: ProfileAction(
                          url: url,
                          asset: _assetAvatars ? 'assets/square.png' : null,
                          enabled: _enabled,
                          visible: _visible,
                          onPressed: () => setState(() => _pressed += 10),
                        ),
                      ),

                      const SizedBox(height: 12),

                      const Text('Exact managed asset, rounded rectangle'),

                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),

                        child: Image.asset(
                          'assets/wide.png',
                          width: extent * 2,
                          height: extent,
                          fit: BoxFit.cover,
                          semanticLabel: 'Red and blue test image',
                        ),
                      ),

                      const SizedBox(height: 12),

                      const Text(
                        'Intrinsic asset (80 × 40), rotated JPEG (40 × 80)',
                      ),

                      Image.asset(
                        'assets/wide.png',
                        semanticLabel: 'Wide test image',
                      ),

                      Image.asset(
                        'assets/rotated.jpg',
                        semanticLabel: 'Oriented test image',
                      ),

                      const ImageGeometryGallery(),
                    ],
                  ),
                ),

                for (var index = 0; index < 12; index++)
                  ProfileRow(
                    index: index,
                    url: url,
                    asset: _assetAvatars ? 'assets/square.png' : null,
                    visible: _visible,
                    extent: extent,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    this.url,
    this.asset,
    this.extent = 48,
    this.visible = true,
  });

  final String? url;
  final String? asset;
  final double extent;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: extent,
      height: extent,

      child: ClipOval(
        child: !visible
            ? null
            : asset != null
            ? Image.asset(
                asset!,
                fit: BoxFit.cover,
                alignment: AlignmentDirectional.centerStart,
                matchTextDirection: true,
                excludeFromSemantics: true,
                frameBuilder: (context, child, frame, sync) =>
                    frame == null ? ProfileInitials(extent: extent) : child,
                errorBuilder: (context, error, stack) =>
                    ProfileInitials(extent: extent),
              )
            : Image.network(
                url!,
                fit: BoxFit.cover,
                alignment: AlignmentDirectional.centerStart,
                matchTextDirection: true,
                excludeFromSemantics: true,
                frameBuilder: (context, child, frame, sync) =>
                    frame == null ? ProfileInitials(extent: extent) : child,
                errorBuilder: (context, error, stack) =>
                    ProfileInitials(extent: extent),
              ),
      ),
    );
  }
}

class ProfileInitials extends StatelessWidget {
  const ProfileInitials({super.key, this.extent = 48});

  final double extent;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.brightnessOf(context) == Brightness.dark
            ? const Color(0xff1f4d72)
            : const Color(0xff386d60),
        shape: BoxShape.circle,
      ),

      child: Text(
        'BE',
        style: TextStyle(color: const Color(0xffffffff), fontSize: extent / 3),
      ),
    );
  }
}

class ProfileAction extends StatelessWidget {
  const ProfileAction({
    super.key,
    required this.url,
    required this.enabled,
    required this.visible,
    required this.onPressed,
    this.asset,
  });

  final String url;
  final bool enabled;
  final bool visible;
  final void Function() onPressed;
  final String? asset;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Open profile',
      onPressed: enabled ? onPressed : null,

      icon: ProfileAvatar(url: url, asset: asset, extent: 32, visible: visible),
    );
  }
}

class ProfileRow extends StatelessWidget {
  const ProfileRow({
    super.key,
    required this.index,
    required this.url,
    required this.visible,
    required this.extent,
    this.asset,
  });

  final int index;
  final String url;
  final bool visible;
  final double extent;
  final String? asset;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),

      child: Row(
        children: [
          ProfileAvatar(
            url: url,
            asset: asset,
            extent: extent,
            visible: visible,
          ),

          const SizedBox(width: 12),

          Expanded(child: Text('Profile row $index')),
        ],
      ),
    );
  }
}

/// Deliberately small inputs make fit, scale and direction visible on devices.
class ImageGeometryGallery extends StatelessWidget {
  const ImageGeometryGallery({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        const Text('Scale 2: intrinsic 40 × 20'),

        Image.asset(
          'assets/wide.png',
          scale: 2,
          semanticLabel: 'Scale two test image',
        ),

        const Text('Narrow width: 16 × 8'),

        SizedBox(
          width: 16,

          child: Image.asset(
            'assets/wide.png',
            semanticLabel: 'Narrow test image',
          ),
        ),

        for (final fit in BoxFit.values) ImageFitSample(fit: fit),
      ],
    );
  }
}

class ImageFitSample extends StatelessWidget {
  const ImageFitSample({super.key, required this.fit});

  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 72,
          height: 72,

          child: Image.asset(
            'assets/wide.png',
            fit: fit,
            alignment: AlignmentDirectional.bottomEnd,
            matchTextDirection: true,
            semanticLabel: 'Fit ${fit.name}',
          ),
        ),

        Text(fit.name),
      ],
    );
  }
}
