# Stock Material sheet ownership and Android editor appearance

Status: scoped implementation and checks, including the approved short-content sizing correction below. Accessory default-border dark appearance remains excluded. No commit or push; no Phase 14 or broader TextField completion claim.

The owner broadened sheet acceptance to stock Material ownership and authorized
correcting the direct editor's dark hint/default underline. ADR-0023 records the
bounded stock-dialog replacement, and ADR-0021 records the approved Android
omitted-border mapping. The shared suffixIcon decoration is explicitly excluded
from the new native-default border mapping by the owner's follow-up decision.

## Investigation and ownership

Existing abstractions inspected:
- NativelySheetFragment and NativelyPageNavigation: route lifetime/acknowledgment.
- BottomSheetDialog/BottomSheetBehavior 1.14: native modal interaction and surface.
- NativelyRouteFragment/NativelyViewGroup: real measured presentation viewport.
- TextField.computeProperties and border-state resolution: explicit/default provenance.
- _TextFieldDecoration: existing shared accessory decoration owner.
- NativelyAndroidHost.updateEnvironment/currentTextColors/applyDecoration: retained native appearance.
- NativelyEditText: native Editable, selection, composition, focus and InputConnection.

Reason a new abstraction is necessary:
- None. Existing owners are corrected; test classes are independent acceptance fixtures.

Ownership analysis:
- Dart owns: explicit application border/color/fill choices, route state and layout.
- Natively owns: native binding, measured geometry, staged visibility, actual dismissal acknowledgment and retained appearance refresh.
- Native platform owns: dialog scrim, outside target, collapse/hide, drag, Back/predictive motion, window animations, editing, native default state colors/background and IME.
Platform requirement being satisfied: let the actual native component own its
interaction and default appearance; retain live state when the Activity handles
uiMode without recreation.
Why existing ownership is insufficient: the previous host installed policies
around a behavior instead of using its modal component. Dart also erased omitted
border provenance by emitting explicit black, while the host excluded editors
from native color refresh.

## Stock reference evidence

Reference is the installed MDC 1.14 BottomSheetDialog under the app's Material 3
Expressive theme, with a full-height content viewport equivalent to the route.
The initial empty probe content measured only 59 pixels, so its failed drag was
an invalid geometry comparison. Giving the probe the actual measured window
height fixed the comparison; no production drag workaround was introduced.

On the existing Fold/API 37, stock outside cancellation emitted cancel/dismiss
once without HIDDEN; drag emitted DRAGGING/SETTLING/HIDDEN then one dismissal;
predictive reversal emitted neither cancellation nor dismissal, and commitment
emitted HIDDEN then one dismissal. The native-dialog probe passed independently
of the Natively wrapper.

Source references: [BottomSheetDialog](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/bottomsheet/BottomSheetDialog.java),
[bottom-sheet guidance](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/BottomSheet.md),
[native field styles](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/textfield/res/values/styles.xml).

## Mechanism disposition

| Prior mechanism | Decision and reason |
| --- | --- |
| Custom DialogFragment/CoordinatorLayout surface resource | Replace with actual themed BottomSheetDialog and existing measured viewport. |
| Host scrim and accessible outside target | Remove; stock dialog owns both modal dimming and cancellation. |
| skipCollapsed=true, forced peek/hide policies | Remove; retain native themed defaults. |
| Disabled window animation / mandatory HIDDEN for outside | Remove; native cancellation may use window motion without HIDDEN. |
| Host predictive/ordinary Back forwarding | Remove; stock dialog owns the only effective Back listener. |
| Gesture start/cancel transaction | Remove for sheets; unchanged logical route needs no transaction during a reversible native interaction. |
| Dismissal acknowledgment | Keep once on actual onDismiss, followed by existing observed route removal/release. |
| Measured route viewport and content preparation | Keep; Dart needs real finite native content geometry. |
| Staged-publication invisibility and session teardown | Keep; existing route lifecycle, without changing Material's live interaction policy. |
| Live native appearance refresh | Keep narrowly; Activity handles uiMode without destroying retained editing objects. |

