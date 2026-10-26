# Independent public button widgets — 2026-10-26

Starting framework revision: `0060a72`. This task changes Dart button ownership
inside `natively_widgets`, not native configuration, transport, fitting, rendering
or interaction ownership. The owner's example and Xcode project remain untouched.
No physical-device operation, staging, commit or push was performed.

## Refactor

IconButton and TextButton independently extend NativeControl. The existing
configured element is renamed `_ConfiguredButtonElement`. One private,
short-lived `_ButtonInputs` adapter reads the actual mounted public widget and
forwards configuration/layout hooks; the adapter is never mounted and owns no
Element, State, native identity or callbacks. The existing configuration resolver,
content projection, layout node, focus/state lifecycle and event routing remain
the shared implementation. Generic Button reads these inputs directly instead of
constructing a synthetic TextButton. Its existing public element factory remains
available. Icon-only content projects its actual icon rather than an icon/title
wrapper containing empty Text.

Variant decisions remain explicit: IconButton enabled state requires onPressed;
TextButton also admits onLongPress; generic Button retains its primary-only rule.
Icon profiles, selection and IconButtonTheme versus TextButtonTheme retain their
existing resolution. Effective toolbar appearance is resolved before hosting
selection, preserving the accepted implicit/explicit filled prominence path and
configured fallback for requested features.

### Compatibility and API audit

Owner approval is recorded in ADR-0038 before implementation. IconButton is no
longer a TextButton subtype. Heterogeneous references should use Widget or
NativeControl. No constructor parameter or usable readable member is removed.
Formerly inherited ios, events, style, focus and state-controller inputs are now
declared on IconButton. Public enabled/callback/configuration/layout hooks remain.
Readable defaults onFocusChange=null, clipBehavior=Clip.none and
isSemanticButton=true remain without introducing constructor arguments.
IconButton.child now returns the actual selected icon; code inspecting its old
private empty-title wrapper observes that intentional implementation change.

Flutter API verified: existing complete constructor/property inventories were
rechecked at Flutter 3.47.2, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Flutter IconButton extends
StatelessWidget and TextButton extends ButtonStyleButton; neither inherits the
other. Natively retains its NativeControl foundation and documented native
appearance, layout and iOS extensions. No full Flutter compatibility is claimed.

## Separate grouping correction

The accepted rule requires an isolated semantic bar item (including prominent)
to occupy a singleton explicit action group. The previous AppBar validator read
only IconButton's explicit field, missing prominent text/image-text/generic
buttons. Six independent regressions (three button kinds on two platforms) failed
before the correction. AppBar now reads the shared effective hosted bar style.
The original singleton error and native output paths are retained. Two additional
checks establish that configured prominent-glass appearance without a semantic
isolated bar request remains valid in a multi-item group. This does not impose a
new restriction on ordinary configured appearance or Android rendering.

## Validation actually run

| Check | Result |
| --- | --- |
| `dart test` in natively_widgets | 1,017 passed |
| `dart test` in natively | 110 passed |
| Root `dart test test/tool` | 34 passed |
| Analysis of both changed/public packages | No errors/warnings; six existing deprecated alias informational diagnostics in natively |
| iOS 27.0 focused native selection | 20 passed |
| iOS 26.4 focused native selection | 20 passed |
| Android host and measurement classes | 126 passed (106 + 20) |

The Dart suite includes all seven existing constructors in both AppBar slots on
both platforms, native property/hosting expectations, callbacks/enabled updates,
removal, keyed order/identity, shared styling and clearing, focus/controller
lifecycle, composed mounted labels and generic Button configuration transitions.
New standalone/hosted selected-icon tests retain the same mounted Stateful label,
State and native identity, emit the selected symbol and invoke only the current
callback. The public-inheritance/no-placeholder characterization fails on the old
implementation. The grouping regressions fail independently before their fix.

The native selection was run with `xcodebuild test -scheme NativelyIos` on each
runtime, selecting:

- `NavigationPageTests/testHostedButtonsUseSharedConfigurationRetainControlsAndRefreshMenus`
- `NativelyIosTests/testAdvertisedButtonMappingAcrossMutationPathsAndAtomicRejection`
- `NativelyIosTests/testConfiguredButtonAdmissionPreparationAndRetainedUpdates`
- all `ConfiguredButtonFittingTests` (17 tests, including foreground/dimming).

Android command, from examples/counter/android:
`./gradlew :app:testDebugUnitTest --tests 'com.natively.android.NativelyAndroidHostTest' --tests 'com.natively.android.NativelyMeasurementHostTest'`.
No native source or wire change was needed. These checks exercise the existing
real native configuration, fitting, identity, menu and event consumers; they are
not a new live end-to-end visual capture of this Dart refactor.

Local-only full command logs are in `/tmp/natively-separation-{widgets-final,public-final,tool-final,analyze-final,ios27,ios26,android}.log`.
These temporary logs are not included in Git and are not durable evidence links.
The iOS xcresults remain in the local NativelyIos DerivedData test logs.

## Ownership and existing abstractions

Existing abstractions inspected:

- NativeControl/NativeControlElement scoped inflation and public layout hooks;
- the configured button element, `_ButtonConfiguration` and its layout node;
- projected Text/Icon/image-title content and component reconciliation;
- existing focus, WidgetStatesController and native state/event owners;
- AppBar slot admission, effective semantic appearance and native hosting;
- native configured-button fitting, system bar items and native menu paths.

Reason a new abstraction is necessary: the private inputs adapter removes the
TextButton cast and synthetic public widget while retaining the existing owner.
It is not a new resolver, public base, native type, scheduler or identity layer.

Ownership analysis:

- Dart owns immutable configuration, mounted Elements/State and structural layout.
- Natively owns projection, configuration translation, validation and event routing.
- UIKit/Android own native fitting, internal arrangement, interaction, toolbar
  placement, supported overflow and presentation state.
- Platform requirement being satisfied: preserve the established native button
  configuration and lifecycle while removing an inappropriate public subtype.
- Why existing ownership is insufficient: ownership itself was sufficient; only
  its input boundary unnecessarily required a TextButton. The private adapter
  generalizes that boundary without transferring responsibility.

## Reused evidence and remaining limits

The existing [filled hosting comparison](filled-hosting-consistency.md),
[prominent foreground checks](prominent-foreground-followup.md),
[presentation dimming comparison](presentation-dimming-followup.md) and
[hosting implementation](implementation.md) remain the visual/native contract.
Their runtime and acceptance limits still apply. No fresh real-touch/visual,
full native suite, physical-device or release-performance run is claimed here.
The scoped native and Dart tests do not establish a fully green repository or
resolve unrelated integration/golden limitations from earlier reviews.

No public universal base, additional button family, ABI version, navigation,
scrolling, overflow or interaction mechanism is added. Future compatible button
variants can provide inputs to this same owner; today's seven constructors are
the validation inventory. Owner visual acceptance and Phase 15 remain open.
