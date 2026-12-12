# Native alert and retained dialog correction

> Historical record. See the [current dialog contract and verification](dialog-extensions-validation.md) for changes to this scope.

ADR-0077 records the stock alert and retained Android ownership decisions.
This document records the platform analysis and pinned API audit.

## Compatibility scope

The Flutter baseline and platform ownership govern the public API.
Ordinary builder calls need a retained route, including actions that can
update its content in place. Standard confirmations need native title,
message and dismissing actions. No temporary app probe constrains either
contract.

## Retained content

The existing builder contract supports retained content. Android uses
`MaterialAlertDialogBuilder.setView` under ADR-0077. UIKit preserves the
native form for retained content on iPhone. The iOS 27 center preference did not move the compact
portrait fixture. A custom centered UIKit presentation would require
Natively to own some container geometry, backdrop and interactions and
would be a separate architecture decision. A popover needs a meaningful
anchor and may adapt to a sheet in compact width. Neither is a substitute
for Apple's stock confirmation.

## Pinned AlertDialog composition

This Flutter call consists of a retained builder, widget slots and callbacks.
Natively has not admitted the AlertDialog widget itself.

```dart
final discard = await showDialog<bool>(
  context: context,
  builder: (dialogContext) {
    return AlertDialog(
      title: const Text('Discard this draft?'),
      content: const Text('The draft will be removed from this device.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),

          child: const Text('Cancel'),
        ),

        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),

          child: const Text('Discard draft'),
        ),
      ],
    );
  },
);
```

On Android, the retained Material custom slot can host title, content and
action widgets, including callbacks that update the alert in place. The
Material window keeps its own surface and insets. Layout and behavior of
widgets in that slot remain Dart-owned. A stock Android confirmation uses
MaterialAlertDialogBuilder title, message and positive/negative buttons.
Button selection occurs before Android reports dialog dismissal. An explicit
dismiss ends the route without fabricating a button selection.

For an iOS stock confirmation, UIKit can represent plain title and message
and its own optional text fields. Its UIAlertAction handler has no
dismissal veto. The verified action handler observed an already detached
controller. An arbitrary Widget-valued title or content cannot be handed
to that public controller. TextButton.onPressed cannot be classified as
a dismissing action by inspecting the callback. A synchronous explicit
pop can supply a typed result, while asynchronous actions and actions that
keep the dialog open require retained content. Flutter AlertDialog.adaptive
still accepts those callbacks on iOS. The popup builder is currently
invoked in the retained route after the host supplies viewport metrics.
Placing a stock UIKit alert before that point would require a reviewed
preparation boundary for any supported stock declaration. Eagerly calling
the arbitrary builder or searching the tree for stock-looking widgets
would change builder evaluation and reconciliation.

## Proposed stock AlertDialog slice

The owner confirmed the ordinary `AlertDialog` constructor must select
the stock system alert on both platforms. In pinned Flutter the ordinary
constructor builds Material content even on iOS. The adaptive constructor
selects Cupertino on iOS, which still accepts arbitrary Widget slots and
keeps an action's callback authoritative. The pinned fixture exercised
both constructors on both platforms. In all four cases Preview kept the
editor, draft and counter live, and explicit pop completed the typed
result. No adaptive opt-in is required for the native Natively behavior.

The proposal keeps `showDialog(builder:)` and accepts an immediate
`AlertDialog<T>` root. These are review signatures, with no APIs exported.

```dart
class AlertDialog<T> extends Widget {
  const AlertDialog({
    this.title,
    this.content,
    this.actions = const [],
  });

  final Text? title;
  final Text? content;
  final List<AlertDialogAction<T>> actions;

  static bool isSupported(
    BuildContext context, {
    bool useRootNavigator = true,
  });
}

enum AlertDialogActionStyle { standard, cancel, destructive }

enum AndroidAlertDialogButton { positive, negative, neutral }

final class AlertDialogAction<T> {
  const AlertDialogAction({
    required this.child,
    this.result,
    this.style = AlertDialogActionStyle.standard,
    this.enabled = true,
    this.iosPreferred = false,
    this.androidButton,
  });

  final Text child;
  final T? result;
  final AlertDialogActionStyle style;
  final bool enabled;
  final bool iosPreferred;
  final AndroidAlertDialogButton? androidButton;
}
```

