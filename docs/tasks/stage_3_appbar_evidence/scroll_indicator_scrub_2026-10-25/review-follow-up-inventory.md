# Pending-destination fix and review-follow-up inventory

Snapshot: 2026-10-25, compared with HEAD
`b34f0063281bc3aa9adcd59cb2f7118025d12467` and separately with follow-up entry.
Line ranges below refer to this snapshot, not a proposed staging operation.
Nothing was staged, committed, discarded or split in Git.

## Boundaries

The narrow production change translates the **already existing** pending prepared
destination by each relative correction. This narrow fix adds no new state.
The earlier geometry-baseline change introduced `batchInitialLogicalOffset`;
that is separate even where Git combines both changes into one hunk.
The follow-up changes tests, classification coverage and documentation only.
Both production sources are byte-identical to follow-up entry after ablation.

### Mixed files: exact semantic split against HEAD

| File | Narrow fix / follow-up | Separate pre-existing work, preserved |
| --- | --- | --- |
| `native/ios/Sources/NativelyIos/NativelyIosHost.swift` | Lines 1017–1021 and 2081–2085: comments and `if let pending` translation, UIKit and non-UIKit branches. Already present at entry. | Lines 1002–1004, 1010, 1016, 1033 and 2066–2068, 2074, 2080, 2097: batch-entry baseline capture, field, correction-base selection and reset. No edits this follow-up. |
| `native/android/src/main/kotlin/com/natively/android/NativelyScrollView.kt` | Lines 295–296: pending-destination comment and translation. Already present at entry. | Lines 276–278, 284, 294, 323: batch-entry baseline field/capture/base selection/reset. No edits this follow-up. |
| `native/ios/Tests/NativelyIosTests/NativelyIosTests.swift` | Lines 132–187: pending-destination regression; this follow-up expands its direction matrix and independent physical-position checks. | Lines 92–130: earlier property-before-correction geometry regression. Eleven wire-header literal repairs at 283, 291, 300, 309, 318, 327, 387, 406, 422, 436, 627: pre-existing v5→v6 fixture maintenance, not an ABI change in this fix. |
| `examples/counter/android/app/src/test/kotlin/com/natively/android/NativelyAndroidHostTest.kt` | Lines 3231–3283: pending-destination regression; this follow-up expands its matrix, physical-position and empty-batch checks. | 1409–1411: production create/frame/insert ordering; 1452–1484: envelope requested-frame/reattachment mismatch regression; 3191–3229: pre-batch geometry regression. All preserved. |
| `docs/adr/0018-lazy-viewport-virtualisation.md` | 687–765: prior scrub investigation, proposed broader direction and narrower owner decision. 766–800: narrow checkpoint and fresh follow-up. This follow-up corrects state/video wording and records expanded checks. The broader proposal remains unapproved. | 675–686: earlier geometry-order checkpoint, unchanged this follow-up. |
| `docs/tasks/stage_2_native_app_bar_api_preimplementation.md` | 2964–2982: earlier scrub investigation; 2984–3040: narrow-fix checkpoint and review follow-up. Fresh results supersede the historical three classification failures. | 2948–2963: earlier geometry/Scaffold review checkpoint, unchanged this follow-up. |

### Other fix-related files

| File | Scope / entry status |
| --- | --- |
| `packages/natively_widgets/test/lazy_back_scroll_overlap_test.dart`, 155–192 | Existing supporting Dart test of emitted corrected coordinates. Unchanged this follow-up. It passes without the native translation too, so it is not the host defect's red control. |
| `tool/src/ios_acceptance_selection.dart`, 16–17 | Minimal native classification of the two self-contained correction RunnerTests. Already present at entry; verified and retained. |
| `test/tool/ios_acceptance_selection_test.dart`, 108–128 | New focused test: both methods native, absent from application selections and deferrals. Existing strict checks unchanged. |
| This evidence folder | Prior scrub recordings/counts, excerpts and restoration record remain evidence for the narrow fix; new follow-up logs/inventory and updated README/restoration identify fresh validation. No videos recaptured. |

