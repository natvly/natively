part of 'implicit_layout_animation.dart';

Gradient? _lerpDecorationGradient(Gradient? a, Gradient? b, double t) {
  if (a == b) return a;
  if (a == null) return _fadeGradient(b!, t);
  if (b == null) return _fadeGradient(a, 1 - t);

  if (a.runtimeType != b.runtimeType) {
    return t < 0.5 ? _fadeGradient(a, 1 - 2 * t) : _fadeGradient(b, 2 * t - 1);
  }
  if (a is! LinearGradient && a is! RadialGradient && a is! SweepGradient) {
    return t < 0.5 ? a : b;
  }

  final aStops = _gradientStops(a);
  final bStops = _gradientStops(b);
  final stops = <double>{...aStops, ...bStops}.toList()..sort();
  // The wire requires two stops even if both input gradients specified only
  // one distinct position.
  if (stops.length == 1) stops.add(stops.single);

  final colors = [
    for (final stop in stops)
      interpolateArgb(
        _sampleGradient(a.colors, aStops, stop),
        _sampleGradient(b.colors, bStops, stop),
        t,
      )!,
  ];
  return _projectGradient(a, b, t, colors, stops);
}

Gradient _fadeGradient(Gradient gradient, double factor) {
  return _projectGradient(gradient, gradient, 0, [
    for (final color in gradient.colors) scaleArgbAlpha(color, factor),
  ], gradient.stops);
}

List<double> _gradientStops(Gradient gradient) {
  final count = gradient.colors.length;
  final stops = gradient.stops;
  if (count < 2 || (stops != null && stops.length != count)) {
    throw ArgumentError(
      'Gradient animation needs at least two paired colors and stops.',
    );
  }
  return stops ?? List<double>.generate(count, (i) => i / (count - 1));
}

Color _sampleGradient(List<Color> colors, List<double> stops, double stop) {
  if (stop <= stops.first) return colors.first;
  if (stop >= stops.last) return colors.last;

  final i = stops.lastIndexWhere((value) => value <= stop);
  final fraction = (stop - stops[i]) / (stops[i + 1] - stops[i]);
  return interpolateArgb(colors[i], colors[i + 1], fraction)!;
}

Gradient _projectGradient(
  Gradient a,
  Gradient b,
  double t,
  List<Color> colors,
  List<double>? stops,
) {
  final selected = t < 0.5 ? a : b;

  Alignment point(Alignment from, Alignment to) =>
      Alignment(_lerpDouble(from.x, to.x, t), _lerpDouble(from.y, to.y, t));

  return switch ((a, b)) {
    (LinearGradient a, LinearGradient b) => LinearGradient(
      begin: point(a.begin, b.begin),
      end: point(a.end, b.end),
      colors: colors,
      stops: stops,
      tileMode: (selected as LinearGradient).tileMode,
      transform: selected.transform,
    ),
    (RadialGradient a, RadialGradient b) => RadialGradient(
      center: point(a.center, b.center),
      radius: _lerpDouble(a.radius, b.radius, t).clamp(0.0, double.infinity),
      focal: t < 0.5 ? a.focal : b.focal,
      focalRadius: _lerpDouble(
        a.focalRadius,
        b.focalRadius,
        t,
      ).clamp(0.0, double.infinity),
      colors: colors,
      stops: stops,
      tileMode: (selected as RadialGradient).tileMode,
      transform: selected.transform,
    ),
    (SweepGradient a, SweepGradient b) => SweepGradient(
      center: point(a.center, b.center),
      startAngle: _lerpDouble(a.startAngle, b.startAngle, t),
      endAngle: _lerpDouble(a.endAngle, b.endAngle, t),
      colors: colors,
      stops: stops,
      tileMode: (selected as SweepGradient).tileMode,
      transform: selected.transform,
    ),
    _ => selected,
  };
}
