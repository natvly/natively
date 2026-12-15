# ADR-0077 · Native retained-content dialogs

Status is approved for `showDialog(builder:)` production in coordinating
review on 3 December 2026. Public admission requires the interactive,
layout, keyboard and host-availability checks recorded with the API.

## Existing owners

Reuse [ADR-0023](0023-native-navigation-and-routing.md) and
[ADR-0040](0040-sheet-navigation-containment-and-recovery.md). The
retained-content trial verified the existing typed route, presentation root,
viewport metrics, content readiness, UIKit delegate, Android route fragment,
settlement and release. `showDialog` is an imperative route with a normal
Dart builder. Native overlays own presentation, dimming, modal input and
dismissal. Dart owns layout inside the measured viewport, its content State,
press callbacks and the explicit typed result passed to `Navigator.pop`.

The UIKit route uses existing native sheet options for form sizing and a
content detent. The current host offers available native bounds and the
measured Dart content informs the detent. The existing legacy native large
form is used if the host supports sheet options but lacks content detents.
Compact iPhone width follows the native sheet. The dialog may sit at the
bottom. UIKit owns outside-backdrop and swipe availability for the presented
size. `barrierDismissible` controls native dismissal through the existing
modal-in-presentation policy.

The Android retained host correction approved on 11 December 2026 uses
`MaterialAlertDialogBuilder.setView` in the existing `DialogFragment`.
Material owns the alert window, surface, insets and dismissal. The fragment
supplies its dialog from `onCreateDialog` and no fragment view for this path,
so AndroidX does not replace the stock hierarchy. The child route mounts
in the Material custom slot after the dialog starts. It keeps the existing
measured content path. The floating window supplies its available MeasureSpec,
decorative insets and keyboard-adjusted viewport. The child gives the
window its measured height through existing sheet-content measurement.
The floating window's `AT_MOST` height is the layout offer. Its subsequent
exact placement remains the observed viewport and does not reduce that
offer to the last committed content height.
Material checks for text input when the custom view is still empty and
sets `FLAG_ALT_FOCUSABLE_IM`. Clear that flag on this editable retained path
after show. The native IME and ordinary focus ownership then apply to the
later attached editor.
When the Activity handles a system theme change in place, resolve the
Material alert background fill from its theme under the current
configuration. Apply the fill to the installed MaterialShapeDrawable so
the same native window, inset drawable and child route survive. The
arbitrary builder owns its content and action callbacks. This path does
not supply stock title, message or button slots.
No fixed trial width or height is retained. `barrierDismissible` controls
native outside touch and system Back. Both platforms keep explicit typed
`Navigator.pop` available for either value of `barrierDismissible`.

The Dart entry also admits `context`, `builder`, `useRootNavigator`,
`routeSettings` and `useSafeArea`. The calling context's nearest app
`ThemeData` and text direction are applied inside the route. Native window
geometry stays local to the route. Flutter's barrier paint, custom focus
and animation settings remain outside this scope.

## Reserved wire surface

- UIKit uses its existing platform sheet options capability. Version 1
  admits the native large presentation. Version 2 adds a measured content
  detent. There is no new UIKit command or symbol.
- Android optionally exports `natively_android_floating_dialog_abi_version`
  with value 1. A missing capability reports unavailable before preparation.
- Configured action 8 reserves Android options marker `0xa000` with iOS
  mask zero, followed by one canonical Boolean byte for native dismissal.
  It is exclusive to kind 2 and a single imperative push. The marker is
  distinct from stock Android time and date picker options. Ordinary
  navigation events, base mutation version and measurement remain unchanged.

This route is for arbitrary widget content, including editors and actions
that update the content in place. Standard confirmations and alerts call
for the platform's stock alert, `UIAlertController(.alert)` on iOS and
`MaterialAlertDialogBuilder` on Android. UIKit's alert has a private view
hierarchy and no public arbitrary-content slot. The builder route therefore
cannot be projected into the UIKit alert, even when one builder returns a
plain `Text`. The stock title/message alert proposal and its automatically
dismissing actions remain independent of this route.

