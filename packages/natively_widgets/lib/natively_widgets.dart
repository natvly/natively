/// Natively Widgets library.
///
/// Architecturally owns the platform-adaptive composition widgets, developer-facing
/// layout widgets, and adapters connecting framework and layout trees.
///
/// See `docs/MODULE_BOUNDARIES.md` and `ARCHITECTURE.md`.
library;

export 'src/align.dart';
export 'src/button.dart';
export 'src/center.dart';
export 'src/layout_element.dart';
export 'src/native_control.dart'
    show NativeControlElement, NativeControlRoot, NativeControlRootElement;
export 'src/padding.dart';
export 'src/sized_box.dart';
export 'src/text.dart';
export 'src/text_style.dart';
