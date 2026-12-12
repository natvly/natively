# Stock alert and arbitrary dialog review

`AlertDialog` remains a stock evidence and public-shape proposal. The
separate builder entry is [verified as experimental](show-dialog-validation.md)
under [ADR-0077](../../adr/0077-native-retained-dialog.md).

The current scope uses `showDialog(builder:)` for app-provided confirmations
and other retained content. The separate stock-alert API is deferred. Resume
that proposal if a caller needs platform-owned alert titles, messages and
button layout.

## Observed native lifecycles

On iOS 26.4, the stock `UIAlertController` `.alert` ignored a physical tap
outside. The native positive and Cancel handlers ran after their alert
had detached from its presenter and UIWindow. Both handlers observed no
active transition coordinator. Programmatic dismissal had its own native
completion after detachment. An earlier disposable attempt to install the
ordinary `UIAdaptivePresentationControllerDelegate` failed explicitly:
UIKit raised `NSInternalInconsistencyException` for changing an alert
presentation controller's delegate. The stock action probe passed after
removing that assignment. [UIKit alert controller](https://developer.apple.com/documentation/uikit/uialertcontroller),
[UIKit alert action](https://developer.apple.com/documentation/uikit/uialertaction).

On Android API 24, default-themed MDC `MaterialAlertDialogBuilder` rendered
the native alert. The positive accessibility action and the native negative
button callback ran while the dialog was showing. Each was followed by one
dismissal with `isShowing == false`. Hardware Back produced Cancel followed
by dismissal. Programmatic dismiss produced dismissal only.
[MDC alert builder](https://developer.android.com/reference/com/google/android/material/dialog/MaterialAlertDialogBuilder).

On 11 December 2026 the independent MDC stock-alert probe repeated the
ordering on the existing Pixel 9 Pro emulator (API 36) in light and dark.
The sampled panel was `#EBE6EF` in light and `#2B2930` in dark. Both
actions were visible with nonzero native bounds and exposed accessibility
click. Accessibility activation of the positive action and native
activation of Cancel each led to one matching dismissal. System Back and
programmatic dismissal had distinct observations, as on API 24.

Reproduction uses the [UIKit attachment](alert_ios_stock_probe.swift.txt),
[UIKit driver](alert_ios_stock_test.swift.txt) and
[Android driver](alert_android_stock_probe.kt.txt). All are disposable app
fixtures and leave the production presentation owner unchanged.

## Pinned Flutter contract

The [pinned oracle](dialog_alert_oracle_test.dart.txt) passed on Flutter
3.47.2 / Dart 3.13.2 at `d3b14c876900e553bc736ca19295fc09e3853e8e`,
fixture schema 1, 3 December 2026. `showDialog<int>` hosted an editable
stateful subtree. An `AlertDialog` action updated the dialog in place while
preserving its entered text. The result remained pending until a second
action called `Navigator.pop(1)`. A repeat presentation returned null on
explicit dismissal.

| Flutter surface | Compatibility decision needed |
| --- | --- |
| `AlertDialog` `key`, `title`, `content` | A bounded native alert can project plain `Text` to title and message. Flutter also accepts arbitrary drawn or interactive content in these slots. |
| `actions` | Flutter accepts arbitrary widgets and callbacks that can keep the alert open. Stock native alert actions normally close the alert. A typed value per native action could support the bounded case if its distinct contract is approved. |
| `icon`, `iconPadding`, `iconColor`, `titlePadding`, `titleTextStyle`, `contentPadding`, `contentTextStyle`, `actionsPadding`, `actionsAlignment`, `actionsOverflowAlignment`, `actionsOverflowDirection`, `actionsOverflowButtonSpacing`, `buttonPadding` | Platform styles and layout differ. The bounded contract would retain stock native fitting and action layout. |
| `backgroundColor`, `elevation`, `shadowColor`, `surfaceTintColor`, `semanticLabel`, `insetPadding`, `clipBehavior`, `shape`, `alignment`, `constraints`, `scrollable` | The native alert owns geometry, scrolling, appearance and accessible modal policy. A shared mapping for each field has not been verified. |
| `AlertDialog.adaptive` additional `scrollController`, `actionScrollController`, `insetAnimationDuration`, `insetAnimationCurve` | Flutter's adaptive constructor forwards these to its Cupertino widget in relevant contexts. Native stock alert controllers own those interactions. |
| `showDialog<T>` `context`, `builder`, `barrierDismissible`, `barrierColor`, `barrierLabel`, `useSafeArea`, `useRootNavigator`, `routeSettings`, `anchorPoint`, `traversalEdgeBehavior`, `fullscreenDialog`, `requestFocus`, `animationStyle` | Existing Navigator can own scope, typed results and route settings. A native presentation that can attach ordinary Dart layout must establish geometry, safe-area, focus, barrier and dismissal semantics before admitting this entry. A stock alert alone does not host the builder contract. |

## Scope for review

A bounded native alert can reuse the existing route settlement owner with
one immutable title, message and action-value configuration. UIKit's
matching action callback can carry its native detachment observation.
Android captures the action and settles at `onDismiss`. Programmatic pop
keeps its existing separately owned completion. This needs review of the
public shape and the UIKit availability scope before production. Using the
existing UIKit sheet delegate unchanged is ruled out by the actual alert
runtime. A general `showDialog<T>` needs separate evaluation of a native
floating presentation that genuinely hosts the retained Dart viewport.

The [retained native dialog trial](retained-dialog-validation.md) established
editable content retention, explicit result settlement, and stock dismissal
on both platforms. It records the iPhone and Android geometry differences
and the sizing decision needed for the public builder entry.

### Public API decision

The separate stock alert entry was declined. The [dialog correction review](dialog-correction-review.md) audits the familiar AlertDialog/showDialog composition and the native action boundary.

For a stock-alert implementation, reuse typed Navigator settlement and the
existing stock Android picker precedent for holding a value until dismissal.
UIKit needs a stock alert attachment with its own public action and
programmatic dismissal observations. The existing form-sheet delegate and
Dart content viewport do not belong on that controller. A reviewed public
action contract and an independently negotiated host descriptor remain
prerequisites. The initial slice should expose the platforms' normal
affirmative and cancel roles. A cross-platform destructive appearance
requires separate evidence because MDC's positive slot does not define
UIKit's destructive role.