### Entirely unrelated working files, byte-identical to follow-up entry

- `docs/adr/0042-native-appbar-large-titles.md`: earlier Scaffold/envelope checkpoint.
- `examples/counter/android/app/src/androidTest/kotlin/com/natively/android/AppBarCollapseAcceptanceTest.kt`: earlier comparison against Dart-requested body dimensions.
- `examples/counter/lib/icon_button.dart`: owner's example edit, preserved in full.
- `native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt`: earlier batch-begin ordering and envelope insertion handling.
- `native/android/src/main/kotlin/com/natively/android/NativelyAppBarEnvelope.kt`: earlier requested-body-frame retention and mismatch checks.
- `native/ios/Tests/NativelyIosTests/NavigationWireTests.swift`: two earlier fixture-header v5→v6 repairs.
- `packages/natively_widgets/lib/src/app_bar.dart`: earlier AppBar/body geometry integration.
- `packages/natively_widgets/lib/src/app_bar_envelope.dart`: earlier containment/body identity changes.
- `packages/natively_widgets/lib/src/scaffold.dart`: earlier stable body slot and chrome composition.
- `packages/natively_widgets/test/app_bar_envelope_test.dart`: earlier identity/state/native-id and envelope tests.
- `docs/tasks/stage_3_appbar_evidence/scroll_geometry_review_2026-10-25/`: all five evidence files unchanged.
- Ignored `examples/navigation`: not edited by this follow-up.

## Follow-up-entry delta

Only these pre-existing files changed from their entry bytes:

1. Swift pending-destination test, as identified above.
2. Kotlin pending-destination test, as identified above.
3. ADR-0018: narrow checkpoint wording and review-validation paragraph.
4. Task record: narrow checkpoint wording, historical tool-result qualification and appended follow-up.
5. Evidence README: precise state/video wording, historical classification qualification and appended follow-up.
6. Evidence `.gitignore`: three exact-name follow-up log exceptions, no blanket log rule.
7. Evidence `restoration.txt`: appended follow-up restoration/check record.

Added: root tool regression hunk; `follow-up-ablation.excerpt.log`,
`follow-up-classification.excerpt.log`, `follow-up-validation.excerpt.log`,
and this inventory. No production changes from entry.

Entry hashes/backups and full test logs are outside Git at
`/tmp/natively-pending-followup/`. Temporary ablation restored both production
sources byte for byte; the final suites used those restored sources. The owner
example remains SHA256
`61dd0010a9025324b9b850eb067b15dc100fc08c9431e5fb6aca022e4925c88c`.

## Complete tracked working-hunk index against HEAD

This mechanical index lists every tracked working hunk, including unrelated ones;
**it is not a list of hunks to commit together**. Use the semantic split above
for mixed hunks. Paths and `@@` lines are from `git diff --unified=0` after the
follow-up. Untracked evidence folders are covered separately above.


**`docs/adr/0018-lazy-viewport-virtualisation.md`**

- `@@ -674,0 +675,126 @@ mounted inspections run per fixture. Phase 15 remains open.`

**`docs/adr/0042-native-appbar-large-titles.md`**

- `@@ -606,0 +607,13 @@ these decisions. Anything outside decisions 1–6 still needs approval.`

**`docs/tasks/stage_2_native_app_bar_api_preimplementation.md`**

- `@@ -2947,0 +2948,93 @@ No stage, commit or Phase 15 completion.`

**`examples/counter/android/app/src/androidTest/kotlin/com/natively/android/AppBarCollapseAcceptanceTest.kt`**

- `@@ -98 +98,5 @@ class AppBarCollapseAcceptanceTest {`
- `@@ -101 +105,3 @@ class AppBarCollapseAcceptanceTest {`