## Editor mapping and API audit

The independent retained-editor test failed before the change with light hint
colors in dark mode. The existing host resolver now refreshes editable text and
hint state lists and reconstructs the current native theme resource, preserving
explicit style spans. A direct Android field with an omitted applicable border
retains the native EditText background; explicit borders, including black and
none, remain canonical overrides. Removing those properties restores the current
native background. Explicit fill uses the existing native decoration underneath
the native background. Existing compact visual-height bounds are retained.

Equivalent reference is android.widget.EditText under the same Material theme,
not a TextInputLayout wrapper: ADR-0021 admits the former editor, and this task
does not introduce Material floating labels or a new native field composition.

Flutter API verified: complete TextField constructor and InputDecoration/default
and collapsed constructor inventory rechecked from local Git tag 3.47.2;
existing exhaustive classifications in API_FIDELITY.md remain the inventory.
Flutter baseline: 3.47.2 / Dart 3.13.2, revision d3b14c876900e553bc736ca19295fc09e3853e8e.
Intentional deviations: Android omitted direct-editor border now uses native
appearance; explicit border descriptors retain their existing mapping. No new
public parameters, ABI properties or opcodes. iOS remains unchanged.

Deferred/not-admitted behavior: shared suffixIcon native-default decoration,
Material label/helper/error composition and broader InputDecorator theme parity
are not admitted by this correction. The accessory path retains its prior
explicit/default shared decoration and receives a separate regression check.

## Earlier appearance/ownership validation

Evidence is under [stock-ownership](android_material_sheet_2026-11-19/evidence/stock-ownership/).

- 177 Android unit tests passed: 126 host, 45 page navigation, three transaction and three appearance tests. Appearance includes SDK 24 and 34; these are unit environments, not older-device acceptance.
- 67 Dart editor tests passed, including two new omitted/explicit border transition tests. This earlier suite is reused: the task's Dart editor implementation has not changed since it passed.
- Two public runtime tests passed again after the final navigation compilation checkpoint: cold light/dark, live light-dark-light, focused/unfocused native colors and background, retained Editable/text/selection/focus, real IME, repeated explicit-to-omitted-to-explicit styling, and eight push/dismissal settlements.
- Independent stock native dialog probe passed again: outside, drag, predictive reversal and commitment.
- Presenter/predictive tests and five retirement cases cover native presenter attachment/dimming, zero dismissal acknowledgment on reversal, exactly one on commitment, drag, outside tap and accessibility dismissal with exactly one scoped release.
- The 177 unit tests, two presenter/predictive cases and all five retirement cases were rerun successfully after the shared navigation compile correction; `*-checkpoint.txt` captures these final runtime runs. `source-sha256.txt` identifies the production source snapshot. Earlier runtime logs are retained for chronology and are superseded by checkpoint logs where present.
- Changed Dart sources were formatted and analyzed without issues. No public API parameters or wire changes belong to this slice.

The direct editor's before state retained light hint colors in dark mode and an emitted black default border. After correction its omitted hint/background match a raw native EditText under the same theme across focus and appearance changes. Explicit purple text, green hint, black border, no border and fill remain overrides; clearing them returns to native defaults without replacing editing objects.

Visual checks: [cold dark](android_material_sheet_2026-11-19/evidence/stock-ownership/after-dark.png), [live light](android_material_sheet_2026-11-19/evidence/stock-ownership/after-light.png), and [dark keyboard](android_material_sheet_2026-11-19/evidence/stock-ownership/after-keyboard.png). Earlier custom-host screenshots in the parent evidence directory are historical before evidence. The stock sheet uses its own measured position and rounded surface; no constant was introduced to reproduce the old top position. The keyboard screenshot also shows the fixture's IME label at zero; it is not evidence of a public MediaQuery IME-inset contract, which this slice does not change.

### Accessory limitation retained by owner decision

