import 'package:natively_widgets/src/navigation/transaction.dart';

import 'navigation_sheet_retirement_main.dart';

void main() => runRetirementFixture(
  const NavigationPresentation.sheet(),
  withSibling: true,
);
