// Native scrollbar opt-in for Natively scroll views.

import 'package:natively_framework/natively_framework.dart';

import 'scroll_controller.dart';
import 'scrollbar_scope.dart';

/// Displays the platform-native scrollbar for the closest descendant Natively
/// scrollable.
///
/// Natively intentionally exposes only the native scrollbar capabilities it
/// currently supports. Styling and persistent/custom-painted scrollbar options
/// are not part of this API.
class Scrollbar extends StatelessWidget {
  const Scrollbar({super.key, required this.child, this.controller});

  final Widget child;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    return NativelyScrollbarScope(controller: controller, child: child);
  }
}
