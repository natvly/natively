# Native circular variants and shared configuration

3 November 2026. **Implemented experimental candidate; acceptance remains incomplete.**
The owner approved the exact ADR-0046 v22 amendment and then explicitly approved
UIKit numeric activity fallback and valid Android styling no-ops. This report
supersedes the earlier UIKit numeric/styling rejection contract in the
[base report](../native_circular_progress_2026-11-03/README.md).
It does not claim the complete progress family or Phase 15 acceptance.

## Implementation inventory

| Existing owner | Implemented extension |
| --- | --- |
| `natively_widgets` | Nullable `androidVariant` and `iosStyle`, two typed enums, complete Dart field/constructor documentation. Public configuration validates input, then normalizes the effective platform configuration before measurement and desired native publication. Same configuration works on both mobile platforms. |
| `natively_layout` | Existing progress metric request/cache identity extended with active selector. UIKit numeric mode/thickness/gap normalize to activity/no geometry override after raw input validation; ineffective values share cache identity. No structural layout algorithm changes. |
| `natively` / `natively_ffi` | Existing service forwards selectors; circular capability 2, mapping 2, NATM/NATR v22 four-byte suffix. Default mapping 1 remains v20. Mixed mappings partition through existing exchange and validate before returning to cache. Mutation ABI 8 and passive AppBar v21 remain unchanged. |
| Android native factory | Real bundled MDC 1.14 Expressive Wavy style metrics/amplitude/wavelength, explicitly selected independently of theme. Native flat/wavy × determinate/indeterminate, progress updates and retained setter updates. Clearing re-resolves the current themed ordinary native profile. |
| UIKit native factory | Actual mutable `UIActivityIndicatorView.style` `.medium` / `.large`, current selected-style default color restoration. Numeric public input still displays native activity; Android styling does not cross the canonical native boundary. |
| Existing AppBar/lifecycle owners | Ordinary body, leading, compact title and passive action hosting continue using the same leaf, slots, fitting, desired updates and native visibility/attachment cleanup. No new AppBar API or spinner, rendering path, animation scheduler or coordinator. |
| Tests/example/docs | Independent byte/native fixtures and real application input tests; separate runnable options entrypoint. [Public platform table](../../CIRCULAR_PROGRESS.md), editor tooltips, repeated [complete API audit](../native_circular_progress_2026-11-03/api-audit.md), ADR, native-host/ABI/capability and supported-surface documentation updated. |

### Existing abstractions inspected

- `CircularProgressIndicator`, private native leaf/Element/layout node, `NativeControl` and native model traits.
- `ProgressIndicatorMeasurementRequest`, configured native context/serial, intrinsic service/cache, FFI encoder/decoder and whole-batch validation.
- `NativelyCircularProgress` factories/configuration on Android/UIKit, detached native fitting and retained native registry association.
- Existing AppBar slot preferred/allocation publication, passive status projection, MaterialToolbar/UIBarButtonItem/native overflow, search/navigation and reload/reset paths.
- Existing platform-specific button/AppBar options, current native MDC resources/setters and UIKit style API.

Reason a new abstraction is necessary:

- Only two typed public enums name independent native choices. The existing progress request/configuration is extended; no second control hierarchy or rendering/hosting owner is necessary.
- A small test binding extends the existing measurement-service test-double pattern to exercise the actual bridge conversion, with an independent literal response fixture.

### Ownership analysis

- **Dart owns:** immutable configuration, application task status, keys and structural constraints/padding.
- **Natively owns:** raw validation, effective platform normalization, capability/record validation, metric keys, retained native association/publication and existing teardown/visibility integration.
- **Native platform owns:** style metrics, fitting information, drawing, animation phase/timing, native toolbar allocation, menu lifetime, interaction and accessibility tree.

Platform requirement being satisfied: MDC's Wavy configuration must be explicit;
UIKit large is a distinct native style with its own metrics. Detached measurement
must agree with mounted controls and must not animate. Native attachment/visibility
continues to govern animation; Dart never replays phase or invents route coverage
as native hidden state.

