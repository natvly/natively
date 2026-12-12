# Shared AppBar button hosting — implementation acceptance

Reopened acceptance: [mixed-button review and correction](reacceptance.md)
supersedes visual-acceptance implications below. The constructor table records
functional hosting, not approved default toolbar appearance or usable crowded
capacity. Default TextButton.icon presentation and crowded Android hit regions
remain open.

Date: 2026-10-25. Source baseline: `c437785`, with the pre-existing ADR/evidence
work and owner example preserved. Results below apply to the uncommitted hosting
implementation, not to that baseline alone. Phase 15 remains open.

This checkpoint supersedes the earlier implementation-paused status in this
folder. Owner approval admits both slots, two-mode native hosting, constrained
per-control native fitting and hosting capability v1. It rejects aggregate
capacity-admission machinery. The prior fitting and overflow probes are reused;
no new exploratory capacity matrix was run.

## Support and mapping

| Existing constructor | leading | actions | Mapping |
| --- | --- | --- | --- |
| Button | verified | verified | Existing generic native button factory |
| TextButton | verified | verified | Existing configured text button |
| TextButton.icon | verified | verified | Existing image/title configuration |
| IconButton | verified | verified | System item when representable; configured control when needed |
| IconButton.filled | verified | verified | Existing configured icon button |
| IconButton.filledTonal | verified | verified | Existing configured icon button |
| IconButton.outlined | verified | verified | Existing configured icon button |

These are today's constructors, not a permanent constructor whitelist. AppBar
uses the shared mounted configuration/content/event path. Rich title runs,
image/title content and admitted component wrappers keep their existing grammar;
this does not admit arbitrary toolbar widget trees or new button families.

On iOS the retained UIBarButtonItem hosts the existing UIButton when a system
item cannot represent the supported configuration. Custom controls have no
bar-item target/action, avoiding duplicate primary activation. Explicit native
group menu representations refresh the semantic label, image, enabled/selected
state and current primary callback. A missing onPressed disables the menu entry,
even if the visible control admits another interaction such as long press.
UIKit owns placement, visibility and overflow. Menu entries use native menu
appearance: custom backgrounds, attributed/composed visual arrangement, hover,
focus, long press and pressed-state transitions do not carry into the menu.
IOSBarItemStyle remains a system-item configuration; incompatible control-only
styling plus IOSBarItemStyle fails explicitly.

On Android the existing Button/MaterialButton is a Toolbar MenuItem actionView,
or a single explicit-leading Toolbar child. Finite native fitting dimensions
are installed in Toolbar layout parameters before placement, avoiding the
observed zero-width action. Ordinary system icons keep the existing menu and
navigation-icon path. No Android overflow subsystem or scrolling change is added.

Dart owns composition, keys, requested constraints and configuration. The native
button owns internal content layout, intrinsic fitting and interaction. UIKit/
Toolbar owns outer placement. There is no combined-width allocator. Native
intrinsic bounds do not promise complete glyph-ink containment at every width
or text scale. Default text-control bounds can be shorter than 44 pt; this work
does not claim a universal automatic 44 pt allocation. Explicit minimum sizing
is tested independently (44 pt iOS; 48 dp Android).

Explicit leading invokes only its callback. Removing it restores the existing
implied back/up control; suppressing implication removes that control. Existing
navigation guards and route identity are unchanged.

The optional native `app_bar_button_abi_version` export reports v1. Absent/unknown
capability fails expanded admission before transport; old system-icon admission
continues. No existing measurement-record bytes or mutation opcode change.

## Actual validation

| Check | Result |
| --- | --- |
| natively_widgets full suite | 979 passed |
| natively, natively_ffi, natively_layout and root test/tool combined | 546 passed |
| Focused AppBar test file | 118 passed before the final full widget run |
| Root test/tool fresh rerun | 34 passed (overlaps the combined count) |
| Changed Dart packages and new acceptance fixture analysis | No issues |
| Architecture / repository hygiene | 12 packages / 6 suites, zero violations |
| iOS 27.0 full native suite | 158 tests, 1 skipped, 0 failures; 24.441 s |
| iOS 26.4 full native suite | 158 tests, 1 skipped, 0 failures; 19.671 s |
| Android host unit suite | 233 tests, 0 failures/errors/skips |
| iOS 27.0 hosted-button real-touch flow | 1 passed; 139.468 s |
| iOS 26.4 hosted-button real-touch flow | 1 passed; 138.388 s |
| iOS 27.0 real overflow flow | 1 passed; 25.837 s |
| iOS 26.4 real overflow flow | 1 passed; 24.481 s |
| Pixel_9_Pro_Fold instrumentation | 1 passed; 13.031 s |

