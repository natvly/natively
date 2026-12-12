import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart'
    show reportFrameworkError;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'decoration_image.dart';
import 'directionality.dart';
import 'native_control.dart';

/// Composes the native pixels child, or an application loading placeholder.
typedef ImageFrameBuilder =
    Widget Function(
      BuildContext context,
      Widget child,
      int? frame,
      bool wasSynchronouslyLoaded,
    );

/// Replaces a failed image using ordinary widget composition.
typedef ImageErrorWidgetBuilder =
    Widget Function(BuildContext context, Object error, StackTrace? stackTrace);

/// A native static image with Dart-owned structural layout (ADR-0048).
///
/// Exact managed assets and http/https NetworkImage are admitted. First delivery
/// is asynchronous, including assets; frameBuilder receives null then 0 and
/// wasSynchronouslyLoaded is false. No byte-progress or animation API is admitted.
///
/// With no fit, native presentation uses BoxFit.contain. Alignment defaults to
/// center; directional alignment resolves against Directionality. Mirroring is
/// applied only when matchTextDirection is true in RTL. Provider scale divides
/// oriented pixel dimensions for intrinsic sizing. Explicit finite, nonnegative
/// dimensions constrain the supplied image child; an outer SizedBox can constrain
/// all builder branches. Native pixels never determine structural layout.
///
/// frameBuilder may return, wrap or omit the image child while acquisition
/// continues. errorBuilder takes precedence and receives a sanitized Exception
/// with a null Dart stack. Without errorBuilder a failure is reported to the
/// framework error reporter and the empty image child remains. Replacing a
/// provider clears old pixels immediately. Equal providers retain the request, including failure;
/// retry requires a changed source or a new keyed Image State.
///
/// Image semantics apply only to the supplied child. Replacements own their
/// semantics. excludeFromSemantics removes that child's image focus stop; an
/// enclosing ordinary IconButton owns activation and suppresses descendant focus.
/// Native loaders own filtering and caching. Assets use exact managed keys, not
/// Flutter density variants. Requires image host capability 1 on iOS/Android;
/// older native binaries fail before image mutations and must be rebuilt.
class Image extends StatefulWidget {
  /// Creates a static native image from an admitted asset or network provider.
  ///
  /// FileImage, MemoryImage, custom provider subclasses and package assets are
  /// not admitted by this widget, even though decoration APIs expose providers.
  const Image({
    super.key,
    required this.image,
    this.frameBuilder,
    this.errorBuilder,
    this.semanticLabel,
    this.excludeFromSemantics = false,
    this.width,
    this.height,
    this.fit,
    this.alignment = Alignment.center,
    this.matchTextDirection = false,
  });

  /// Loads an exact managed asset key; omitted [scale] uses 1.
  ///
  /// Declare the resource under `natively.assets`. There is no automatic
  /// density-variant selection. Delivery is asynchronous, including assets.
  Image.asset(
    String name, {
    super.key,
    double? scale,
    this.frameBuilder,
    this.errorBuilder,
    this.semanticLabel,
    this.excludeFromSemantics = false,
    this.width,
    this.height,
    this.fit,
    this.alignment = Alignment.center,
    this.matchTextDirection = false,
  }) : image = AssetImage(name, scale: scale ?? 1);

  /// Loads an absolute HTTP or HTTPS URL through the native image loader.
  ///
  /// [scale] defaults to 1 and must be finite and positive. Native loaders own
  /// caching; this constructor does not expose headers or byte-progress events.
  Image.network(
    String src, {
    super.key,
    double scale = 1,
    this.frameBuilder,
    this.errorBuilder,
    this.semanticLabel,
    this.excludeFromSemantics = false,
    this.width,
    this.height,
    this.fit,
    this.alignment = Alignment.center,
    this.matchTextDirection = false,
  }) : image = NetworkImage(src, scale: scale);

  /// Source identity. Equal providers retain acquisition, including a failure.
  /// Change the source or Image key to retry; replacing it clears old pixels.
  final ImageProvider image;

  /// Composes the image child during acquisition: frame is null, then 0.
  /// `wasSynchronouslyLoaded` is always false. Omitting the supplied child does
  /// not cancel loading. Null displays that child directly.
  final ImageFrameBuilder? frameBuilder;

