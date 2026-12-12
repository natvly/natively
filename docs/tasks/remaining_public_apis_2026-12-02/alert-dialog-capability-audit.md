# Native alert capability audit and API proposal

> Historical record. See the [current dialog contract and verification](dialog-extensions-validation.md) for changes to this scope.

Review draft, 11 December 2026. The capability tables describe the public
native APIs and the currently exported Natively subset. The proposed Dart
signatures below are for review. This audit neither reserves host identifiers
nor changes the SDK.

## Current public surface

`package:natively/natively.dart` exports `showDialog<T>`,
`isDialogSupported`, `AlertDialog<T>`, `AlertDialogAction<T>`,
`AlertDialogActionStyle`, and `AndroidAlertDialogButton`. There is no
`showAlert` export. Return `AlertDialog` directly from `showDialog` to select
the native alert path. `AlertDialog.isSupported` checks stock-host support.
`isDialogSupported` checks the retained-content path.

The stock alert admits optional plain `Text` title and message, declared
actions with a nonblank plain `Text` label, enabled state, and a typed result.
UIKit supplies standard, cancel and destructive roles and one preferred
action. Android supplies positive, negative and neutral slots. Empty actions
require stock host capability 2 or later. Capability 3 adds the caller theme.
Android uses the Dart scheme's mapped Material roles and honors differing
explicit native component colors. UIKit uses the scheme's brightness. UIKit
owns its stock colors.

`showDialog` resolves after the matching native dismissal with the declared
action result or the result passed to `Navigator.pop`. Native cancellation
returns null, as does an action whose declared result is null. On Android
`barrierDismissible` controls outside touch and Back together. The stock iOS
alert ignores outside taps. The stock alert uses native safe areas. The
retained Android route already uses `MaterialAlertDialogBuilder.setView`.
The retained iPhone route still uses a form presentation. The form's
replacement is a separate [open ownership decision](retained-ios-dialog-review.md).

[Public guide](../../../packages/natively/doc/native_dialogs.md) ·
[Runtime verification](alert-dialog-validation.md) ·
[Current stock and retained contracts](../../adr/0077-native-retained-dialog.md)

## UIKit native capability coverage

The public `UIAlertController.h` in the installed iOS 27.1 SDK agrees with
Apple's API documentation. Controller actions and fields are inspectable via
read-only arrays. The controller's private subviews are outside the supported
API. Assignment to a generic inherited controller property does not by itself
establish that a stock presentation honors it.

| Public UIKit capability | Current coverage and disposition |
| --- | --- |
| `UIAlertController(title:message:preferredStyle:)`, `title`, `message` | Stock `.alert` with optional plain title and message is shipped. Public setters exist. Live changes to an existing text slot are deferred pending fitting, accessibility announcements and retained-action checks. Adding or removing a slot while visible needs its own test. |
| `addAction`, `actions`, `UIAlertAction(title:style:handler:)`, action `title` and `style` | Shipped as fixed declarations with native default, cancel and destructive semantics. Natively passes the declared order and UIKit controls placement. A second UIKit cancel action is rejected before presentation. Apple's design guidance describes up to three buttons. The iOS 27 native probe accepted four, so this audit does not treat the guideline as a UIKit runtime cap. The native handler leaves stock dismissal in UIKit. A declarative action label is required for an actionable accessible target. |
| `UIAlertAction.isEnabled`, `preferredAction` | Initial values are shipped. Apple documents that hardware Return activates the preferred action. Actual hardware Return and spoken VoiceOver activation remain unverified. Both setters can support a narrowly scoped live update of an existing action. There is no supported action-list replacement or live title/style mutation on `UIAlertAction`. |
| `addTextField(configurationHandler:)`, `textFields` | The largest missing stock iOS capability. One or more stacked native `UITextField` controls are supported in `.alert` only. Earlier UIKit probes verified editing and submission in a stock alert independent of Natively. Public prompt support still needs a native field/result contract and public-entry verification. |
| Alert versus action sheet `preferredStyle` | `.alert` is the existing contract. `.actionSheet` is a separate choice/command presentation, with a real popover source where required and different dismissal and preferred-action behavior. Use an existing anchored native menu or review a distinct action-sheet route. |
| `severity` on iOS 16+ SDKs | Apple explicitly documents that iOS ignores it. The critical caution icon applies to Mac Catalyst. There is no useful severity option for this iOS alert surface. |
| `overrideUserInterfaceStyle` | Brightness is shipped under stock host capability 3. The iOS 27 test found that changing the alert root's tint left stock standard action pixels unchanged. UIKit has no public stock slot for arbitrary fill, label typography, title/message icons, action icons, checkable lists or retained widget views. |
| Accessibility, dismissal, inherited focus and drag/drop | Named native controls, enabled state and explicit pop are shipped. Native focus, system escape behavior and preferred-action emphasis need assistive-technology evidence before offering separate controls. `UISpringLoadedInteractionSupporting` is an inherited drag-and-drop affordance outside stock alert composition. UIKit documents the action title as button text. It does not document forwarding a separately configured accessibility label from the action object to the generated button. |

