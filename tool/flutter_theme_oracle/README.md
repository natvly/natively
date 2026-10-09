# Stage 1 theme semantics oracle

Records only ThemeMode selection/fallback and nearest Theme replacement using
Flutter 3.47.2 / Dart 3.13.2. Natively's ThemeData is Natively-specific; this fixture
establishes the approved shared semantics, not Material palette compatibility.

Run `dart run tool/flutter_theme_oracle/generate.dart /path/to/pinned/flutter`.
The generator checks both SDK versions and writes the fixture only after the
independent Flutter test passes. Temporary test sources are retained for review.