  /// Replaces failed content and takes precedence over [frameBuilder].
  /// Receives a sanitized Exception and null stack. Null reports through the
  /// framework error observer and retains an empty image child.
  final ImageErrorWidgetBuilder? errorBuilder;

  /// Accessibility name of the supplied image child; null supplies no name.
  /// Builder replacements own their own semantics.
  final String? semanticLabel;

  /// Removes the supplied image child's accessibility focus stop; defaults false.
  final bool excludeFromSemantics;

  /// Requested child width, constrained by its parent; null uses intrinsic sizing.
  /// Must be finite and nonnegative. Wrap the Image to constrain builder replacements.
  final double? width;

  /// Requested child height, with the same constraints and validity rules as [width].
  final double? height;

  /// Native fitting within the image child's bounds; null uses [BoxFit.contain].
  final BoxFit? fit;

  /// Placement inside the bounds; defaults to center and resolves directionality.
  final AlignmentGeometry alignment;

  /// Mirrors pixels in RTL when true; defaults false and does not alter layout.
  final bool matchTextDirection;

  void _validate() {
    if (image.runtimeType != AssetImage && image.runtimeType != NetworkImage) {
      throw UnsupportedError(
        'Image admits exact AssetImage and NetworkImage providers.',
      );
    }
    if (image is AssetImage && (image as AssetImage).package != null) {
      throw UnsupportedError(
        'Image package assets are deferred; use an exact managed asset key.',
      );
    }
    final uri = Uri.tryParse(image.wireUri);
    if (uri == null ||
        (image is NetworkImage &&
            (!['http', 'https'].contains(uri.scheme) || uri.host.isEmpty)) ||
        (image is AssetImage &&
            ((image as AssetImage).assetName.isEmpty ||
                (image as AssetImage).assetName.startsWith('/') ||
                (image as AssetImage).assetName.split('/').contains('..')))) {
      throw ArgumentError(
        'Image requires a managed asset or an absolute http/https URL.',
      );
    }
    if (!image.scale.isFinite ||
        image.scale <= 0 ||
        [
          width,
          height,
        ].any((value) => value != null && (!value.isFinite || value < 0))) {
      throw ArgumentError(
        'Image dimensions must be finite and nonnegative; scale must be finite and positive.',
      );
    }
  }

  @override
  State<Image> createState() => _ImageState();
}

class _ImageState extends State<Image> {
  Size? _pixels;
  Exception? _error;

  @override
  void didUpdateWidget(Image oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) {
      _pixels = null;
      _error = null;
    }
  }

  void _accept(Size? pixels, String? error) {
    if (!mounted) return;
    setState(() {
      _pixels = pixels;
      _error = error == null
          ? null
          : Exception('Native Image acquisition failed ($error).');
    });
    if (_error != null && widget.errorBuilder == null) {
      reportFrameworkError('Image acquisition', _error!, StackTrace.current);
    }
  }

  @override
  Widget build(BuildContext context) {
    widget._validate();
    final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
    final resolved = widget.alignment.resolve(direction);
    if (!resolved.x.isFinite || !resolved.y.isFinite) {
      throw ArgumentError('Image alignment must be finite.');
    }
    final pixels = _ImagePixels(
      configuration: widget,
      pixelSize: _pixels,
      resolvedAlignment: resolved,
      mirror: widget.matchTextDirection && direction == TextDirection.rtl,
    );
    final Widget result;
    if (_error != null && widget.errorBuilder != null) {
      result = widget.errorBuilder!(context, _error!, null);
    } else {
      result =
          widget.frameBuilder?.call(
            context,
            pixels,
            _pixels == null ? null : 0,
            false,
          ) ??
          pixels;
    }
    return _ImageSource(image: widget.image, onState: _accept, child: result);
  }
}

// This ordinary proxy owns acquisition even when a builder omits the pixels.
// It never draws a bitmap or contributes an accessibility element.
class _ImageSource extends NativeControl {
  const _ImageSource({
    required this.image,
    required this.onState,
    required super.child,
  });

  final ImageProvider image;
  final void Function(Size?, String?) onState;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) =>
      (context as _ImageSourceElement).sourceProperties;

  @override
  Map<String, Function> get callbacks => {'imageState': onState};

  @override
  NativeControlElement createElement() => _ImageSourceElement(this);
}

class _ImageSourceElement extends NativeControlElement {
  _ImageSourceElement(_ImageSource super.widget);

  ImageProvider? _source;
  String? _token;

