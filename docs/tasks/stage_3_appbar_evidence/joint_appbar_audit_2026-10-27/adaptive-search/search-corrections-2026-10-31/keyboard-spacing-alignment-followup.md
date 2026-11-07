> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# Keyboard policy, owner spacing and inline alignment follow-up — 31 October 2026

> **Superseded in part (2026-11-01):** results here for the iOS appBar+field
> title-view entry describe a mapping that has since been retired; iOS now maps
> that combination to the separate-row field. See the ADR-0044 amendment
> "Retire the iOS inline search field". Other results are unaffected.


This continues the owner’s three-part request and records the subsequent explicit
approval of ADR-0017’s interactive option, Android fallback and independent
capability. It supersedes the preceding report’s statement that no interactive
option is admitted. Historical failures and reports are retained.

## Verdict

| Item | Result and qualification |
| --- | --- |
| Three keyboard policies | Implemented through existing scroll/capability owners. Real manual, immediate and interactive-mode input passed on iOS 26.4/27.0; Android’s approved immediate fallback passed. Recorded partial iOS drags visibly move the software keyboard. A single continuous down-then-up reversal remains unverified; do not infer cancellation acceptance from an enum assertion or separate gestures. |
| Owner example’s results spacing | Ran the actual owner source without editing it on both runtimes, including the original MediaQuery padding and subsequent concurrent owner revisions. The measured top clearance follows the native results safe area plus application row padding, not duplicated native list insets. No accumulation across three retained reopen cycles was established. Bottom clearance of 34 points with the final row visible was verified on 26.4. No new padding/offset compensation was warranted. This does not establish that every white region in every owner recording has been explained. |
| Default-size inline field alignment | Corrected with the existing UISearchBar delegate’s public `.topAttached` position hint for the inline entry only. Default field y=66, height=44 now matches neighboring native controls; the former automatic position placed it at y=72. No Dart geometry or offsets. Native regression fails before and passes after on both runtimes. |
| Larger text, appearance and RTL | Focused input, opening/closing, submission and current callbacks passed. Inspected light/dark AXL comparisons show a remaining 26.4 field-background difference between the two application contexts; full visual equivalence is **not** accepted. Local RTL content was exercised, but a completely mirrored navigation-bar hierarchy was not demonstrated. |
| Complete search / Phase 15 | Open. Entry reconfiguration remains separately proposed, not implemented. No broader acceptance claim. |

## Public API, compatibility and mappings

```dart
ListView(
  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.interactive,
  children: const [SizedBox(height: 1200)],
)
```

Use `.manual` (the unchanged default) for no scroll-triggered dismissal;
`.onDrag` for immediate native dismissal once a real drag begins; `.interactive`
for UIKit’s reversible keyboard-following drag. The same option applies through
ordinary SingleChildScrollView and lazy ListView/GridView scroll owners, including
application search results. Android deliberately maps interactive to its existing
immediate-on-drag IME hide path; it does not emulate UIKit cancellation.

Migration: an application that relied on the earlier incorrect `.onDrag` →
UIKit `.interactive` mapping must request `.interactive` explicitly. The admitted
`.onDrag` mapping remains immediate. Omitting the option still means manual.

Property values remain 0=manual, 1=onDrag, with 2=interactive added under independent
`scrollKeyboardDismissal: 1`. Missing or unknown capability rejects the explicit
new value before publication. Existing hosts’ 0…1 validation rejects 2; no support
is inferred from OS/search/ABI version. FFI uses optional
`natively_ios_scroll_keyboard_dismissal_version` /
`natively_android_scroll_keyboard_dismissal_version` exports, missing → 0. The
existing platform-neutral context carries the same capability through the service
and Dev-facing configuration owner. ABI 8 bytes, opcodes and events are unchanged.
Tests establish capability and codec/service behavior; **no live Dev execution was
performed or claimed**.

Flutter API verified: the pinned ScrollView/SingleChildScrollView audit is retained
and updated; Flutter’s enum contains manual/onDrag only. The third value is an
intentional Natively extension. Flutter baseline: 3.47.2. Intentional deviations:
UIKit interactive extension and documented Android fallback; search itself remains
an experimental Natively extension. No claim of complete Flutter equivalence.

## Concrete changes in this continuation

This inventory is limited to this follow-up, not every dirty file in the checkout.