```dart
final discard = await showDialog<bool>(
  context: context,
  builder: (_) {
    return const AlertDialog<bool>(
      title: Text('Discard this draft?'),

      content: Text('The draft will be removed from this device.'),

      actions: [
        AlertDialogAction<bool>(
          style: AlertDialogActionStyle.cancel,
          result: false,

          child: Text('Cancel'),
        ),

        AlertDialogAction<bool>(
          androidButton: AndroidAlertDialogButton.neutral,

          child: Text('Decide later'),
        ),

        AlertDialogAction<bool>(
          style: AlertDialogActionStyle.destructive,
          result: true,

          child: Text('Discard draft'),
        ),
      ],
    );
  },
);
```

| Declaration | UIKit | Android Material |
| --- | --- | --- |
| `title`, `content` | Both optional, mapped to the alert's native title and message. | Both optional, mapped through `setTitle` and `setMessage`. |
| `actions` | Add declared actions in order, with no cross-platform count cap. Apple recommends providing an action. Paired capability 2 or later accepts a verified zero-action declaration without synthesizing a button. Reject a second Cancel, which UIKit rejects with an exception. | Positive, negative and neutral are three distinct native slots with one button per slot. An empty list adds none on capability 2 or later. Report an invalid slot collision or a fourth button before presentation. The native list API is a different choice presentation. |
| `child`, `enabled` | Label string and `UIAlertAction.isEnabled`. | Label string and `getButton(slot).isEnabled` before the dialog can receive input. |
| `style` | Map each case to the matching `UIAlertAction.Style`. | Cancel defaults to the native negative slot. Material has no stock destructive style for alert buttons. A destructive action uses the selected stock slot and its text and result remain intact. No custom warning-color treatment. |
| `iosPreferred` | At most one action is assigned to the native `preferredAction` after adding actions. UIKit owns the emphasis and hardware Return behavior. | Documented no-op. Positive is an action slot; it does not carry UIKit's preferred-action behavior. |
| `androidButton` | Documented no-op. UIKit orders the declared actions itself. | Explicit slots take precedence, then an undeclared Cancel claims negative. Remaining ordinary actions take available positive, neutral and negative slots in declaration order. Conflicting cancel defaults require explicit slots. The native layout owns final rendered order. |
| `result` | One typed result for any selected action, including a Cancel button. | Same. A tap on an action returning null and a native cancellation both complete with null. Programmatic pop uses the supplied Dart result, when any. |

An action can use any `T?` result. The route checks that the declaration's
values match its result type and transports an action identifier, never the
Dart result object. Multiple ordinary or destructive UIKit actions can each
return a distinct result. Reject a disabled action event if received.

Direct `Text` preserves the existing Flutter call spelling. ADR-0037 and
the native segmented button already admit direct plain-Text labels as
native strings. This contract uses the declaration's `Text.data`; it does
not need to mount and measure a `Text` element or apply its decoration.
Direct `String` fields would avoid slot validation and lose the familiar
spelling without expanding native capability. Explicit Text styling, rich
text, alignment, wrapping, scaling and alternate accessibility labels
require separate native evidence and must be diagnosed. Visible native
labels remain accessible. An arbitrary widget or `TextButton.onPressed`
has no stock action mapping. A retained builder can still host in-place
editor and button widgets.

UIKit's documented native text-field API is a real alternative for a
future explicitly declared input and result contract. It has no supported
mapping for the entire Flutter `TextField` widget, its controller or its
in-place validators. Android `setView` already admits retained content
through the existing builder path. A Material list dialog is a viable
native option when the request is a list of choices rather than more
action buttons.

