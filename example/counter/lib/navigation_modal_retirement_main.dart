import 'navigation_sheet_retirement_main.dart' as fixture;

// Internal runtime fixture for a full-screen Fragment modal retired while its
// FragmentManager dismissal transition still owns the presentation.
void main() => fixture.runRetirementFixture(.sheet);
