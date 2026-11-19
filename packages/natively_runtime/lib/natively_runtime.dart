/// Natively Runtime library.
///
/// Architecturally owns the future runtime substrate adapter, application bootstrap, and reload/restart coordination.
///
/// See `docs/MODULE_BOUNDARIES.md`, `docs/RUNTIME_LIFECYCLE.md`, and `ARCHITECTURE.md`.
library;

export 'src/creation_location_v1.dart' show readWidgetCreationLocation;
export 'src/runtime_adapter.dart';