- `packages/natively_widgets/lib/src/scroll_view.dart`: explicit enum value.
- `single_child_scroll_view.dart`, `lazy_viewport.dart`: translate all three values
  through the existing generic native property.
- `native_control.dart`: explicit capability admission for value 2.
- `packages/natively/lib/natively.dart`: export the enum to normal applications.
- `packages/natively_layout/lib/src/intrinsic_measurement.dart`: optional context
  capability, including equality/hash identity; not a new layout dependency.
- `packages/natively_ffi/lib/src/transport/{bindings,ffi_measurement_transport}.dart`:
  optional native capability query; `packages/natively/lib/src/ffi_measurement_service.dart`:
  existing context forwarding. Existing fake hosts carry the same field.
- `native/ios/Sources/NativelyIos/NativelyIosHost.swift`: native mapping 0/1/2,
  validation, clearing and capability export. The preceding accepted local keyboard
  environment-refresh fix is preserved.
- `native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt`,
  `NativelyScrollView.kt`, and `native/android/src/main/cpp/natively_android_jni.cpp`:
  0…2 validation, approved existing drag fallback and capability advertisement.
- `native/ios/Sources/NativelyIos/NativelyAppBarSearch.swift`: inline-entry bar
  position; presented editor retains automatic `.any` position.
- Focused tests: `packages/natively_widgets/test/keyboard_dismissal_test.dart`,
  `packages/natively/test/keyboard_dismissal_export_test.dart`, existing FFI/service
  tests, `native/ios/Tests/NativelyIosTests/{NativelyIosTests,NativelyAppBarSearchTests}.swift`,
  Android `NativelyAndroidHostTest.kt`. Retained update/clearing, missing/unknown
  capability and malformed atomic rejection are covered.
- `examples/counter/lib/search_entry_acceptance.dart`: dedicated fixture uses the
  same house/plus symbols as the independent native comparison; owner example is
  untouched. Disposable keyboard fixture and drivers are retained as evidence.
- Normative updates: ADR-0017 approval, `TEXT_INPUT`, `SUPPORTED_SURFACE`,
  `API_FIDELITY`, `PLATFORM_CAPABILITIES`, `FFI_ABI`; this evidence follow-up.

## Owner example: geometry and retained reopening

Actual source was imported by a separate application entry point, not replaced by
the passing fixture. The owner revised it concurrently. Runs before and after
those revisions are distinguished; no stale snapshot was written back.

For the large Chats/subtitle configuration with requested top/bottom padding:

- Results bounds and retained presentation root: 440 × 956 points.
- Native safe area: top 187.333, bottom 34; the search-local Dart environment
  receives the same values. Under native collapsed chrome the top sample is 116.
- Software keyboard intersection: 345 on 26.4, 347 on 27.0. Dart viewInsets carries
  it; padding.bottom becomes zero while viewPadding.bottom remains 34.
- Results UIScrollView contentInset and adjustedContentInset are both zero, with
  `.never`; the owner’s explicit padding is therefore not added twice by UIKit.
- Active field bottom approximately 106 versus row-0 top 187.333 gives 81.333
  points of chrome clearance, followed by the row’s internal 20-point padding.
- Originating page adjusted top inset 187.333/offset −187.333 is a different scroll
  view, not another inset applied to results.
- Three retained reopen cycles did not demonstrate increasing space. The existing
  search-local keyboard-environment correction remains necessary and unchanged.

[Selected Dart samples](excerpts/followup-owner-dart-geometry.log),
[native sample](excerpts/followup-owner-geometry.log), and
[26.4 final-row/bottom capture](captures/followup-owner-bottom26.jpg).
The successful bottom run has content height 8150, viewport 956 and offset 7194;
the last item is visible above the 34-point bottom clearance. The earlier 27.0
bottom attempt did not settle and is excluded from bottom-acceptance claims.

The subsequently edited owner configuration is titleless/inline with 50 rows. A
test expected the last row to remain hittable after reopening; that expectation
failed on both runtimes. An independent retained UIKit UIScrollView also resets
its position on reopening on 26.4. The test expectation was not justified by
retained State alone. No production offset replay was added. Before closing, the
owner’s last row was visible. After reopen and the same keyboard-hide drag, the
owner results reported content height 8096 and offset 273.333, with row 6 visible.
The independent comparison is observational evidence, not a promise that every
native retained scroll position is invariant. Fresh independent reset comparison
on 27.0 was not performed.

## Alignment, input and visual findings

