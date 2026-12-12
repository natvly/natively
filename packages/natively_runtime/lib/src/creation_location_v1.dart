/// Managed native debug compilers can supply a reader at this versioned URI.
/// Other toolchains use this Dart 3.12-compatible fallback.
({String file, int line, int column})? readWidgetCreationLocation(
  Object widget,
) => null;