Why existing ownership is insufficient: the original data fields could not name
these two styles. The approved selector data extension is sufficient; ownership
itself remains appropriate. Shared UIKit fallback normalizes intent before the
existing cache, transport and retained publication owners.

## Public API and compatibility

```dart
const CircularProgressIndicator(
  value: .4,
  color: Color(0xff006699),
  backgroundColor: Color(0xffdddddd),
  strokeWidth: 3,
  trackGap: 2,
  androidVariant: AndroidCircularProgressVariant.wavy,
  iosStyle: IOSActivityIndicatorStyle.large,
  semanticsLabel: 'Uploading',
  semanticsValue: '4 of 10 files',
)
```

Android displays native wavy determinate progress at 40%. UIKit displays a colored
**large native activity indicator**; numeric input never drives visual progress.
Both retain explicit application task accessibility text. No platform checks.
`androidVariant` is an iOS no-op and cannot select large; `iosStyle` is an Android
no-op. Valid track color/thickness/gap are iOS no-ops. NaN/infinity, invalid geometry,
malformed/noncanonical native records, stale context and incompatible hosts still
fail before effects. UIKit's low-level record grammar remains activity-only;
valid public numeric input is normalized before that boundary.

Clearing an active selector restores the current ordinary Android factory or the
existing UIKit medium factory, on the retained object. Supported color/geometry
overrides clear to **current** native defaults. Opposite-platform selectors are
removed before capability checks, metric keys and native desired publication.
Existing omitted-selector calls retain mapping 1/v20 and their previous appearance.
An active explicit choice requires circular capability 2; passive actions require
the independent capability 1. Unknown/missing capabilities reject with guidance.

All supported Android 24+ runtimes use bundled MDC 1.14; UIKit medium/large has
existed since iOS 13, below the iOS 16 floor. There is no new OS boundary requiring
scaling or a drawn fallback. This availability assessment is **not** older-device
execution evidence. macOS progress remains unadmitted.

The separate [runnable example](../../../examples/counter/lib/circular_progress_options_main.dart)
shows every option, numeric/null/clamped input, styling/clear, AppBar composition,
RTL/text scale, removal/reinsertion, navigation/search and passive overflow:

```sh
cd examples/counter
natively run -d EXISTING_APPROVED_DEVICE_ID -t lib/circular_progress_options_main.dart
```

Flutter API verified: complete unnamed 15 / adaptive 14 entries, relevant inherited
and public properties, plus the existing AppBar 34-entry audit. Repeated after
implementation; every entry remains classified in the linked audit.