Dart keeps the result values associated with the route and sends a
snapshot containing text and action roles. The platform returns the
selected role after native close has been observed. Reuse the pickers'
typed-result settlement for the matching removed presentation, with
explicit programmatic pop carried by the existing Dart transaction.
UIKit action handling and MDC dismissal each need a native ownership
proof. A duplicate or stale observation cannot close a newer route.
`AlertDialog.isSupported(context, useRootNavigator: ...)` would use the
existing host capability pattern to check the selected Navigator before
stock presentation. An older host binary lacks the stock route even
where the operating system has the native control. An explicit stock
request with that host needs a capability diagnostic before presentation.
A fallback to the retained iPhone form would change the requested
presentation and action contract.

Keep the action set and result bindings fixed for one admitted stock
presentation. Live system appearance stays platform-owned. Live updates
to title, message or enabled state can be considered through the native
setters after testing their availability and retention. Changing the
actions themselves would require a separate native contract.

### Route preparation boundary

The current `NativePageRoute` commits its presentation with `PREPARE`.
The mounted route then invokes the dialog builder after the host reports
its viewport. On iOS the retained form has already entered
`viewIsAppearing` by the time that viewport exists. There is no existing
API to choose the physical presentation from the immediate root at that
point. Guard-only builderless Router routes do not present UI. The direct
mounted text projection from ADR-0037 proves label extraction from
declared slots, and has no ownership of route selection. Native picker
options are available before their routes are pushed.

The narrow architecture change for review is to let the existing dialog
route select its presentation from its immediate root before `PREPARE`.
Give the root builder a mounted context with the selected Navigator and
captured theme and direction. For that first invocation inherited geometry
would come from the presenting Navigator, because a measured popup does
not exist yet. Retain the same builder Element. Ordinary descendants only
mount after measured popup geometry is available; inherited geometry
changes can trigger the builder's ordinary rebuild, with the route kind
fixed after selection. Test the observable difference for a builder
reading `MediaQuery`, a child `LayoutBuilder`, and route-local Navigator
identity. If that change to the first invocation is declined, the existing
signature has no advance stock declaration among its arguments.

The pinned Flutter oracle with windowing enabled reported the caller's
`MediaQuery.size` in all four builder cases, even though the actual
editor width differed. The test dialog had its own Navigator and still
delivered the typed pop to the presenting caller. This supports keeping
builder environment and actual child constraints distinct. It does not
establish that changing Natively's existing measured-builder timing is
compatible, or require a second Natively Navigator.

Reuse the existing presentation ID, admission, settlement and release.
A stock route has no Dart content to measure, so its readiness evidence
is the native controller prepared under that identity. Do not invent a
viewport measurement or fake a content revision for a stock alert. Keep
configuration snapshot and action result validation within the existing
route, transport and platform host modules. The scoped change to the
builder's context and to native readiness needs review under
`AGENTS.md` public compatibility, navigation ownership and ABI rules.

The proposed wire change is a stock descriptor on the existing configured
prepare path and a native selected-action result carried by the existing
settlement event. Reuse the ordinary begin and acknowledgement commands.
Prepare validates the descriptor and stages the corresponding native
controller before accepting begin. UIKit presentation completion or the
matching Material dialog show establishes ownership before commit. A stock
close must prove detachment and correlate the selected action to the
outgoing presentation before releasing its typed result. ADR-0023's current
geometry and content-ready path remains authoritative for retained routes.
The registry has separate existing time-picker, date-picker and Android
floating-dialog capabilities. Assign identifiers only after scope review.

`NavigatorState._pushRoute` currently coalesces compatible pending route
types and settings before any builder runs. Preserve the separate result
ownership of distinct alert invocations. A stock request cannot safely
share an existing result based only on the same result type and route
settings. Verify that a new invocation cannot consume a different action
snapshot, including when requests are pending and native topology rejects
an additional overlay.

For any admitted stock-alert path, useSafeArea true and false can both
preserve native system geometry as a documented, tested no-op. Existing
retained builders continue to apply Dart SafeArea when requested. Stock
iOS ignores backdrop tap; Android Back and outside touch can cancel under
the native policy. Explicit typed pop remains available. UIKit stock is
public from iOS 8. The earlier API 24 stock MDC evidence covers native
actions and dismissal; the current Android retained host trial ran on
API 36. An older paired host would require independent capability if a
future stock path changes its descriptor or settlement.