Both accessory fields retain a 1002-pixel shared decoration around an 885-pixel editor. The default shared border remains `ff000000` in light and dark, visibly low contrast in dark; the explicit border remains `ffbb3355` and spans the full decoration. These are recorded assertions, not an inferred screenshot result. See accessory-results.txt and the cold-dark image. No accessory default-dark fix is claimed.

The smallest follow-up candidate is to reuse the existing shared native decoration owner with a native default editor drawable, independently validating focused/enabled state propagation and full-width bounds. That mapping needs approval and tests; no new accessory renderer or interaction machinery was introduced here.

### Historical opening-height follow-up (before sizing correction)

The owner requested an additional opening-height comparison after the main checks. No production sizing policy was changed. On the same folded Fold, density 2.4375, the settled initial state was `STATE_COLLAPSED` (4) in every case. All dimensions below are physical pixels.

| Content | Window height | Content height | Sheet height | Screen top | Visible sheet height |
| --- | ---: | ---: | ---: | ---: | ---: |
| Natively full fixture | 2424 | 2365 | 2424 | 548 | 1876 |
| Stock with equivalent full-height content and copied layout parameters | 2424 | 2365 | 2424 | 548 | 1876 |
| Natively 200 logical-pixel body | 2424 | 2365 | 2424 | 548 | 1876 |
| Stock with equivalent Natively short-route viewport and copied parameters | 2424 | 2365 | 2424 | 548 | 1876 |
| Stock 200 logical-pixel child in wrap-content container | 2424 | 487 | 546 | 1878 | 546 |

Correction: the original short fixture used Center, which legitimately expands under bounded constraints. That fixture alone did not prove a wrap defect. A subsequent pre-fix run removed Center and used a direct 200-logical-pixel SizedBox; it still measured 2365 pixels. That valid baseline is retained under content-sizing/direct-short-before*.txt. Stock's earlier 487-pixel result used truncation; the corrected reference uses the same standard nearest-pixel conversion, giving 488 pixels. The historical table above is preserved only as chronology.

### Approved sheet content-sizing correction

The owner approved an Android-sheet-only ADR-0023 amendment before production changes. The native measure-spec offer is now separate from actual visible viewport/insets. Dart receives tight width and finite loose height and returns the ordinary content extent through existing SetFrame. The existing sheet/route NativelyViewGroup hosts return that measured extent to Material. Page/modal/search/iOS tight roots remain unchanged. Content coordinates remain raw; clipping does not reposition content during native movement.

Existing abstractions inspected: NativePresentationRoot/_PresentationLayoutNode, DetachedPresentationChildren, NavigationTransactions measured environments, existing navigation metrics codec, NativelyRouteFragment's generation/readiness and pre-draw publication, NativelyViewGroup measurement and canonical frame application. No new production class, second tree, intrinsic traversal, state machine or gesture owner was added. Natively owns constraint transport and Dart structural extent; Material owns the resulting sheet's opening state, peek, position, drag, settling and inset handling.