[27.0 native/live excerpt](implementation-ios27.excerpt.log),
[26.4 native/live excerpt](implementation-ios264.excerpt.log),
[Android excerpt](implementation-android.excerpt.log),
[Dart/boundary excerpt](implementation-dart.excerpt.log).

The live flows exercise all seven constructors in both slots, mixed system and
configured actions, actual attachment/visible bounds, non-overlap on iOS,
positive allocated bounds, real coordinate taps, disabled accessibility state,
callback replacement with exact counts, RTL, system/control/system transitions,
and explicit/implied/no-leading transitions. Android compares visible and
allocated bounds with one-pixel rounding tolerance. Native tests additionally
assert retained item/control identity across configuration and keyed reorder,
removal, menu metadata refresh and rejection without partial application.
Dart tests cover both platforms, capability absence/unknown values, composed rich
image/title content, callbacks for press/long press/hover/focus, frameless item
projection, supported style emission and grouping validation. Existing full
suites cover standalone controls and their constraints.

The live disabled-state assertion exposed a real accessibility defect: UIButton
could reject input while retaining an enabled accessibility trait. The native
regression failed before correction, then passed. Configured buttons now keep
that trait synchronized with enabled state, including after initial configuration.

One initial iOS 26.4 combined test selection selected zero tests; it is excluded.
The separate named flows in the table actually executed. Earlier failed fixture
iterations are not passes. The final native suites and live flows above contain
no failures; the one native skip is retained, not called a pass.

## Reproduction and retained sources

Use `examples/counter/lib/app_bar_button_hosting_acceptance.dart`, not the owner's
`icon_button.dart`. Build with the pinned Flutter Zero runtime and the example's
normal simulator integration. On iOS, run ControlTests.testNativelyHostedButtons
and ControlTests.testNativelyHostedButtonOverflow **separately**, selecting the
matching built app. The permanent driver is
`tool/ios_navigation_control/ControlTests.swift`.

On Android, build the app/test APKs with Java 17 and the acceptance entrypoint,
then run `com.natively.android.AppBarButtonHostingAcceptanceTest` using
`adb -s emulator-5554 shell am instrument -w -e class ...
com.natively.counter.test/androidx.test.runner.AndroidJUnitRunner`.
The test source is retained beside the existing example instrumentation.
These new fixture-specific drivers were run directly; this checkpoint does not
claim they have been wired into hosted CI fixture selection.

Full native iOS checks use scheme NativelyIos under native/ios with parallel
testing disabled. Runtime evidence is iOS 26.4 and 27.0 only. Android evidence
uses the Pixel_9_Pro_Fold AVD only. No physical phone was operated.

## Limits and remaining acceptance

- Prior narrow-width/large-text observations remain applicable: UIKit can move
  custom actions into overflow and can truncate labels. No promise that every
  requested control stays simultaneously visible or that every glyph fits.
- No exhaustive style × width × scale × grouping × runtime visual matrix or
  new full VoiceOver/TalkBack traversal was performed. Rich composition and
  focus/hover/long-press routing have automated configuration/event coverage;
  those are not claims of every physical interaction tested end to end.
- No expanded large-title/sheet/fold-posture/IME acceptance matrix was rerun.
  The existing paths and passing suites are reused; broader gates stay open.
- Menu representation intentionally expresses the primary action, not every
  custom-control visual/interaction semantic. Android overflow is not expanded.
- No Phase 15 completion, hosted CI pass, identical Flutter rendering, or support
  for missing button families/arbitrary toolbar content is claimed.

Existing abstractions inspected: mounted button-content projection, shared
configured-button measurement/factories, retained native bar-item model,
configuration validation, native event registration, toolbar placement and iOS
group projection. These are extended. No parallel renderer, aggregate allocator,
new navigation coordinator or constructor-specific hosting capability is added.

Flutter API verified: existing AppBar and implemented button audits were reused
and updated against pinned Flutter 3.47.2. Button is Natively-specific. Intentional
deviations: actions/leading admit the existing button-content grammar rather
than arbitrary Flutter widgets; outer geometry is native-owned; UIKit overflow
adapts to a semantic primary menu action. The authoritative tables remain in
API_FIDELITY and SUPPORTED_SURFACE.

Raw build logs are local-only under /tmp and are not included in Git. This folder
retains only named excerpts and the earlier concise probe sources/captures.