**`examples/counter/android/app/src/test/kotlin/com/natively/android/NativelyAndroidHostTest.kt`**

- `@@ -1410 +1409,0 @@ class NativelyAndroidHostTest {`
- `@@ -1411,0 +1411 @@ class NativelyAndroidHostTest {`
- `@@ -1451,0 +1452,33 @@ class NativelyAndroidHostTest {`
- `@@ -3157,0 +3191,93 @@ class NativelyAndroidHostTest {`

**`examples/counter/lib/icon_button.dart`**

- `@@ -103 +103 @@ class SheetPage extends StatelessWidget {`
- `@@ -110,0 +111,12 @@ class SheetPage extends StatelessWidget {`
- `@@ -112 +124 @@ class SheetPage extends StatelessWidget {`
- `@@ -114,0 +127,2 @@ class SheetPage extends StatelessWidget {`
- `@@ -119,0 +134,11 @@ class SheetPage extends StatelessWidget {`
- `@@ -124 +149,17 @@ class SheetPage extends StatelessWidget {`
- `@@ -149 +190 @@ Unrelated changes preserved. Nothing staged, committed or pushed; Phase 15 remai`

**`native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt`**

- `@@ -2806,10 +2805,0 @@ class NativelyAndroidHost(`
- `@@ -2829,0 +2820,10 @@ class NativelyAndroidHost(`
- `@@ -3046 +3046 @@ class NativelyAndroidHost(`
- `@@ -3048 +3048,2 @@ class NativelyAndroidHost(`

**`native/android/src/main/kotlin/com/natively/android/NativelyAppBarEnvelope.kt`**

- `@@ -63 +63,5 @@ internal class NativelyAppBarEnvelope(context: Context) : CoordinatorLayout(cont`
- `@@ -66 +70 @@ internal class NativelyAppBarEnvelope(context: Context) : CoordinatorLayout(cont`
- `@@ -85 +89,5 @@ internal class NativelyAppBarEnvelope(context: Context) : CoordinatorLayout(cont`
- `@@ -100,0 +109 @@ internal class NativelyAppBarEnvelope(context: Context) : CoordinatorLayout(cont`
- `@@ -137,0 +147 @@ internal class NativelyAppBarEnvelope(context: Context) : CoordinatorLayout(cont`
- `@@ -149 +159,3 @@ internal class NativelyAppBarEnvelope(context: Context) : CoordinatorLayout(cont`

**`native/android/src/main/kotlin/com/natively/android/NativelyScrollView.kt`**

- `@@ -275,0 +276,3 @@ class NativelyScrollView @JvmOverloads constructor(`
- `@@ -280,0 +284 @@ class NativelyScrollView @JvmOverloads constructor(`
- `@@ -290 +294,3 @@ class NativelyScrollView @JvmOverloads constructor(`
- `@@ -316,0 +323 @@ class NativelyScrollView @JvmOverloads constructor(`

**`native/ios/Sources/NativelyIos/NativelyIosHost.swift`**

- `@@ -1001,0 +1002,3 @@ public class NativelyScrollView: UIScrollView, UIScrollViewDelegate {`
- `@@ -1006,0 +1010 @@ public class NativelyScrollView: UIScrollView, UIScrollViewDelegate {`
- `@@ -1012 +1016,6 @@ public class NativelyScrollView: UIScrollView, UIScrollViewDelegate {`
- `@@ -1023,0 +1033 @@ public class NativelyScrollView: UIScrollView, UIScrollViewDelegate {`
- `@@ -2055,0 +2066,3 @@ public class NativelyScrollView: UIScrollView, UIScrollViewDelegate {`
- `@@ -2060,0 +2074 @@ public class NativelyScrollView: UIScrollView, UIScrollViewDelegate {`
- `@@ -2066 +2080,6 @@ public class NativelyScrollView: UIScrollView, UIScrollViewDelegate {`
- `@@ -2077,0 +2097 @@ public class NativelyScrollView: UIScrollView, UIScrollViewDelegate {`

