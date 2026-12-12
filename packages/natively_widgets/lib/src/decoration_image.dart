import 'dart:convert';
import 'package:natively_layout/natively_layout.dart';

/// How a box should be inscribed into another box.
enum BoxFit {
  /// Fill the target box by distorting the source's aspect ratio.
  fill,

  /// As large as possible while still containing the source entirely within the target box.
  contain,

  /// As small as possible while still covering the entire target box.
  cover,

  /// Make sure the full width of the source is shown, regardless of whether this means
  /// the source overflows the target box vertically.
  fitWidth,

  /// Make sure the full height of the source is shown, regardless of whether this means
  /// the source overflows the target box horizontally.
  fitHeight,

  /// Align the source within the target box (by default, centering) and discard portions
  /// of the source that lie outside the box.
  none,

  /// Align the source within the target box and, if necessary, scale the source down
  /// to ensure that the source fits within the box.
  scaleDown,
}

/// How to paint any portions of a box not covered by an image.
enum ImageRepeat {
  /// Repeat the image in both horizontal and vertical directions until the box is filled.
  repeat,

  /// Repeat the image in the horizontal direction until the box is filled horizontally.
  repeatX,

  /// Repeat the image in the vertical direction until the box is filled vertically.
  repeatY,

  /// Leave uncovered areas of the box transparent.
  noRepeat,
}

/// An abstract provider for image sources.
abstract class ImageProvider {
  /// Abstract const constructor.
  const ImageProvider();

  /// A URI or identifier representation used for native host loading and resolution.
  String get wireUri;

  /// The scale of the image (ratio of physical pixels to logical pixels).
  double get scale => 1.0;
}

/// An [ImageProvider] that loads an image from an HTTP/HTTPS URL.
class NetworkImage extends ImageProvider {
  /// Creates a network image source.
  const NetworkImage(this.url, {this.scale = 1.0});

  /// The URL of the image.
  final String url;

  /// The scale of the image.
  @override
  final double scale;

  @override
  String get wireUri => url;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NetworkImage && other.url == url && other.scale == scale);

  @override
  int get hashCode => Object.hash(url, scale);

  @override
  String toString() => 'NetworkImage("$url", scale: $scale)';
}

/// An [ImageProvider] that loads an image from an asset bundle.
class AssetImage extends ImageProvider {
  /// Creates an asset image source.
  const AssetImage(this.assetName, {this.package, this.scale = 1.0});

  /// The name of the asset.
  final String assetName;

  /// The package containing the asset, if any.
  final String? package;

  /// The scale of the image.
  @override
  final double scale;

  @override
  String get wireUri =>
      package != null ? 'asset://$package/$assetName' : 'asset://$assetName';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AssetImage &&
          other.assetName == assetName &&
          other.package == package &&
          other.scale == scale);

  @override
  int get hashCode => Object.hash(assetName, package, scale);

  @override
  String toString() => 'AssetImage("$assetName")';
}

/// An [ImageProvider] that loads an image from a local file path.
class FileImage extends ImageProvider {
  /// Creates a file image source.
  const FileImage(this.path, {this.scale = 1.0});

  /// The file system path to the image.
  final String path;

  /// The scale of the image.
  @override
  final double scale;

  @override
  String get wireUri => 'file://$path';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FileImage && other.path == path && other.scale == scale);

  @override
  int get hashCode => Object.hash(path, scale);

  @override
  String toString() => 'FileImage("$path", scale: $scale)';
}

/// An [ImageProvider] that loads an image from raw memory bytes.
class MemoryImage extends ImageProvider {
  /// Creates an in-memory image source.
  MemoryImage(this.bytes, {this.scale = 1.0});

  /// The bytes of the image file.
  final List<int> bytes;

  /// The scale of the image.
  @override
  final double scale;

  @override
  String get wireUri => 'memory:${base64Encode(bytes)}';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! MemoryImage ||
        other.scale != scale ||
        other.bytes.length != bytes.length) {
      return false;
    }
    for (var i = 0; i < bytes.length; i++) {
      if (bytes[i] != other.bytes[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(scale, Object.hashAll(bytes));

  @override
  String toString() => 'MemoryImage(bytes: ${bytes.length}, scale: $scale)';
}

/// An image configuration for a [BoxDecoration].
class DecorationImage {
  /// Creates an image configuration for a box decoration.
  const DecorationImage({
    required this.image,
    this.fit,
    this.centerSlice,
    this.alignment = Alignment.center,
    this.repeat = ImageRepeat.noRepeat,
    this.opacity = 1.0,
    this.matchTextDirection = false,
  }) : assert(
         opacity >= 0.0 && opacity <= 1.0,
         'opacity must be between 0.0 and 1.0.',
       );

  /// The image to paint.
  final ImageProvider image;

  /// How the image should be inscribed into the box.
  final BoxFit? fit;

  /// Logical source rectangle stretched by the native nine-grid image painter.
  ///
  /// Experimental: managed assets, null/fill fit and noRepeat only. The positive
  /// rectangle must be strictly inside the source. Destinations smaller than its
  /// fixed cap sums fail in native preflight; parent constraints are preserved.
  /// Android rounds source divisions to physical source pixels.
  final Rect? centerSlice;

  /// How to align the image within its bounds.
  final Alignment alignment;

  /// How to paint any portions of the box that would not otherwise be covered.
  final ImageRepeat repeat;

  /// Opacity multiplier for the image (0.0 to 1.0).
  final double opacity;

  /// Whether to invert the image along the horizontal axis in RTL text.
  final bool matchTextDirection;

  /// Fails in all build modes; an assertion would disappear in a release app.
  void validateSupported() {
    final slice = centerSlice;
    if (slice != null) {
      if (image.runtimeType != AssetImage ||
          (image as AssetImage).package != null ||
          (fit != null && fit != BoxFit.fill) ||
          repeat != ImageRepeat.noRepeat) {
        throw UnsupportedError(
          'DecorationImage.centerSlice requires an exact managed AssetImage, '
          'null/fill fit and noRepeat.',
        );
      }
      final name = (image as AssetImage).assetName;
      if (name.isEmpty ||
          name.startsWith('/') ||
          name.contains(r'\') ||
          name
              .split('/')
              .any((part) => part.isEmpty || part == '.' || part == '..')) {
        throw ArgumentError(
          'centerSlice requires a managed relative asset key.',
        );
      }

      if (!image.scale.isFinite ||
          image.scale <= 0 ||
          ![
            slice.left,
            slice.top,
            slice.right,
            slice.bottom,
          ].every((value) => value.isFinite) ||
          slice.left <= 0 ||
          slice.top <= 0 ||
          slice.width <= 0 ||
          slice.height <= 0) {
        throw ArgumentError(
          'DecorationImage.centerSlice requires a finite positive interior '
          'rectangle and finite positive provider scale.',
        );
      }
    }

    if (matchTextDirection) {
      throw UnsupportedError(
        'DecorationImage.matchTextDirection is not supported in Phase 9. '
        'Direction-aware image mirroring is deferred.',
      );
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is DecorationImage &&
        other.image == image &&
        other.fit == fit &&
        other.centerSlice == centerSlice &&
        other.alignment == alignment &&
        other.repeat == repeat &&
        other.opacity == opacity &&
        other.matchTextDirection == matchTextDirection;
  }

  @override
  int get hashCode => Object.hash(
    image,
    fit,
    centerSlice,
    alignment,
    repeat,
    opacity,
    matchTextDirection,
  );

  @override
  String toString() =>
      'DecorationImage($image, fit: $fit, alignment: $alignment, repeat: $repeat, opacity: $opacity)';
}