The independent native probe varied only the public bar-position hint. `.any`
yielded an inline field at y=72, height=44; `.topAttached` yielded y=66, height=44
alongside controls at y=66. Native intrinsic height changed from 64 to 63. The
correction supplies this hint to the existing entryBar; it does not modify the
presented controller’s search bar or structural sizing.

The permanent native regression fails on the preceding source with two missing
position assertions, then passes on 26.4 and 27.0. Its properties protect the
verified mapping; real scene-backed input/visual comparisons supply the geometry
evidence separately.

[Light AXL comparison](captures/followup-light-alignment.jpg) and
[dark AXL comparison](captures/followup-dark-alignment.jpg) show native reference
left and Dart application right. These are settled post-dismissal frames, avoiding
initial titleView allocation transients. Real keys, mandatory keyboard Search,
result activation, Home/New callbacks and reopening passed in both applications.
Dark comparisons use system dark in both, not only a Dart-local Theme.

At accessibility extra-large text, UIKit itself differs between runtimes: the
26.4 reference has controls y≈74.3/h36 and field y66/h52; the 27.0 reference has
controls y66/h36 and field y66/h52. Do not compensate for this legitimate native
contextual geometry. The 26.4 Dart field lacks the pill visible in the reference
in these larger-text captures; 27.0 surfaces are much closer. The origin body/
backdrop differs (native table versus Dart fixture controls), and the disposable
reference’s attached mode also positions its presented search bar. This comparison
does **not** isolate the background cause or prove full active-presentation visual
parity. No arbitrary search background was introduced to conceal it.

RTL content/direction configuration was tested with larger text, but the native
navigation item order remained Home-left/New-right. Global mirrored navigation-bar
RTL acceptance remains unverified. Android inline light/dark input evidence from
the immediately preceding correction is reused; this continuation changes no
Android search placement.

## Fresh tests and real input

| Check | Result |
| --- | --- |
| Widgets keyboard + scroll API audit | 15 passing. |
| FFI capability tests | 19 passing. |
| Umbrella export + measurement service | 7 passing. |
| Existing search lifecycle suite | 28 passing; disposal/retention reused without changing their owners. |
| iOS focused native mapping/alignment | 2 passing on each of 26.4 and 27.0. |
| Android focused native keyboard regression | Passing Gradle/Robolectric run. Malformed policy rejects before effects and valid recovery is exercised. |
| iOS full-Dart and independent UIKit policies | 2 UI tests per runtime pass; manual short drag retains keyboard, completed onDrag/interactive drags hide it. Ordinary and search lists covered. |
| iOS partial interactive input | Dart and UIKit pass on each runtime with a visibly present software keyboard. 26.4 top=655, drag y535→670; 27.0 top=653, drag y533→668. Frames show keyboard following the finger. Release hides it in both native and Dart under this downward input. Reopen and submit remain usable. |
| Android real input | API 37, hardware Metal GPU, debug FFI: manual keeps IME, onDrag/interactive hide it in ordinary and search scrolls; query `report` survives. [Recorded results](excerpts/followup-android-policy-results.json). |
| Inline comparison | Native and Dart light/AXL and system-dark/AXL focused runs pass on both runtimes; transitions and settled crops inspected. Visual qualifications above remain. |
| Formatting/analyzer | 12 formatted files unchanged; scoped analyzer reports six existing unrelated native_control warnings/information items. No whole-repository-green claim. |

The iOS simulator builds are debug/FFI, iPhone 17 Pro Max (26.4) and iPhone 18 Pro
Max (27.0), 440 × 956. These are behavior observations, not performance or physical
device claims. Selected results including red assertions are in
[validation excerpts](excerpts/followup-validation.txt).

A continuous downward-then-upward drag with the finger held is not produced by the
available straight-path public UI-test gesture. Separate release/restart gestures
would not establish UIKit cancellation. This exact live check remains open; native
`.interactive` configuration and partial following do not substitute for it.

## Failed or invalid setups retained

- `alignment-failing.log`: genuine red pre-correction assertions; later diagnostic
  collection timed out separately. Not a production navigation timeout.
- Initial partial test expected a downward release to preserve the keyboard. The
  independent UIKit control also hides it, invalidating that expectation.
- `partial27-confirmed.log`: native reference passed; Dart software keyboard was
  not visibly present. `partial27-editor-input.log` likewise had an offscreen frame
  and is excluded. Corrected driver uses actual public on-screen key coordinates;
  `partial27-visible-keyboard.log` passes with a real keyboard and inspected motion.