**`native/ios/Tests/NativelyIosTests/NativelyIosTests.swift`**

- `@@ -91,0 +92,96 @@ final class NativelyIosTests: XCTestCase {`
- `@@ -187 +283 @@ final class NativelyIosTests: XCTestCase {`
- `@@ -195 +291 @@ final class NativelyIosTests: XCTestCase {`
- `@@ -204 +300 @@ final class NativelyIosTests: XCTestCase {`
- `@@ -213 +309 @@ final class NativelyIosTests: XCTestCase {`
- `@@ -222 +318 @@ final class NativelyIosTests: XCTestCase {`
- `@@ -231 +327 @@ final class NativelyIosTests: XCTestCase {`
- `@@ -291 +387 @@ final class NativelyIosTests: XCTestCase {`
- `@@ -310 +406 @@ final class NativelyIosTests: XCTestCase {`
- `@@ -326 +422 @@ final class NativelyIosTests: XCTestCase {`
- `@@ -340 +436 @@ final class NativelyIosTests: XCTestCase {`
- `@@ -531 +627 @@ final class NativelyIosTests: XCTestCase {`

**`native/ios/Tests/NativelyIosTests/NavigationWireTests.swift`**

- `@@ -55 +55 @@ final class NavigationWireTests: XCTestCase {`
- `@@ -81 +81 @@ final class NavigationWireTests: XCTestCase {`

**`packages/natively_widgets/lib/src/app_bar.dart`**

- `@@ -199,2 +199,11 @@ class _AppBarElement extends NativeControlElement {`

**`packages/natively_widgets/lib/src/app_bar_envelope.dart`**

- `@@ -19,7 +19,2 @@ const double androidCollapsedAppBarHeight = 64.0;`
- `@@ -28,2 +23,2 @@ class AppBarEnvelope extends MultiChildLayoutWidget {`
- `@@ -33,4 +28,2 @@ class AppBarEnvelope extends MultiChildLayoutWidget {`
- `@@ -40 +33 @@ class AppBarEnvelope extends MultiChildLayoutWidget {`
- `@@ -43,3 +36 @@ class AppBarEnvelope extends MultiChildLayoutWidget {`
- `@@ -61 +52 @@ class AppBarEnvelopeElement extends MultiChildLayoutElement`
- `@@ -79 +70 @@ class AppBarEnvelopeElement extends MultiChildLayoutElement`
- `@@ -95 +86 @@ class AppBarEnvelopeElement extends MultiChildLayoutElement`
- `@@ -103 +94,13 @@ class AppBarEnvelopeElement extends MultiChildLayoutElement`
- `@@ -105,3 +108 @@ class AppBarEnvelopeElement extends MultiChildLayoutElement`
- `@@ -121,36 +121,0 @@ class AppBarEnvelopeElement extends MultiChildLayoutElement`

**`packages/natively_widgets/lib/src/scaffold.dart`**