  _ImageSource get configuration => widget as _ImageSource;

  String get token {
    if (_source != configuration.image) {
      _source = configuration.image;
      // Reuse the root's non-reusing signed-64 allocator, including exhaustion.
      _token = root.allocateId().value.toRadixString(16).padLeft(16, '0');
    }
    return _token!;
  }

  Map<String, NativeValue> get sourceProperties => {
    'imageSource': NativeStringValue(
      jsonEncode([
        1,
        token,
        configuration.image.wireUri,
        configuration.image.scale,
      ]),
    ),
  };

  @override
  Map<String, Function> get callbacks => {'imageState': _receive};

  @override
  void ensureNativeConfigurationReady() {
    if (root.measurementContext?.nativeImageVersion != 1) {
      throw UnsupportedError(
        'Image requires native image capability 1. Rebuild/update the native host.',
      );
    }
  }

  void _receive(Object? payload) {
    if (!mounted) return;
    if (payload is! Uint8List || payload.length > 1024) {
      throw const FormatException('Invalid imageState payload.');
    }
    final data = jsonDecode(utf8.decode(payload));
    if (data is! List ||
        data.length != 6 ||
        data[0] != 1 ||
        data[1] is! String ||
        !RegExp(r'^[0-7][0-9a-f]{15}$').hasMatch(data[1] as String) ||
        data[1] == '0000000000000000') {
      throw const FormatException('Invalid imageState envelope.');
    }
    Size? pixels;
    String? error;
    if (data[2] == 1 &&
        data[3] is int &&
        data[4] is int &&
        (data[3] as int) > 0 &&
        (data[4] as int) > 0 &&
        data[5] == null) {
      pixels = Size((data[3] as int).toDouble(), (data[4] as int).toDouble());
    } else if (data[2] == 2 &&
        data[3] == null &&
        data[4] == null &&
        const ['transport', 'http', 'decode', 'asset'].contains(data[5])) {
      error = data[5] as String;
    } else {
      throw const FormatException('Invalid imageState result.');
    }
    final deliveredToken = data[1];
    if (deliveredToken != token) return;
    // Native cache/asset completion may occur inside commit. Always rebuild on
    // a later Dart turn; a source change/disposal in between invalidates delivery.
    scheduleMicrotask(() {
      if (mounted && deliveredToken == token) {
        try {
          configuration.onState(pixels, error);
        } catch (error, stack) {
          reportFrameworkError('Image state delivery', error, stack);
        }
      }
    });
  }
}

class _ImagePixels extends NativeControl {
  const _ImagePixels({
    required this.configuration,
    required this.pixelSize,
    required this.resolvedAlignment,
    required this.mirror,
  });

  final Image configuration;
  final Size? pixelSize;
  final Alignment resolvedAlignment;
  final bool mirror;

  @override
  NativeViewType get viewType => const NativeViewType('UIImageView');

  @override
  Map<String, NativeValue> get properties => {
    'imageFit': NativeIntValue((configuration.fit ?? BoxFit.contain).index),
    'imageAlignment': NativeStringValue(
      '${resolvedAlignment.x},${resolvedAlignment.y}',
    ),
    'imageMirror': NativeBoolValue(mirror),
    if (configuration.semanticLabel != null)
      'imageSemanticLabel': NativeStringValue(configuration.semanticLabel!),
    'imageExcludeSemantics': NativeBoolValue(
      configuration.excludeFromSemantics,
    ),
  };

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    final props = properties;
    if (pixelSize != null) {
      Element? owner = (context as Element).parent;
      while (owner != null && owner is! _ImageSourceElement) {
        owner = owner.parent;
      }
      if (owner is! _ImageSourceElement) {
        throw StateError('Image pixels require their source ancestor.');
      }
      props['imageOwner'] = NativeStringValue(
        jsonEncode([
          1,
          owner.nativeId.value.toRadixString(16).padLeft(16, '0'),
          owner.token,
        ]),
      );
    }
    return props;
  }

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      ImageLayoutNode(onLayout: root.markNativeGeometryChanged)..configure(
        pixelSize: pixelSize,
        scale: configuration.image.scale,
        width: configuration.width,
        height: configuration.height,
      );

  @override
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {
    (node as ImageLayoutNode).configure(
      pixelSize: pixelSize,
      scale: configuration.image.scale,
      width: configuration.width,
      height: configuration.height,
    );
  }
}