- Owner retained-offset assertion failed before independent UIKit showed the
  expectation was unsupported. Failed owner runs are retained, not renamed green.
- Early dark fixture only changed its local Theme; native inherited system light.
  Final system-dark native/Dart runs replace it for dark comparison claims.

## Reproduction, ownership and preservation

[UIKit source](sources/FollowupUIKitReference.swift),
[UI driver](sources/FollowupControlTests.swift),
[inline Dart fixture](sources/followup_search_entry_acceptance.dart.txt),
[keyboard fixture](sources/followup_keyboard_policy_acceptance.dart.txt), and
Android driver (`dart run tool/evidence/android.dart policy EMULATOR OUTPUT`) retain the concrete
reproductions. Use the existing separate scene-based Control target and search
acceptance application. Select `testKeyboardPolicies`,
`testKeyboardPoliciesReference`, `testInteractivePartialDart`,
`testInteractivePartialReference`, `testDartEntries`,
`testDartInlineRTLAndLargerText`, `testNativeOptions`, or
`testDirectNativeRetainedOffset` as appropriate. Match system appearance and text
category explicitly. The native attached probe is comparison evidence, not code to
copy into production.

[Disposable metrics patch](sources/followup-disposable-metrics.patch) was retained
before restoring only the separate SDK copies to current repository sources.
No production trace instrumentation remains. Full logs, xcresults, exports and raw
movies are **local artifacts, not included in Git**, under
`/tmp/natively-search-followup-20261031/`, plus the existing Control project under
`/tmp/natively-search-entry-review-20261031/ios/`. They include
`partial26-confirmed.mov`, `partial27-visible-keyboard.mov`, owner runs,
`policy26/27-matched` logs and `system-dark-native/dart26/27` results. Compact
captures, reproducible sources and selected excerpts alone are in this package.
All original owner recordings were preserved; no physical device was operated.

Existing abstractions inspected:
- Ordinary/lazy native scroll property projection and whole-batch validation.
- Measurement-context capability service, optional FFI bindings and fake hosts.
- Existing UISearchBar delegate, entry fitting and UIKit presentation owner.
- Search-local environment sampling, presentation root, Scaffold and native scroll insets.
- Existing result lifecycle/reconciliation and input-test infrastructure.

Reason a new abstraction is necessary: none. One approved enum value and independent
capability extend existing owners. No renderer, queue, timer, gesture owner or
coordination mechanism was added.

Ownership analysis:
- Dart owns explicit policy, application padding/content and structural constraints.
- Natively owns validated translation, capability admission and local environment delivery.
- UIKit/Android own keyboard gestures, native insets, bar fitting and search presentation.
- Platform requirement being satisfied: UIKit has separate immediate and interactive
  modes; a navigation-attached UISearchBar can describe its position publicly.
- Why existing ownership was insufficient: it was sufficient; the previous API lacked
  an explicit choice and the inline entry omitted its native positioning hint.

Protected example initial hash:
`ef0d81d587334d712d9f1c3652d122d5db1fe09788365d1dc7a340d803015059`.
The compiled latest owner run used
`916be0bf3bdb425c2d389267226a6d83aed54ad43e862d5cacd687788fe72685`;
subsequent observed owner revision:
`cd79c736806c613ff9f50524136f2e0497c15fbcdeaa60a24dd314bec5ce6df9`.
Those are concurrent owner edits, preserved without restoration. Xcode project
remains `cd44e4a5524b9c12a4ee318c36577da3efa1efea2fb10227773ea8a2eabb5aa7`.
No staging, commit or push. ABI/publication/navigation semantics unchanged.

Remaining: continuous interactive reversal input, the contextual larger-text 26.4
surface comparison and global RTL verification above. Entry hot-reload guard remains
an independent, unapproved reconfiguration proposal. Older runtime and broader
search acceptance are not claimed; Phase 15 remains open.

## Source packaging note — 3 November 2026

The linked `.dart.txt` sources preserve the recorded Dart bytes. Copy their
contents to the `.dart` destination when reproducing. Historical manifest entries
retain their original paths and hashes; the [supplementary migration manifest and
validation](../../../../dart_analysis_2026-11-03/README.md) explicitly resolve them. Recorded native evidence was
not regenerated.