## Pinned Flutter 3.47.2 audit

Verified source at `d3b14c876900e553bc736ca19295fc09e3853e8e`,
Dart 3.13.2. Flutter's normal and adaptive AlertDialog have the same complete
base parameter list below. Adaptive adds the fields in the last row.

| Surface | Admitted today, or proposal classification |
| --- | --- |
| `showDialog`: `context`, `builder`, `useRootNavigator`, `routeSettings`, `useSafeArea` | Admitted in the retained builder route. A future stock route could preserve Navigator scope and settings, with native safe-area geometry for either value of `useSafeArea`. |
| `barrierDismissible` | Admitted for existing native retained dismissal. A stock Android alert offers configurable outside touch and Back dismissal. UIKit stock ignores outside touch for either value and permits explicit pop. |
| `barrierColor`, `barrierLabel`, `anchorPoint`, `traversalEdgeBehavior`, `fullscreenDialog`, `requestFocus`, `animationStyle` | Not admitted in this correction. Native backdrop, geometry, focus traversals and transitions stay platform-owned. |
| `AlertDialog`: `title`, `content`, `actions` | Proposed for the stock slice as plain Text and explicitly dismissing typed actions. An arbitrary Widget slot or persistent callback has no UIKit stock mapping. |
| `AlertDialog.key` | Deferred pending an Element identity contract for the stock declaration. The proposed stock controller has one lifetime per route. |
| `icon`, `iconPadding`, `iconColor`, `titlePadding`, `titleTextStyle`, `contentPadding`, `contentTextStyle`, `actionsPadding`, `actionsAlignment`, `actionsOverflowAlignment`, `actionsOverflowDirection`, `actionsOverflowButtonSpacing`, `buttonPadding` | Not admitted to the stock route. Platform layout and text presentation stay native. Android has public title/icon and custom-view APIs, with no equivalent arbitrary UIKit stock slots. |
| `backgroundColor`, `elevation`, `shadowColor`, `surfaceTintColor`, `semanticLabel`, `insetPadding`, `clipBehavior`, `shape`, `alignment`, `constraints`, `scrollable` | Not admitted to the stock route. The native controller owns surface, accessible modal naming, fitting and scrolling. Android-specific APIs do not establish shared behavior. |
| `AlertDialog.adaptive`: `scrollController`, `actionScrollController`, `insetAnimationDuration`, `insetAnimationCurve` | No separate adaptive constructor is proposed for stock selection. Native scroll and keyboard animations own those interactions. Flutter's adaptive Cupertino branch is a declarative widget with different action semantics. |

