# Mixed AppBar button reacceptance — 25 October 2026

This supersedes visual-acceptance implications in `implementation.md`. The prior
seven-constructor runs establish functional hosting, not satisfactory default
toolbar appearance or universal usable capacity. Phase 15 stays open.

## Confirmed regression and correction

When any custom control participated, the host put neighboring items into one
`UIBarButtonItemGroup`. Independent UIKit controls reproduce the loss of a
prominent item's fill in that group: the green fill becomes green glyph tint.
Splitting the prominent item into its own native group restores its fill. See
[flat reference](reference264-flat.png) and [isolated reference](reference264-isolated.png).
This also respects an explicit `sharesBackground: false` request. No colors,
glass backgrounds or button shapes are drawn by Natively.

The production correction partitions custom-hosting groups around those explicit
isolation requests. Existing explicit group validation still applies. Removing
the last custom control clears the custom menu groups before projecting ordinary
items; otherwise retained item identity alone misses that mode transition.

The permanent native regression extends
`testHostedButtonsUseSharedConfigurationRetainControlsAndRefreshMenus`. It asserts
singleton grouping, prominent style and green tint, then removal of custom
controls, retained item identity, removal of menu representations and clearing
back to plain/shared/default tint. The new expectations failed before the fix:
[red excerpt](reacceptance-native-red.excerpt.log).

## Real input and appearance

The disposable [mixed fixture](mixed-appearance-fixture.dart.txt) reproduces
camera, TextButton.icon Add, and prominent green plus without editing the owner's
example. On both runtimes, each action had one accessible target and was hittable.
Three taps yielded Counts 1/1/1; RTL plus yielded 1/1/2; removing Add and tapping
plus yielded 1/1/3; restoring Add and tapping it yielded 1/2/3. Captures:
[iOS 27 LTR](reacceptance-mixed27.png), [iOS 26.4 RTL](reacceptance-mixed264-rtl.png).
These checks prove the targeted configuration and primary callbacks, not complete
accessibility, glyph-ink containment or arbitrary crowded layouts.

| Fresh check | iOS 27.0 | iOS 26.4 |
| --- | --- | --- |
| Full NativelyIos suite | 158 tests, 1 skipped, 0 failures; 21.952 s | 158 tests, 1 skipped, 0 failures; 21.660 s |
| Real mixed-action input | 1 test, 0 failures; 20.748 s | 1 test, 0 failures; 20.535 s |

Named suite/input excerpts are retained in this folder. Earlier passing seven-
constructor, leading/navigation and overflow runs were reused rather than repeated.
The restoration tool check passed 34 tests.

## Remaining default appearance and API gap

The mixed capture still shows Add as a blue standalone-style control. This is
**not visually accepted** as the default toolbar image-and-text presentation.
The shared factory currently configures the text-button family through the
legacy UIButton path, whereas the icon family uses UIButton.Configuration.
TextButton also lacks the explicit iOS configuration available to IconButton.

A title+image UIBarButtonItem and SwiftUI Button(title:systemImage:) showed only
the image in the tested toolbar context; substituting either would silently lose
the requested visible text. A SwiftUI explicit Image+Text HStack did retain both,
with native toolbar styling: [reference](reference27-swiftui.png). A public UIKit
glass configured control also styled text/image natively, but introduced its own
capsule inside the group's glass; this is not proof of identical presentation.
The proposed shared API and remaining default-context mapping are specified in
ADR-0038 for owner review. No speculative public API was implemented.

Independent color probes on iOS 27.0 distinguish representations:

- On configured prominentGlass UIButton, base foreground/background colors gave
  white text and green fill, but the symbol remained black. An image-color
  transformer alone did not change that observation.
- The public `UIImage.withTintColor(_:renderingMode: .alwaysOriginal)` path gave
  a white symbol as well: [capture](reference27-explicit-colors.png),
  [test excerpt](reacceptance-originalcolor27b.excerpt.log). This is proposal
  evidence, not a production color fix or verification of every appearance/state.
- Glass did not reproduce the same explicit green background through
  baseBackgroundColor. Do not promise a literal custom fill on every glass factory.
- The system prominent UIBarButtonItem still has system-chosen glyph contrast.
  Its existing rejection is a restriction of that representation, not a universal
  UIKit ban on separate foreground/background choices.

## Crowded Android check: failed usable-capacity acceptance

Pixel_9_Pro_Fold, explicit emulator-5554, physical viewport 1080 x 2424 pixels,
density 390 (about 443 dp wide), existing hosting acceptance fixture, no display
override. Toggle overflow adds four text actions, retaining SHOW_AS_ACTION_ALWAYS.

Native hierarchy showed Action 0 at x=39..163 and Lead 0 at x=39..140, overlapping
at y=162..279. System Add narrowed from 117 to 57 physical pixels. Tapping the
action's center (101,220), then System Add (1051,220), produced Counts **1/0/1**:
the leading button received the first press. [Capture](android-crowded.png) and
[before/after hierarchy excerpts](android-crowded-observations.txt) retain the
failure. Positive frames and a working center tap elsewhere do not establish
usable hit regions or label containment.

This is a concrete limitation of the current mapping/policy, not evidence that
Android cannot host these controls. No aggregate capacity allocator, font shrink,
silent removal or new overflow policy was added. Narrow crowded Android acceptance
remains open and needs a separately specified native policy correction.

## Reproduction, restoration and limits

[Disposable Control patch](reacceptance-probe.patch) is relative to the existing
Control files at task start, which already contained hosting acceptance work.
Build the mixed fixture using the pinned Flutter Zero runtime; run
ControlTests/testMixedAppearanceCorrectionProbe with the example bundle identity.
For the independent reference run testHostingAppearanceProbe. Its final retained
case uses isolated prominentGlass with explicit colors and an original-color
image; earlier flat/glass variants are described above, not all enabled in that
final loop. testHostingSwiftUIProbe uses the explicit HStack reference.

Temporary Control files were restored byte-for-byte to their task-start backups;
the disposable example fixture was removed. The current owner example was left
in place; it differs from the initial snapshot by removal of an empty iOS style
argument. It was not overwritten with that older snapshot. Full logs/xcresults
remain local under `/tmp/natively-hosting-reacceptance/`, not included in Git.
No physical iPhone, simulator creation, scrolling change, staging, commit or push.

Open: shared-style approval and implementation, final default image-and-text
toolbar mapping, crowded Android policy, open-menu metadata refresh/removal
observation, comprehensive narrow/large-text hit/ink coverage and owner visual
acceptance. Existing tests for label/state/event updates, keyed identity, explicit
leading and automatic navigation remain useful functional evidence; they do not
close these visual/behavioral gaps.

Existing abstractions inspected: shared button projection/configuration/fitting,
native button factory, hosted bar-item projection, menu event routing and existing
IOSIconButtonStyle/IOSBarItemStyle. No new production abstraction was added.

Ownership analysis: Dart owns configuration, composition and identity; Natively
owns native configuration/group projection and semantic menu metadata; UIKit and
Android own placement, native visibility and interaction. The regression arose
because Natively's group projection overrode a requested native item style.
Correcting that projection requires no capacity or synchronization mechanism.

Flutter API verified: the existing complete AppBar, TextButton and four IconButton
constructor audits were reused against Flutter 3.47.2,
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The proposed shared iOS style is a
Natively extension, not a Flutter API; no new compatibility claim is made.

## Subsequent approved correction

The [shared-style, press-state and crowded Android follow-up](shared-styling-followup.md)
records the owner approvals, implemented corrections, fresh tests and remaining
limits. Earlier failures/proposals above remain historical evidence.