- `@@ -5,0 +6 @@ import 'package:natively_layout/natively_layout.dart';`
- `@@ -74 +75,2 @@ class Scaffold extends StatelessWidget {`
- `@@ -76,2 +78,15 @@ class Scaffold extends StatelessWidget {`
- `@@ -80,9 +95,14 @@ class Scaffold extends StatelessWidget {`
- `@@ -98 +118,6 @@ class Scaffold extends StatelessWidget {`
- `@@ -109,51 +133,0 @@ class Scaffold extends StatelessWidget {`
- `@@ -166,0 +141 @@ class _ScaffoldSlots extends MultiChildLayoutWidget {`
- `@@ -176,0 +152 @@ class _ScaffoldSlots extends MultiChildLayoutWidget {`
- `@@ -203 +179 @@ class _ScaffoldSlotsElement extends MultiChildLayoutElement {`
- `@@ -206,0 +183,2 @@ class _ScaffoldSlotsElement extends MultiChildLayoutElement {`
- `@@ -226 +204 @@ class _ScaffoldSlotsElement extends MultiChildLayoutElement {`
- `@@ -234,0 +213 @@ class _ScaffoldSlotsElement extends MultiChildLayoutElement {`
- `@@ -330 +309,3 @@ class _ScaffoldBodyBoundary extends MultiChildLayoutWidget {`
- `@@ -342 +323,2 @@ class _ScaffoldBodyBoundary extends MultiChildLayoutWidget {`
- `@@ -344,0 +327,63 @@ class _ScaffoldBodyBoundaryElement extends MultiChildLayoutElement {`
- `@@ -476,0 +522,2 @@ class _ScaffoldBar extends StatelessWidget {`
- `@@ -482,0 +530,2 @@ class _ScaffoldBar extends StatelessWidget {`
- `@@ -487 +536 @@ class _ScaffoldBar extends StatelessWidget {`
- `@@ -503,0 +553,5 @@ class _ScaffoldBar extends StatelessWidget {`
- `@@ -520,0 +575,3 @@ class _ScaffoldTopChrome extends MultiChildLayoutWidget {`
- `@@ -525,0 +583,2 @@ class _ScaffoldTopChrome extends MultiChildLayoutWidget {`
- `@@ -538 +597,3 @@ class _ScaffoldTopChrome extends MultiChildLayoutWidget {`
- `@@ -549,0 +611,3 @@ class _ScaffoldTopChromeElement extends MultiChildLayoutElement {`
- `@@ -564,2 +628,6 @@ class _ScaffoldTopChromeElement extends MultiChildLayoutElement {`
- `@@ -577 +645 @@ class _ScaffoldTopChromeElement extends MultiChildLayoutElement {`
- `@@ -579 +647,2 @@ class _ScaffoldTopChromeElement extends MultiChildLayoutElement {`
- `@@ -590,0 +660 @@ class _ScaffoldTopChromeElement extends MultiChildLayoutElement {`
- `@@ -599 +669 @@ class _ScaffoldTopChromeLayoutNode extends MultiChildLayoutNode {`
- `@@ -603 +673 @@ class _ScaffoldTopChromeLayoutNode extends MultiChildLayoutNode {`
- `@@ -607 +677,3 @@ class _ScaffoldTopChromeLayoutNode extends MultiChildLayoutNode {`

**`packages/natively_widgets/test/app_bar_envelope_test.dart`**

- `@@ -94,23 +94,65 @@ const _media = MediaQueryData(`
- `@@ -118,0 +161,59 @@ void main() {`
- `@@ -120 +221 @@ void main() {`
- `@@ -124 +225 @@ void main() {`
- `@@ -132 +233 @@ void main() {`
- `@@ -144 +245 @@ void main() {`
- `@@ -147 +248 @@ void main() {`
- `@@ -158 +259 @@ void main() {`
- `@@ -165 +266 @@ void main() {`
- `@@ -171 +272 @@ void main() {`
- `@@ -174 +275 @@ void main() {`
- `@@ -180 +281 @@ void main() {`
- `@@ -186 +287 @@ void main() {`
- `@@ -198 +299 @@ void main() {`
- `@@ -207,4 +308,4 @@ void main() {`
- `@@ -213 +314 @@ void main() {`
- `@@ -234 +335 @@ void main() {`

**`packages/natively_widgets/test/lazy_back_scroll_overlap_test.dart`**

- `@@ -154,0 +155,38 @@ void main() {`

**`test/tool/ios_acceptance_selection_test.dart`**

- `@@ -107,0 +108,21 @@ void main() {`

**`tool/src/ios_acceptance_selection.dart`**

- `@@ -15,0 +16,2 @@ const iosNativeTests = <String>[`