The [pinned Flutter source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/dialog.dart)
and [editable/action oracle](dialog_alert_oracle_test.dart.txt) establish the
baseline. Platform references are [Apple Alerts](https://developer.apple.com/design/human-interface-guidelines/alerts),
[UIAlertController](https://developer.apple.com/documentation/uikit/uialertcontroller),
[formSheet](https://developer.apple.com/documentation/uikit/uimodalpresentationstyle/formsheet),
[preferredPlacement](https://developer.apple.com/documentation/uikit/uisheetpresentationcontroller/preferredplacement),
[UIAlertAction.Style](https://developer.apple.com/documentation/uikit/uialertaction/style-swift.enum),
[UIKit preferredAction](https://developer.apple.com/documentation/uikit/uialertcontroller/preferredaction),
[MaterialAlertDialogBuilder](https://developer.android.com/reference/com/google/android/material/dialog/MaterialAlertDialogBuilder),
[Android button slots and list alternatives](https://developer.android.com/develop/ui/views/components/dialogs)
and [AndroidX DialogFragment](https://developer.android.com/reference/androidx/fragment/app/DialogFragment).

## Native evidence on 11 December 2026

On iPhone 18 Pro Max / iOS 27.0, the stock UIKit alert's accessibility
frame was (60, 416, 320, 152) points on a 440×956 screen in both modes.
The measured stock surface pixel mean was 0.906 light and 0.125 dark in
normalized sRGB channels. Confirm and Cancel were accessible and tappable.
A touch outside left the alert open. A separate UIAlertController using
`addTextField` accepted typed text and returned it on native Confirm.
Cancel recorded its own dismissal. The adaptive and explicitly centered
forms put the body control at y=809.24 pt in both modes, while the stock
alert midpoint was y=492 pt. This measures the compact portrait fixture
with a 220-point content detent. It does not generalize to other size
classes or configurations. The prior iOS 26.4 stock probe independently
observed detachment at native action callbacks.

The stock lifecycle follow-up on the same iPhone passed once in light and
once in dark. Programmatic dismissal closed without a native action.
Separate presentations returned Confirm and Cancel exactly once and each
native callback observed the alert detached. A system light-to-dark switch
with the stock alert and its native text field open changed the sampled
surface from 0.894 to 0.122 in normalized sRGB. The field kept its entered
draft and native Confirm returned it once. These checks exercise UIKit's
public presentation in the disposable fixture.

A second light and dark XCTest run used four buttons on a single stock
alert, including a destructive action, a disabled action, a preferred
action and a Cancel action. The native accessibility tree exposed the
targets and disabled state. The test tapped Erase, Save and Cancel in
separate title-only, message-only or buttons-only presentations and
observed one result per presentation. The preferred action assignment
was checked on the controller. Hardware Return remains unverified.
A separate native check attempted to add two Cancel actions to a stock
alert. A Foundation exception boundary observed UIKit rejecting the
second Cancel, so Dart must diagnose that request before presentation.

The stock Material action fixture used MDC 1.14.0 on the existing Pixel 9
Pro API 36 emulator and passed once in light mode and once in dark mode.
All three buttons appeared as named targets. Neutral, positive and
negative selections each emitted a distinct action before native
dismissal. The test also checked a disabled neutral button and native
programmatic dismissal without an action. Title-only, message-only and
buttons-only alerts all presented. No spoken assistive-technology or
older-device evidence was collected for this three-slot fixture.

On the Pixel 9 Pro API 36, `MaterialAlertDialogBuilder.setView` hosted a
retained inner View with an editable field and accessible in-place Preview,
with a separately clickable native Finish action on the stock button row.
A late editor inside an originally empty custom View left AppCompat's
`FLAG_ALT_FOCUSABLE_IM` set. In the canonical Natively viewport trial,
AndroidX handled dismissal. The floating branch returned null from
`DialogFragment.onCreateView` to avoid the default `Dialog.setContentView`
path replacing the alert hierarchy. The existing child route was attached
to MDC's custom View after native show, and the public window flag was
cleared for the editable viewport. The resulting dialog had an MDC
`customPanel` and an `InsetDrawable` surface. Both modes passed keyboard
show/hide, viewport growth and shrink (265 → 375 → 265 logical pixels),
retained editor and Preview, typed Finish, lock, Back and outside-tap
dismissal. The custom slot had no implicit stock button row. See the
[independent stock Android measurements](alert-dialog-decision.md#observed-native-lifecycles)
for the title/message comparison in both themes.

With native MDC window chrome alone, the retained host's live-theme check
timed out waiting for a dark surface. The window outlives the activity's
in-place night-mode configuration change. A follow-up trial asked a fresh
MaterialAlertDialogBuilder for the configured surface fill and applied
that fill to the already installed MaterialShapeDrawable. It kept the
window, native inset drawable, actions and content attachment. A sample
from the start of the opening animation was unsuitable as a light-mode
reference. After waiting for the visible panel to settle, the live test
measured `#ECE6F0` → `#2B2930` → `#ECE6F0`, retained the same editor
and Preview state, and returned the typed result once. This fill update
was exercised for the retained body without stock title or action chrome.

The temporary FreshLine Account-tab probe helped expose the difference
between presentations. It is historical test context. The original app
and debugger were restored with the same process on the iPhone.
[Production Android verification](show-dialog-validation.md#material-custom-content-panel--11-december-2026)
covers reattachment, reset, app theme overlays, both FreshLine builds and
the API 24 Robolectric boundary. Stock alert API admission remains open.