[UIAlertController](https://developer.apple.com/documentation/uikit/uialertcontroller) ·
[UIAlertAction](https://developer.apple.com/documentation/uikit/uialertaction) ·
[Native text fields](https://developer.apple.com/documentation/uikit/uialertcontroller/addtextfield%28configurationhandler%3A%29) ·
[Preferred action](https://developer.apple.com/documentation/uikit/uialertcontroller/preferredaction) ·
[Severity availability](https://developer.apple.com/documentation/uikit/uialertcontrollerseverity) ·
[Apple alert design guidance](https://developer.apple.com/design/human-interface-guidelines/alerts) ·
[Apple native alerts and action sheets](https://developer.apple.com/documentation/uikit/getting-the-user-s-attention-with-alerts-and-action-sheets)

## Android Material capability coverage

Natively builds Material Components for Android 1.14.0. Its
`MaterialAlertDialogBuilder` extends AppCompat's builder and returns the
AppCompat `AlertDialog`. The Material style controls the dialog layout,
container drawable, insets and default action styles. FreshLine's existing
Expressive theme has resolved `m3expressive_alert_dialog` on the stock and
retained paths. Material's package declares AppCompat 1.7.0 as its dependency.

| Public MDC/AppCompat capability | Current coverage and disposition |
| --- | --- |
| `setTitle`, `setMessage` and string-resource overloads | Shipped through plain `Text` projection. The string-resource overloads localize the same native slots. Android accepts a `CharSequence`, which leaves a path for a constrained spanned text projection on Android. |
| `setIcon` drawable/resource and `setIconAttribute` | Native title icon is missing from the Dart API. For a first pass use the existing static Android icon projection and a nonempty native title. Keep tint, size and placement native. A theme-supplied drawable remains an Android-only resource capability. Verify icon presence, title layout, tint and accessibility. |
| `setPositiveButton`, `setNegativeButton`, `setNeutralButton`, and their three icon setters | Button labels and initial enabled state ship. Native title-plus-icon actions are missing. Keep the text label for accessibility and let Material size and place the icon. Roles are slots, without a stock destructive style or UIKit preferred/Return behavior. Resource overloads are equivalent ways to set a label or drawable. |
| `setItems` | Missing. A tap on a plain row selects and dismisses. Keep the native ListView and capture a row token. The native list occupies the message slot. A request for both must have an explicit alternative, such as a custom view. |
| `setSingleChoiceItems`, `setMultiChoiceItems` | Missing. These are persistent native radio and checkbox lists. They accept initial selection, and rows update selection while the dialog stays open. A separate action can finish with a snapshot. The native checked indicator and accessibility state belong to the ListView. No automatic row dismissal or Flutter-driven selection replay. |
| `setAdapter`, single-choice adapter overload, `setCursor`, checked cursor overloads, `setOnItemSelectedListener` | Missing. Plain typed Dart items cover the common static cases. Custom adapters, database cursors, key-navigation selection callbacks and live row contents need a documented native collection/data ownership contract. Use a retained custom list/view for application-defined row widgets. An item-selected/focus event is distinct from action activation. |
| `setView(View)`, layout-resource overload, AppCompat custom view spacing, `setCustomTitle(View)` | The retained Android `showDialog` already uses the native custom panel. The public stock declaration lacks access to that panel together with native title/actions, and lacks a custom-title viewport. A prior native-only trial verified a custom editor and separate stock button. Production integration needs measured viewport, focus and IME ownership. A custom title replaces the stock title/icon composite. AppCompat documents that setting custom title or view after showing has no effect. |
| `setCancelable`, `setCanceledOnTouchOutside`, `setOnCancelListener`, `setOnDismissListener`, `create`, `show`, `DialogFragment` | Production uses native presentation and matching terminal settlement. A separate back-only policy is a real missing option. Outside cancellation also turns cancelability on in Android, so an outside-only policy would require extra interaction ownership. The typed future covers ordinary completion. Exposing intermediate cancellation or raw lifecycle callbacks would need a concrete consumer and duplicate-event rules. |
| `setOnKeyListener`, `getButton`, `getListView`, instance setters | The host uses `getButton` for initial enabled state and retained appearance. Mutable text on existing slots and enabled state can be investigated. AppCompat documents that `setButton`, `setCustomTitle` and `setView` have no effect after show. Key interception should remain a separate Android-specific proposal. A native button click listener can be replaced on Android for a persistent action, which changes normal builder dismissal. Existing retained content provides a user-defined persistent action without changing stock semantics. |
| Theme override constructor, `getBackground`, `setBackground`, four `setBackgroundInset…` setters | The native theme and caller palette already apply. Per-dialog theme overlay and directional background insets have direct public mappings and are missing in Dart. Native XML can configure dialog shape/tint, typography, heading/body styles, button state selectors and window attributes. Swapping an arbitrary drawable is separate from tinting the installed Material shape, and needs its own surface, inset and hit-behavior contract. |

[Pinned MDC builder](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/dialog/MaterialAlertDialogBuilder.java) ·
[Pinned MDC component styles and roles](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/Dialog.md) ·
[Android dialog guide](https://developer.android.com/develop/ui/views/components/dialogs) ·
[AppCompat builder](https://developer.android.com/reference/androidx/appcompat/app/AlertDialog.Builder) ·
[AppCompat instance API](https://developer.android.com/reference/androidx/appcompat/app/AlertDialog) ·
[Android dismissal API](https://developer.android.com/reference/android/app/Dialog#setCanceledOnTouchOutside(boolean))

## Proposed public API

Keep `showDialog<T>(context:…, builder:…)` and the current `AlertDialog<T>`
constructor for a message/confirmation. Keep `title`, `content` and existing
action fields source-compatible. Add named constructors only for genuinely
different body semantics. The proposal has one entry point and one typed
close operation.

The [complete Dart declarations and caller examples](alert-dialog-proposed-api.dart.txt)
are the review surface. They include shared confirmation and prompt,
platform-specific lists and content, native Android style options, and the
separately gated live-update subset. All are proposed extensions, with
verification dependencies below.

| Factory or constructor | Proposed behavior |
| --- | --- |
| `AlertDialog<T>` | Current `Text? title`, `Text? content`, `List<AlertDialogAction<T>> actions = const []`. Add optional `AndroidAlertDialogOptions? android` for Android presentation options. |
| `AlertDialog.prompt<A>` | Same title, message and actions. Add required `List<AlertDialogField> fields` and optional Android options. UIKit configures actual `UITextField`s with `addTextField`. Android hosts existing native single-line editors in the Material custom body slot. The factory returns a direct declarative root with a typed `Map<String, String>` snapshot. |
| `AlertDialog<T>.android` | Android stock title/message/actions with optional custom title placement. This constructor also allows a custom title independently of a list or custom body. |
| `AlertDialog<T>.androidItems` | Optional `Text? title`, required `List<AlertDialogItem<T>> items`, optional actions and Android options. Each item has required `Text label` and optional `T? result`. Tapping a row natively dismisses and returns that result. |
| `AlertDialog.androidSingleChoice<A>` | Optional title, required `List<Text> items`, `int? initialIndex`, optional actions and Android options. An unset index means no initial selection. Closes with an optional typed `int?` snapshot. |
| `AlertDialog.androidMultiChoice<A>` | Optional title, required `List<Text> items`, `Set<int> initialIndices = const {}`, optional actions and Android options. Initial indices must refer to declared rows. Closes with an optional typed `Set<int>` snapshot. |
| `AlertDialog<T>.androidContent` | Optional title, required retained body builder, optional native body insets, actions and Android options. The measured widget subtree occupies `setView`. Native title and actions remain outside that subtree. |
| `AlertDialog<T>.androidLayout` | A named compiled Android layout resource instead of a retained body builder. Android inflates the custom body in the dialog theme. The route returns the closing action value. XML view bindings or exporting arbitrary child values would require a native integration contract. |

Android-only constructors can also declare a `titleBuilder`. It gets a
separate measured `setCustomTitle` slot and replaces the stock title and icon.
Combining it with either stock slot is invalid. A retained body and custom
title can coexist after the two-viewport lifecycle is independently proven.

The data-bearing factories return `AlertDialogWithInput<A, V>`. They still
select an alert when returned directly from the existing `showDialog` builder.
Their action declarations retain the type `A`. The calling future completes
with `AlertDialogSubmission<A, V>?`, so the action's result remains distinct
from the typed input snapshot and the basic `AlertDialog<T>.actions` getter
keeps its current type.

The Android-only constructors need a matching Android host feature. An app
can choose a real alternate presentation on another platform before opening
the route. An unguarded request on an unsupported host must be diagnosed
before presentation. A possible query is
`AlertDialog.supports(context, AlertDialogFeature.androidSingleChoice, useRootNavigator: …)`,
with `prompt`, `androidItems`, `androidSingleChoice`,
`androidMultiChoice`, `androidContent`, `androidCustomTitle`,
`androidNativeLayout`, `androidIcons`, `androidAppearance`,
`androidDismissal` and `liveUpdates` as proposed feature values.
`AlertDialog.isSupported` keeps its stock base meaning. Define actual
availability and fallback in an ADR before reserving ABI.

On iOS, choose native alert actions or a real anchored menu for a short list
of immediate commands. A checkable list or complex editor belongs on a
dedicated page, in a native modal, or in retained dialog content when that
separate presentation is available. The stock alert's text fields do not
turn it into an arbitrary-content container.

**Actions and results.** Keep `child`, `result`, `style`, `enabled`,
`iosPreferred`, and `androidButton`. Add an optional `AndroidAlertIcon? androidIcon`
using the Android icon mapping above. An additive `AlertDialogAction.label`
constructor could accept a `String label` and otherwise expose the same
arguments. For prompts and persistent choice lists, `captureInput` on an
action explicitly asks for the draft snapshot. It defaults to false. It is
invalid on basic confirmations, simple item lists and custom content bodies.
Each data-bearing factory has a typed `AlertDialogSubmission<A, V>`. Its
`action` is the caller's declared result, and its nullable `input` distinguishes
an uncaptured draft from a captured radio list with no checked row. The host
reads the native fields or checked choices only for an opted-in action.

The Android stock button listener captures selection while the dialog still
exists. Its matching dismissal settles the Dart route. UIKit owns automatic
button dismissal. Capture through the matching UIKit action handler while
the controller and its native fields remain retained, then settle after
native hiding is proven. Earlier UIKit probes verified access to the field
value at native confirmation. Test composition and keyboard edge cases
before admitting the production mapping. The native host sends an action
identifier and a bounded snapshot only when requested. Dart looks up the
declared result, wraps it in immutable typed data, and resolves the same
future once. The caller maps or validates the data after awaiting it.

Native cancellation returns null. An explicit Cancel action can return a
non-null submission with a nullable `action` and no input. Explicit pop
uses the caller's typed result unchanged. Repeated native dismissal, stale
selection, and teardown must use the existing settlement and release rules.
A pre-dismiss Dart mapper could accidentally hold up or veto a native
action. A post-dismiss mapper would add a callback for work the caller can
already do after awaiting the future. The proposal uses typed data only.

**Prompt fields.** `AlertDialogField` takes a required unique `String id`
and required nonempty `String accessibilityLabel`, optional
`String? placeholder`, `String initialValue = ''`,
`bool obscureText = false`, `TextInputType? keyboardType`,
`TextInputAction? textInputAction` and
`TextCapitalization textCapitalization = TextCapitalization.none`. Reuse
existing native text-input types and admitted keyboard mappings. Native
fields own focus, selection, composition, input and accessibility. The
field identifier and choice index identify results even when visible labels
repeat. Pending
edits are sampled at native submission, bounded and copied before crossing the
host boundary. Keep secure field contents out of logs, diagnostics and
restoration metadata. Live controllers, formatters, asynchronous validation,
custom decorations and field listeners require separate input ownership.
A form that must stay open on validation should use a retained editor or a
dedicated page. The prompt must verify immediate Confirm while editing,
secure input, no value on native cancel, and explicit-pop semantics.

**Native Android options.** `AndroidAlertDialogOptions` proposes optional
`AndroidAlertIcon? icon`, `EdgeInsetsDirectional? backgroundInsets`,
`String? themeOverlay` naming a style resource in the host application,
`String? backgroundDrawable` naming a native drawable resource, and
`AndroidAlertDismissal? dismissal`. Icons accept the existing `IconData`
mapping, a named drawable, or a native theme attribute. Resolve names and
Android capabilities before presentation. The dismissal policy has `locked`, `backOnly`,
and `backOrOutside` values. Null uses the current `barrierDismissible`
mapping. A specified policy owns Android native cancellation for that alert.
Insets go to Material's four native background-inset setters and must be
finite and nonnegative. The theme resource overlays the Activity theme for
this native alert. Native component colors that differ from their Material
defaults stay authoritative. The remaining roles use the caller palette
under the existing rule. Shape, typography and stateful buttons remain
part of the documented XML component style. Android styling parameters do
not request iOS behavior. A heading icon requires a nonempty stock title.
Its role is supplemental, so the alert's meaning is complete on either
platform.

The Android component's existing native style inputs include
`materialAlertDialogTheme`, `alertDialogStyle`,
`materialAlertDialogTitleTextStyle`, `materialAlertDialogBodyTextStyle`,
the three `buttonBar…ButtonStyle` attributes, and
`backgroundTint`, `shapeAppearance` and `shapeAppearanceOverlay`. The
per-dialog theme option should select those native resources through MDC's
constructor. Supported visual customization follows the resolved native
style, while the existing palette continues to fill mapped defaults.
An explicit native background drawable uses MDC's documented
`setBackground` path. It owns its paint, so a Dart container role has no
effect on it. Preserve and verify the builder's inset and outside-hit
behavior for that path. Native body insets apply only to custom bodies and
map to AppCompat custom-view spacing. They are separate from the outer
Material insets and from padding composed inside a retained widget tree.

For a two-button confirmation, explicit Android `negative` and `positive`
are the current way to ask for Cancel and Confirm slots. Current implicit
assignment reserves explicit slots first, then gives an unassigned cancel
action the negative slot, then fills positive, neutral and negative in
declaration order. Keep this behavior during the expansion. A later change
to the implicit two-button rule needs a compatibility decision and native
layout evidence in both reading directions. The app's label or result is
not an action role.

Only appearance already updates live today. The proposed fields and native
choice controls keep their draft state live, with a fixed list and fixed
action definitions during presentation. The separately gated
`AlertDialogController` draft updates existing visible title/message text,
an existing action's enabled state and UIKit's preferred action. Null
text arguments leave slots alone. It attaches to one presentation and
becomes detached at release. Updates before attachment, after detachment,
out of range, or to a missing native text slot produce a clear diagnostic.
Reuse the mounted route's ordinary property updates. Test retained focus,
accessibility announcements, effects during native dismissal, and clear of
the preferred action before enabling the controller. Changing the action
structure, body kind, icon, layout or theme overlay is a new presentation in
this contract. The native title, message and action text supply the
accessibility labels. Verify VoiceOver and TalkBack, including focus return,
disabled targets and choice state, before marking any expansion verified.

## Flutter 3.47.2 classification

Verified against Dart 3.13.2 and Flutter framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Flutter's standard AlertDialog
is Material on iOS. Its adaptive constructor substitutes a Cupertino widget.
Natively intentionally uses the stock platform alert on either platform.

| Pinned arguments or surface | Coverage |
| --- | --- |
| `showDialog` `context`, `builder`, `barrierDismissible`, `useSafeArea`, `useRootNavigator`, `routeSettings` | Admitted with platform-specific geometry and dismissal as documented. `useSafeArea` affects retained content only. |
| `barrierColor`, `barrierLabel`, `anchorPoint`, `traversalEdgeBehavior`, `fullscreenDialog`, `requestFocus`, `animationStyle` | Stock scrim, accessible modal naming, native focus traversal and transition stay native. Android XML can style native window dimming. A real anchor belongs to a popover/menu. `NavigationPresentation.modal` is the app's full-screen alternative. Field focus can be studied with the prompt. |
| `AlertDialog` `title`, `content`, `actions` | Admitted as plain native text and declared actions. A retained body or Android custom title needs native placement for its own subtree. |
| `key` | Deferred. A stock declaration selects one retained route lifetime and is not mounted as a child widget. A key has no stock control-reconciliation meaning today. |
| `icon`, `iconPadding`, `iconColor`, `titlePadding`, `titleTextStyle`, `contentPadding`, `contentTextStyle`, `actionsPadding`, `actionsAlignment`, `actionsOverflowAlignment`, `actionsOverflowDirection`, `actionsOverflowButtonSpacing`, `buttonPadding` | Android icon is a real missing native capability. Native XML theme styles cover supported Material icon tint, native type, and layout properties. UIKit has no corresponding general paint or layout slots. Shared arbitrary Flutter styling and action-placement parameters are outside stock mapping. |
| `backgroundColor`, `elevation`, `shadowColor`, `surfaceTintColor`, `semanticLabel`, `insetPadding`, `clipBehavior`, `shape`, `alignment`, `constraints`, `scrollable` | Android palette and native style control paint and shape. Native Android background insets are a candidate with different semantics than Flutter layout padding. Both platforms own stock placement, fitting, scrolling and semantics. No shared Flutter geometry override. |
| Adaptive-only `scrollController`, `actionScrollController`, `insetAnimationDuration`, `insetAnimationCurve` and Cupertino action `onPressed`, `isDefaultAction`, `isDestructiveAction`, `textStyle`, `mouseCursor`, `child`, `key` | Native scroll and keyboard animation own those interactions. UIKit destructive/preferred/enable map to existing roles, preferred and disabled state. A callback that keeps UIKit's action open, individual style/mouse cursor and arbitrary action widget are outside stock mapping. Use retained content or an independently supported Android persistent action. |

[Pinned Flutter Material dialogs](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/dialog.dart) ·
[Pinned Cupertino alert/action](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/cupertino/dialog.dart)

## Implementation review gates

The existing abstractions are `showDialog` root selection,
`NavigationPresentation`, the detached presentation root and typed settlement,
`NativelyPickerDialog` and its stock DialogFragment, the Android retained
custom panel, the native text-input adapters, `nativeTheme`, and the current
static-icon projection. Reuse them. Dart declares immutable content and owns
typed result conversion. Natively binds native selection to the matching
retained route and releases it through the existing lifecycle. UIKit and
Material own actual presentation, focus, editing, selection and dismissal.

Review all proposed declarations together before authorizing public work.
The dependencies are distinct:

- A bounded descriptor and terminal result extension must carry native
  field snapshots and row selections through the same route identity.
  Current stock settlement transports only the action index.
- Native dialogs with measured Android title, body or both need an explicit
  content-ready contract using the existing viewport owner. Verify the
  native panel, `DialogFragment` lifecycle, keyboard and native button result
  as one feature. Android resource layouts and native body padding have their
  own inflation and accessibility verification.
- Android icon, outline, style, inset and dismissal options need matched
  native comparisons in light/dark, LTR/RTL and at the supported runtime
  floor. Validate icon and resource names before presentation. Keyboard Back,
  outside cancellation and TalkBack require real interaction evidence.
- The controller depends on verified public setters and existing route-scoped
  batching. Test updates only within the retained lifetime. Reuse the present
  palette carrier and native ownership.

Admission needs review of the complete proposal and verification of the
accepted public surface. Reuse existing native rendering, palette projection
and navigation transactions.
