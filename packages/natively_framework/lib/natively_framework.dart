/// Natively Framework library.
///
/// Owns Widget, Element, State, BuildContext, and framework lifecycle abstractions.
///
/// See `docs/MODULE_BOUNDARIES.md` and `ARCHITECTURE.md`.
library;

export 'package:natively_foundation/natively_foundation.dart'
    show Key, LocalKey, ValueKey;

export 'src/build_context.dart' show BuildContext;
export 'src/component_element.dart' show ComponentElement;
export 'src/element.dart' show Element, ElementVisitor;
export 'src/inherited_element.dart' show InheritedElement;
export 'src/inherited_model.dart' show InheritedModel, InheritedModelElement;
export 'src/inherited_widget.dart' show InheritedWidget;
export 'src/scheduler.dart' show ElementScheduler, FrameworkBuildFailure;
export 'src/stateful_lifecycle.dart'
    show State, StatefulElement, StatefulWidget;
export 'src/stateless_element.dart' show StatelessElement;
export 'src/stateless_widget.dart' show StatelessWidget;
export 'src/widget.dart' show Widget;
