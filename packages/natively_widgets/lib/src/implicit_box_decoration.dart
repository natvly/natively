part of 'implicit_layout_animation.dart';

Decoration _lerpDecoration(Decoration a, Decoration b, double t) {
  if (a is! BoxDecoration || b is! BoxDecoration) return t < 0.5 ? a : b;

  final shape = t < 0.5 ? a.shape : b.shape;
  return BoxDecoration(
    color: _lerpPaintColor(a.color, b.color, t),
    borderRadius: shape == BoxShape.rectangle
        ? _lerpBorderRadius(a.borderRadius, b.borderRadius, t)
        : null,
    border: _lerpBorder(a.border, b.border, t),
    boxShadow: _lerpShadows(a.boxShadow, b.boxShadow, t),
    gradient: _lerpDecorationGradient(a.gradient, b.gradient, t),
    image: _lerpDecorationImage(a.image, b.image, t),
    backgroundBlendMode: t < 0.5
        ? a.backgroundBlendMode
        : b.backgroundBlendMode,
    shape: shape,
  );
}

Color? _lerpPaintColor(Color? a, Color? b, double t) {
  if (a == b) return a;
  if (a == null) return _scaleAlpha(b!, t);
  if (b == null) return _scaleAlpha(a, 1 - t);

  int channel(int from, int to) =>
      _lerpDouble(from.toDouble(), to.toDouble(), t).round().clamp(0, 255);

  return Color(
    (channel(a.alpha, b.alpha) << 24) |
        (channel(a.red, b.red) << 16) |
        (channel(a.green, b.green) << 8) |
        channel(a.blue, b.blue),
  );
}

Color _scaleAlpha(Color color, double factor) {
  final alpha = (color.alpha * factor).round().clamp(0, 255);
  return Color((alpha << 24) | (color.value & 0xffffff));
}

BorderRadius? _lerpBorderRadius(BorderRadius? a, BorderRadius? b, double t) {
  if (a == b) return a;
  final radius = BorderRadius.lerp(a, b, t)!;

  Radius nonNegative(Radius corner) => Radius.elliptical(
    corner.x.clamp(0.0, double.infinity),
    corner.y.clamp(0.0, double.infinity),
  );

  return BorderRadius.only(
    topLeft: nonNegative(radius.topLeft),
    topRight: nonNegative(radius.topRight),
    bottomLeft: nonNegative(radius.bottomLeft),
    bottomRight: nonNegative(radius.bottomRight),
  );
}

Border? _lerpBorder(Border? a, Border? b, double t) {
  if (a == b) return a;
  return Border(
    top: _lerpBorderSide(a?.top, b?.top, t),
    right: _lerpBorderSide(a?.right, b?.right, t),
    bottom: _lerpBorderSide(a?.bottom, b?.bottom, t),
    left: _lerpBorderSide(a?.left, b?.left, t),
  );
}

BorderSide _lerpBorderSide(BorderSide? a, BorderSide? b, double t) {
  if (a == b) return a ?? BorderSide.none;

  if (a == null || b == null) {
    final side = (a ?? b)!;
    final width = side.width * (a == null ? t : 1 - t);
    return width <= 0 ? BorderSide.none : side.copyWith(width: width);
  }

  final width = _lerpDouble(a.width, b.width, t);
  if (width < 0) return BorderSide.none;
  if (a.style == b.style) {
    return BorderSide(
      width: width,
      color: _lerpPaintColor(a.color, b.color, t)!,
      style: a.style,
    );
  }

  return BorderSide(
    width: width,
    color: _lerpPaintColor(
      a.style == BorderStyle.none ? _scaleAlpha(a.color, 0) : a.color,
      b.style == BorderStyle.none ? _scaleAlpha(b.color, 0) : b.color,
      t,
    )!,
  );
}

List<BoxShadow>? _lerpShadows(
  List<BoxShadow>? a,
  List<BoxShadow>? b,
  double t,
) {
  if (identical(a, b)) return a;
  final from = a ?? const <BoxShadow>[];
  final to = b ?? const <BoxShadow>[];
  final length = from.length > to.length ? from.length : to.length;

  return List<BoxShadow>.generate(
    length,
    (i) => _lerpShadow(
      i < from.length ? from[i] : null,
      i < to.length ? to[i] : null,
      t,
    ),
    growable: false,
  );
}

BoxShadow _lerpShadow(BoxShadow? a, BoxShadow? b, double t) {
  if (a == b) return a!;

  if (a == null || b == null) {
    final shadow = (a ?? b)!;
    final scale = a == null ? t : 1 - t;
    return BoxShadow(
      color: shadow.color,
      offset: shadow.offset * scale,
      blurRadius: (shadow.blurRadius * scale).clamp(0.0, double.infinity),
      spreadRadius: shadow.spreadRadius * scale,
      blurStyle: shadow.blurStyle,
    );
  }

  return BoxShadow(
    color: _lerpPaintColor(a.color, b.color, t)!,
    offset: Offset(
      _lerpDouble(a.offset.dx, b.offset.dx, t),
      _lerpDouble(a.offset.dy, b.offset.dy, t),
    ),
    blurRadius: _lerpDouble(
      a.blurRadius,
      b.blurRadius,
      t,
    ).clamp(0.0, double.infinity),
    spreadRadius: _lerpDouble(a.spreadRadius, b.spreadRadius, t),
    blurStyle: a.blurStyle == BlurStyle.normal ? b.blurStyle : a.blurStyle,
  );
}

DecorationImage? _lerpDecorationImage(
  DecorationImage? a,
  DecorationImage? b,
  double t,
) {
  if (a == b) return a;
  if (a == null) return _imageWithOpacity(b!, b.opacity * t);
  if (b == null) return _imageWithOpacity(a, a.opacity * (1 - t));

  if (a.image == b.image &&
      a.fit == b.fit &&
      a.centerSlice == b.centerSlice &&
      a.alignment == b.alignment &&
      a.repeat == b.repeat &&
      a.matchTextDirection == b.matchTextDirection) {
    return _imageWithOpacity(b, _lerpDouble(a.opacity, b.opacity, t));
  }

  // The box host exposes one image slot. Different paints switch as a unit.
  return t < 0.5 ? a : b;
}

DecorationImage _imageWithOpacity(DecorationImage image, double opacity) {
  return DecorationImage(
    image: image.image,
    fit: image.fit,
    centerSlice: image.centerSlice,
    alignment: image.alignment,
    repeat: image.repeat,
    matchTextDirection: image.matchTextDirection,
    opacity: opacity.clamp(0.0, 1.0),
  );
}