Flutter baseline: **3.47.2 / Dart 3.13.2**, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`.

Intentional deviations: native fitting/appearance/default colors/geometry/animation
and AX tree; UIKit numeric activity fallback; documented platform styling no-ops;
finite-only input, Android visual quantization, decorative empty labels and textual
application semantic values. Both selectors are **Natively-specific extensions**,
not Flutter `year2023`, constraints, controller or adaptive equivalence. A native
progress-theme subsystem is deferred; linear/custom painters/controllers/adaptive
and UIKit visual determinate circular rendering are not admitted.

## Fresh validation

Point-in-time results; exact logs and compact captures are in [evidence](evidence/).

| Check | Result and actual scope |
| --- | --- |
| Full Dart FFI / layout / widgets | **148 / 309 / 1124 passed.** Includes independent v22 bytes and malformed records, capabilities/unsupported hosts, pre-effect rejection, effective UIKit cache identity, same shared configuration, retained update/clear and passive summary without inferred UIKit percentage. |
| Service bridge | **7 passed**, including native selectors/geometry forwarding, canonical UIKit activity, and invalid later request rejected before another crossing. Two explicit existing test doubles were updated for independent capability fields. |
| Broader `natively` package | **133 passed, 2 failed.** Both failures are `bootstrap retains the published projection when loading restarts before removal publishes on platform 1/2`: expected `Coupled removal changed retained native structure.`, current publication code throws `Unopened replacement must refill the original ordinary slot only.` This slice does not change that publication mechanism or loosen its tests. No all-repository green claim. |
| Focused analysis / format | Widget package and separate example analysis clean; edited Dart formatted and source organization reviewed. |
| Android native JVM | **14 passed**: progress 6, wire 4, neighboring subtree 4, Robolectric SDK 34. This is not an API 34 device run. |
| UIKit native | **13 passed on each existing iOS 26.4 and 27 simulator**: progress 7 plus neighboring subtree 6. Medium/large style changes/clear, independent UIKit fitting, native context/default colors, tight/small/zero bounds, RTL/content categories, attachment/window visibility, no detached animation, wire rejection and passive slots. |
| Android actual application | **1 passed, 32.110 s**, API 36 `emulator-5554`. Real pointer/key/AX input; flat/wavy × both modes, progress clamp/update, identity, explicit styling/clear, L→D→L, RTL/scale, independent XML MDC comparison, constrained toolbar comparisons, detached lifecycle, removal/reinsertion and disabled passive overflow. |
| UIKit actual application | **1 passed, 63.985 s** initial final compatibility run on existing 26.4. Real XCUI input through medium/large/clear, Android selector no-op, numeric/null transitions preserving activity metadata, colors/clear/theme, RTL/scale, reinsertion, native passive menu and navigation. **Final aligned system-appearance rerun: 1 passed, 66.885 s.** Actual OS/window dark and restored light use the existing simulator; all option input checks repeated. |
| Builds | Android application/instrumentation and iOS simulator application built successfully using the separate options entrypoint. No owner Xcode project rewrite. |

The actual Android XML comparison caught an implementation error that unit tests
had missed: [`obtainStyledAttributes` requires sorted attribute IDs](https://developer.android.com/reference/android/content/res/Resources.Theme#obtainStyledAttributes(int,int[])); an unsorted
array retained the flat inset. The production lookup now sorts and resolves by
attribute ID. Final native tests and actual application/reference comparison above
ran **after** that correction. Earlier failed trial logs are not counted as passes.
Other discarded trials exposed test APK resource-ID duplication and input targets
outside the visible window; the independent XML is now linked into the target APK
for the acceptance build, and actual input is restricted to visible native bounds.
No arbitrary production geometry was introduced to satisfy those trials.

## Inspected visual and accessibility evidence

- [MDC pairs](evidence/visuals/mdc-review.jpg): inspected flat/wavy in determinate and indeterminate modes against independently inflated XML/ordinary MDC controls. Shape, native inset/diameter, track and wave amplitude agree. Indeterminate phase remains native-owned; no phase-lock promise.
- [UIKit pairs](evidence/visuals/uikit-review.jpg): inspected medium/large across light, dark and restored light against independently constructed UIKit controls. Native size/default appearance agrees, including native low-contrast gray in the dark reference; no replacement color was supplied to improve a screenshot.
- [Android input board](evidence/visuals/android-input-review.jpg) and [iOS input board](evidence/visuals/ios-input-review.jpg): real application captures, native transition samples, styles, defaults/clear and disabled native overflow. Android samples 180 ms apart and UIKit samples 200 ms apart visibly advance native animation. Complete originals and crop/hash recipes remain retained.
- Android standalone comparisons cover exact/at-most/unbounded offers 0/1/12/48/200. Toolbar native comparison covers flat/wavy × both modes, RTL, scale 1/2 and widths 0/1/100/260/440. UIKit standalone and generic-wrapper AppBar comparisons cover both styles, zero/small offers, widths 100/260/440, RTL and accessibility content size. Existing padding/constraint-order oracle is reused separately.
- Finite AppBar title allocation can clip a nonflex Row containing text and progress; the overflow capture discloses this. The RTL/large-text body scrolls beyond the viewport. No font shrinking, arbitrary fallback geometry or hidden failing image conceals it. ADR-0045's accepted transient-refit contract is preserved; broader arbitrary-composition persistent-clipping acceptance remains open.
- The fixture's local Theme changes native control traits/default colors, not OS window surface ownership. Its initial dark application capture therefore shows low contrast on a light iOS surface. Independent references use a real dark window. The final rerun aligns actual OS/window appearance, restores light afterward and supplies the current input board. The earlier local-theme-only capture is retained as `options-ios-local-theme-only-dark.png`; it is not claimed as aligned dark-window acceptance.

UIKit native tests assert absent `accessibilityValue` when no explicit application
value is supplied. XCUI can expose native activity-state metadata `0`; the numeric
input test verifies that this metadata stays unchanged, rather than incorrectly
asserting the entire XCUI value must be nil. Explicit `Step 5` remains task text,
not a claim of visual UIKit percentage completion.

Passive slots have no backing button/target/action/gesture. Disabled native menu
rows retain readable summaries. Actual Android ACTION_CLICK and Enter leave count
zero; UIKit pointer activation leaves count zero. Android native menu containers
can advertise clickable/action metadata even while disabled; this is disclosed,
not replaced by a fake actionable item. Reused actual TalkBack traversal/double-tap
and UIKit pointer/Return checks are listed below. No exact disabled-row VoiceOver
failure has been established; there is no invented failure or substitute mapping.

Native open-menu lifetime remains unchanged: Android can update an open row;
UIKit retains its opening summary snapshot until the menu is reopened. Status
updates do not fabricate a callback or force a native menu to reopen.

## Reused evidence and precise remaining gaps

Reused from the [base report](../native_circular_progress_2026-11-03/README.md):

- **2 pinned Flutter oracle tests passed** earlier this session for finite clamp/numeric semantics, empty label, keyed State/removal, directional padding outside constraints and parent bounds. Those semantics are unchanged; selectors and UIKit activity are explicit native deviations, not new Flutter claims.
- Android actual input 8-test run, actual installed TalkBack readable status/double-tap inert, UIKit actual input/status snapshot/reopen/current callbacks/enabled/search, settled native visibility through navigation/search, and actual Flutter Zero VM reload/restart on both platforms.
- Accepted ADR-0045 generic slot identity/publication, native wrapper allocation and transient refit ownership. Existing macOS native production build; macOS progress remains capability 0.

These are reused, not fresh option-specific VM/VoiceOver/transition evidence.
Fresh option tests establish retained style/mode updates, removal/reinsertion and
native animation samples; no reload/restart mechanism was changed.

Remaining acceptance gaps:

1. **Physical VoiceOver** traversal/readability, updates and activation of disabled UIKit status rows. No physical-device authorization. If an authorized check finds skipped/unreadable rows, report the exact failure for a bounded owner mapping decision before admission; do not add an enabled fake item/custom menu.
2. **Older supported runtimes:** no actual iOS 16–25 or Android 24–35 execution. Existing approved devices are 26.4/27 and API 36; SDK 34 Robolectric is separate evidence. No new devices/clones were created.
3. **Option-specific VM reload/restart and broader transient motion/refit:** base runtime evidence is reused; this run does not profile every transition frame through search/navigation/overflow or prove arbitrary compositions never clip.
4. **Live Dev application consumer:** canonical FFI intent is tested; no executable separate Live Dev application validation is claimed.
5. **Broader package tests:** the two publication expectation failures above remain unresolved in concurrent work.

Acceptance verdict: **the approved implementation is present and focused checks
pass; final admission remains incomplete and the surface stays experimental.**
No complete progress-family or Phase 15 acceptance claim.

## Preservation and reproduction

Used the current shared repository; no new branch/worktree, staging, commit or push.
`icon_button.dart`, the owner's Xcode project changes, sample application and
migration-owned tooling/packaging files were not edited by this follow-up. Existing
concurrent edits remain. Separate fixtures only; no Python, physical devices or
simulator/emulator/automatic test clone creation.

See [reproduction notes and retained drivers](reference/README.md). Native tests
used explicit existing simulator IDs and `-parallel-testing-enabled NO`.
Artifact/source manifests record this candidate, not a commit or whole-tree ownership.
