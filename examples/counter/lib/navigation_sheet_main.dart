import 'package:natively/natively.dart';

import 'navigation_runtime_main.dart';

// The resize and overlay tests exercise both stops on the same live sheet.
void main() {
  runNavigationRuntime(
    detailPresentation: NavigationPresentation.sheet(
      ios: IOSSheetOptions(
        detents: const [.medium, .large],
        initialDetent: .medium,
      ),
    ),
  );
}