Native contract: [Android MeasureSpec](https://developer.android.com/reference/android/view/View.MeasureSpec) defines a bounded maximum independently of a child's measured size. [MDC 1.14 behavior](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/bottomsheet/BottomSheetBehavior.java) measures with native child specs and positions the resulting sheet for its current state. The exact native probe answered the relevant boundary; no further framework survey was necessary.

Wire: navigation metrics envelope v2 adds two finite positive float64 values (offered width/max-height); NATE remains unchanged. v1 page/iOS events retain identical encoding and decoding. Independent Dart bytes and native encoder tests cover the extension, malformed/truncated values and legacy compatibility. An older Dart decoder rejects v2 explicitly. No mutation opcode or C ABI signature was added. Layout and wire specifications record the approved contract.

Final direct short result: content 488 / sheet 547 / top 1877 / visible 547, equal to both matched stock and stock wrap-content. Full result remains content 2365 / sheet 2424 / top 548 / visible 1876, also equal to stock. All initial states remain native COLLAPSED. Expanding content is naturally below the collapsed fold: native drag reveals its lower action, changing state to EXPANDED. Natively action bottom 2326 and stock action bottom 2365 both clear window 2424 minus system region 59. Therefore the former assertion pinning an expanding body's action into its collapsed fold encoded the previous tight-visible-root policy; it was replaced only after the matched native reference proved reachability.

Growth/shrink and keyboard comparison (content / whole sheet / top, physical px):

| Stage | Natively | Stock |
| --- | --- | --- |
| Initial | 586 / 645 / 1779 | 586 / 645 / 1779 |
| Grown | 1122 / 1181 / 1243 | 1122 / 1181 / 1243 |
| Shrunk | 440 / 499 / 1925 | 440 / 499 / 1925 |
| IME visible | 440 / 1259 / 1165 | 440 / 1259 / 1165 |
| Grow with IME | 1122 / 1941 / 483 | 1122 / 1941 / 483 |
| IME hidden | 1122 / 1181 / 1243 | 1122 / 1181 / 1243 |

The window stays 2424; the real IME region is 819 and system region 59. Independent global visible rectangles match MediaQuery height; intersection with the IME region is zero because Material positions content above it. The test explicitly checks that intersection, visible bottom-action clearance, retained Editable/focus/selection, and no height or metrics changes during a 400 ms settled observation after each stage. Ordinary page height is checked against its window. This is bounded stability evidence, not a claim about every application that makes its content depend on MediaQuery size.

The four current public/matched runtime cases pass, including cold dark/live appearance and explicit editor regressions. The updated navigation/layout/wire suite passes 94 cases; the focused 15-case rerun also covers expanding Column/Expanded and finite offer bounds. Final native regression results are recorded in content-sizing evidence. Initial failed upward gestures started in upper sheet padding; the corrected probes use the same visible content-area drag on both hosts, without changing production interaction policy.

Final sizing snapshot: **210 Android unit tests, 94 Dart navigation/layout/wire tests (15 focused cases rerun after the final test addition), and 12 device cases passed**. Device totals comprise four public/matched sizing cases, presenter/predictive/independent-stock three cases, and five retirement cases. The native unit count is 127 host, 45 page navigation, three transaction, three appearance and 32 wire tests. All 12 device cases were rerun after the sizing implementation; earlier sheet runtime results above are historical. Source hashes, exact outputs and compact measured tables are retained under content-sizing. Analysis of changed Dart implementation and fixture files found no issues.

The 67 editor tests were also rerun successfully after sizing, giving **161 distinct Dart tests** across those suites. [Final short-body screenshot](android_material_sheet_2026-11-19/evidence/content-sizing/short-final.png) was inspected after the demonstration build was restored. The device is left at the light-mode demo home with no instrumentation loop running; the temporary sizing scratch directory is removed after compact export.

Flutter API verified: this sizing follow-up adds no Flutter-like constructor or parameter and changes no existing Row/Column/SizedBox algorithm. It uses their existing bounded-constraint semantics. The earlier complete TextField/InputDecoration baseline audit remains applicable; the internal native presentation offer is not a Flutter API compatibility promise. Deferred/not admitted: accessory default-dark border correction, sheet detent/styling APIs, other-platform content sizing and broader physical-device/accessibility acceptance.

### Final environment

Only the existing folded API 37 emulator was used. No simulator/emulator was created or booted. Older physical devices, unfolded/tablet layout and spoken TalkBack remain unverified; invoking the accessibility dismissal action is narrower evidence. Shared navigation edits caused temporary compilation failures, including unresolved UniqueKey references; those are setup failures, not runtime failures, and were resolved by their owner without overwriting that work.

Compact logs and resized screenshots are retained. No Instruments trace, recording or heap dump was created. Temporary acceptance scratch files are removed after export; normal reusable example build outputs remain. Night mode is restored to light and instrumentation is stopped before handoff.