[UIKit alert controller](https://developer.apple.com/documentation/uikit/uialertcontroller) ·
[Apple alerts guidance](https://developer.apple.com/design/human-interface-guidelines/alerts) ·
[Material alert builder](https://developer.android.com/reference/com/google/android/material/dialog/MaterialAlertDialogBuilder)

## UIKit placement under review

The iOS 27 SDK exposes `UISheetPresentationController.preferredPlacement`
with a `.center` value. This is a native placement option for retained
content. The existing form placement remains the compatibility behavior
before that API. Changing `showDialog` to request centering would require
compact-iPhone verification of fitting, keyboard changes, backdrop and swipe
behavior. A host that supports the scoped option could decode it on the
existing sheet route. The option would apply only to `showDialog`; ordinary
sheets and the stock alert would keep their own placement.

[Independent iOS 27.0 evidence](../tasks/remaining_public_apis_2026-12-02/dialog-correction-review.md#native-evidence-on-11-december-2026)
shows the same bottom placement with and without the center preference
for the tested compact portrait form. The preference is unadmitted.

[UIKit sheet placement](https://developer.apple.com/documentation/uikit/uisheetpresentationcontroller/preferredplacement)

## Stock AlertDialog amendment approved on 11 December 2026

The owner requires plain `AlertDialog` to select `UIAlertController(.alert)`
on iOS and `MaterialAlertDialogBuilder` on Android. The platform owns
presentation, title and action layout, accessibility, and dismissal.
No `.adaptive` constructor is needed to opt in. This deliberately differs
from pinned Flutter, where the ordinary constructor is Material on both
platforms and the adaptive constructor builds Cupertino widgets on iOS.

The [declaration and ownership boundary](../tasks/remaining_public_apis_2026-12-02/dialog-correction-review.md#proposed-stock-alert-dialog-slice)
specify the scoped approval. One mounted dialog builder selects the
presentation before PREPARE. Its initial context inherits the presenting
geometry, selected Navigator, caller theme and direction. Only the
immediate root can declare a stock alert. The resulting kind is fixed.
Retained content still mounts against real popup geometry. Stock routes
have no Dart content to measure and the host proves ownership through
actual native alert preparation, show and dismissal. Use the existing
transaction and release owners, including for explicit programmatic pop.

The independent paired capability is
`natively_<platform>_stock_dialog_abi_version()`. Version 1 accepted
declared actions. Version 2 also accepts zero actions in the same
descriptor. Dart checks that boundary before preparing the route and
keeps explicit typed pop available. Configured
prepare action 8 reserves kind 2 with iOS mask zero and second mask
`0x9000`. A committed native action result uses settlement event version 7.
No measurement, base mutation or ordinary presentation version changes.
Distinct dialog requests keep independent result futures.

## Stock alert theme projection

The existing `nativeTheme` property from [ADR-0054](0054-semantic-native-color-schemes.md)
carries the resolved caller palette on the stock route's detached presentation
root. The root already exists before PREPARE and stays alive through release.
It carries paint without mounting alert content or entering layout. Stock alert
capability 3 recognizes this property at the presentation root. Older paired
hosts keep the native alert colors and their existing action support. No
navigation descriptor, opcode, or palette format changes.

The route inherits the navigator's current Theme. If the caller is under a
nearer local Theme, the route captures that Theme's data when opened, as it does
for retained dialogs. An app-level palette change updates an open alert with an
inherited theme through the normal property diff. A captured local palette is
used for the lifetime of that presentation.

Android keeps the themed MDC alert and updates the installed Material shape,
native title and message, and native action colors through their public paint
APIs. A Dart scheme maps `surfaceContainerHigh` to the container,
`onSurface` to the title and disabled action text, `onSurfaceVariant` to the
message, and `primary` to standard action text and ripple. A Dart accent
overrides the action primary. Native selectors supply the interaction and
disabled alpha. Preserve separately resolved native component colors where they
differ from the corresponding Material defaults. Shape, layout, elevation,
insets, native action dispatch, button states and ripple animation remain with
Material. Clearing the Dart palette returns to the currently resolved XML
appearance.

UIKit uses the scheme's brightness with the alert controller's public
`overrideUserInterfaceStyle`. UIKit keeps the alert's surface, text and
action colors. The root-view tint probe on iOS 27 did not tint the stock
standard action. No tint setter or private alert view changes are shipped.
With no scheme UIKit follows its normal appearance.

[MDC dialog roles](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/Dialog.md)
· [UIKit alert controller](https://developer.apple.com/documentation/uikit/uialertcontroller)
· [UIKit appearance override](https://developer.apple.com/documentation/uikit/uiviewcontroller/overrideuserinterfacestyle)

## Material default action slots and capability queries

The requested ordering correction changes implicit assignments. Reserve
explicit buttons and the implicit cancel role first. Allocate the remaining
slots from the end of the declaration, preferring positive, then negative,
then neutral. This gives a single action positive, a pair negative/positive
and three neutral/negative/positive. Keep the original array and result
indices intact. Material owns visual order, including RTL. Callers that
require a particular slot across versions should declare it explicitly.
Neither label text nor result values determine roles.

The stock support predicate can require actionless or theme support using
the existing version 2 and 3 guarantees. The default query still covers
declared actions. No wire or host changes are needed for these two changes.

## Centered widget presentation and custom action area

The owner approved centered UIKit custom presentation for widgets and a
separate widget action area. This supersedes the retained iOS form mapping.
Reuse the existing optional floating-dialog capability version 1 under the
iOS prefix and the configured 0xa000 marker with its dismissal Boolean.
Older iOS hosts without the capability report retained dialogs unavailable
before presentation. They must never substitute a sheet. The existing
Android custom panel and both stock alert routes remain independent.

UIKit owns controller presentation and transition, system geometry,
keyboard, focus and controls. The iOS adapter owns the modal backdrop,
centered panel within available margins and keyboard region, hit testing
and escape. The current presentation root supplies measured content size
under a bounded two-axis offer. Native dismissal uses the existing overlay
transaction. No new lifecycle or rendering path is introduced.

AlertDialog.custom accepts widget title, content and a separate action area.
Dart owns their layout and callbacks, including explicit Navigator.pop.
The ordinary constructor stays native for plain title/message and stock
actions. Never infer dismissal from widget callbacks.

## Platform action options

Keep the existing child-based constructor source compatible. A separate
AlertDialogAction.label constructor requires a String and accepts independent
IOSAlertDialogAction and AndroidAlertDialogAction values. They project into
the same validated stock fields. An iOS cancel style in this constructor
does not assign an Android slot. Legacy shared cancel still does.

## Stock input, Android resources and live controls

The owner delegated both input and controller decisions. Use opt-in typed
submission after dismissal. Only a selected capture action returns a native
snapshot. Never capture on ordinary cancel, outside, Back or programmatic
pop. Android plain item selections return their own declared token.
Single/multiple choice updates stay in the native list until submit.
Use UIKit addTextField and Material setView with native EditTexts.
No draft keystrokes in a mutation batch. Do not admit secure initial values.
A controller may update existing title/message, enabled states and UIKit
preferred index. It cannot change native action structure or replay edits.

Stock capability 4 extends marker 0x9000 with flag 8, followed after actions
by one length-prefixed UTF-8 configuration under the existing descriptor
limit. Event 8 appends a UTF-8 JSON array to version 7's result using a
32-bit length. The existing detached presentation root carries the optional
validated stockDialogUpdate property. Identity, admission, settlement and
release remain with existing native navigation. Plain configuration and
result use their earlier encodings. Older paired hosts reject requests
requiring version 4 before presentation.

## Android application bindings · December 2026

The requested Android adapter, cursor, key and mixed-widget capabilities
extend the existing Material builder at creation. Android stock capability
5 admits an application-selected binding name in stock configuration and
marker 0xa001 for the same name after retained dismissal policy. No native
object crosses the wire. The Android Application supplies one binding per
presentation. It may configure the real Material builder, observe the
shown dialog and release resources at terminal close. DialogFragment keeps
cancel and dismissal listeners, transaction ownership and the retained
setView slot. A native item click can use the existing index settlement
after declared actions. An unbound result from native code is null.
The application owns cursor lifetime and synchronous key decisions.
No global registry, Dart key interception, additional renderer or rebind
on theme sampling. Plain calls preserve earlier encodings. iOS has no
Android binding and retains its own native and widget paths.
