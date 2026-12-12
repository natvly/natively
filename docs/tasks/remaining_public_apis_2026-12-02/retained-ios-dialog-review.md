# Centered retained showDialog on UIKit

> Historical record. See the [current dialog contract and verification](dialog-extensions-validation.md) for changes to this scope.

On 12 December 2026 the owner approved the centered widget presentation.
The following call now opens a centered panel on a paired iOS host.

```dart
showDialog(
  context: context,
  builder: (context) => const Text('Hello Dialog'),
);
```

The existing iOS 27 iPhone 18 Pro Max test passed both appearances.
The centered plain Text had no sheet ancestor and outside dismissal returned
null. A locked AlertDialog.custom editor accepted text and a FilledButton
returned true. A subsequent stock confirmation was a UIKit alert.
Android Pixel 9 Pro API 36 passed both appearances with the same public
declarations, including the negative Cancel and positive Discard slots.

## Original platform boundary

UIKit's stock `UIAlertController(.alert)` owns titles, messages, actions
and its own text fields. UIKit explicitly prohibits altering its private
view hierarchy and supplies no public retained-content slot. The regular
`Text` in the example is a widget, so its layout, accessibility and future
composition stay with the existing retained tree. Stock UIKit alerts
ignore backdrop taps, including the verified actionless case.

The independent iPhone 18 Pro Max comparison already found that UIKit
form presentations placed the control at y=809.24 points in compact
portrait, with or without the iOS 27 center preference. Apple's native
popover requires a real view or item anchor. This call has none. On
compact size classes the popover ordinarily adapts to a form sheet. An
arrowless viewport anchor would change the interaction contract.

Apple documents `UIModalPresentationStyle.custom` with
`UIPresentationController` for a centered arbitrary view controller.
Use that public boundary for the retained iOS path. Android already uses
`MaterialAlertDialogBuilder.setView` for the same content contract.

[UIKit stock alert](https://developer.apple.com/documentation/uikit/uialertcontroller) ·
[Popover anchoring](https://developer.apple.com/documentation/uikit/uipopoverpresentationcontroller/sourcerect) ·
[UIKit custom presentations](https://developer.apple.com/library/archive/featuredarticles/ViewControllerPGforiPhoneOS/DefiningCustomPresentations.html) ·
[Comparison evidence](dialog-correction-review.md#native-evidence-on-11-december-2026)

## Proposed ownership

| Owner | Responsibility |
| --- | --- |
| UIKit | Presenting and presented controller containment and actual transition lifecycle. Public container safe area and the existing keyboard observation. Native widgets, focus, IME, and accessibility delivery. Use the existing UIKit animator by supplying no custom animator and request `.crossDissolve` for the centered presentation. Verify the resulting OS transition on device. |
| Natively's iOS adapter | One `UIPresentationController` for the existing retained route. Choose a centered frame within the current usable native container, a semantic system surface, native layout margins, and a single dimming control. Define and enforce outside-tap and accessibility Escape policy. Gate visual admission on the existing route readiness proof. |
| Dart | Builder evaluation and retained identity. Run the existing layout under a bounded width and height offer, then publish the child's fitted dimensions. The existing Navigator owns typed results and duplicate/stale event handling. |

The frame uses the current presentation container's safe area and native
layout margins. Exclude a visible docked keyboard using the host's
existing keyboard geometry in that container's coordinates. Center within
the remaining rectangle. Include native directional padding around the
retained body. For the initial visual review use
`UIColor.secondarySystemBackground` with continuous corners and a
scrim. The scrim, corner radius and native margins are adapter policy.
UIKit supplies their drawing primitives and dynamic colors. The
presentation has no stock-alert title or button choreography.

`barrierDismissible: true` authorizes an outside tap or accessibility
Escape through one existing native-dismissal transaction. UIKit
`dismiss(animated:completion:)` completes the action and detachment
authorizes the result. The locked control still blocks interaction with
the presenter and accepts explicit Dart pop. No swipe recognizer is added.
Set the native modal accessibility scope and test that the presenter is
excluded, the plain Text is exposed, and a real eligible Escape dismisses.
`useSafeArea` retains its Dart subtree behavior. Native window placement
keeps the outer card inside the usable region either way.

### Existing abstractions reused

- `_DialogRouteSpec`, `_DialogBuilder` and `_MountedNavigationState`
  still choose the presentation before `PREPARE`, preserve the route
  context and mount the same measured retained tree.
- `NativePresentationRoot` and the existing measured offer keep maximum
  constraints separate from actual bounds. Only this configured iOS
  route uses a loose width as well as height. Existing sheet and
  Android width constraints keep their established behavior.
- `NativelyRouteViewController` and its normal metrics, generation,
  root frame, and current-generation readiness proof carry the fitted
  content. Use the measured root size to update the native presentation
  before first visible admission and when content resizes. An unmeasured
  or stale root must never flash at its provisional maximum.
- `NativelyPageNavigation` keeps presentation identity, ownership,
  rollback, typed dismissal and release. Reuse its ordinary native
  overlay settlement for the backdrop action and its existing
  programmatic pop completion. Keep stock alerts and normal sheets on
  their existing controllers.
- The host keyboard observation already uses the UIKit keyboard layout
  guide and samples keyboard overlap. Use that source for outer
  placement. The child uses the same sampled viewport so one keyboard
  occlusion is not subtracted twice.

A custom presenter is needed only because UIKit has no stock
unanchored modal with an arbitrary content slot. Add one scoped
configured presentation and paired-host capability through the existing
navigation wire. Preserve the ordinary content-ready, result and release
events. Identifiers remain unallocated pending review. All required UIKit
primitives are available on Natively's iOS 15 deployment target. A paired
host binary without the centered retained capability should report
unavailable for that path before presentation. The older sheet fallback
would violate the intent of this correction.

## Acceptance before SDK update

1. Run the exact public Text builder in light and dark on an approved
   visible compact iPhone. Find exactly the declared text, confirm
   centered actual geometry from native bounds and dismiss through the
   default native-backed outside target. Check that no sheet or
   synthesized actions appear. Verify live system appearance.
2. Run an ordinary editor builder. Check content growth and shrink,
   keyboard show and hide, preserved editor identity and draft, in-place
   updates, safe-area behavior, rotation, and one explicit typed result.
3. Check lock, repeated native or explicit dismiss, accessibility
   targets and Escape where available, and a paired host without the new
   capability. Recheck ordinary sheets and stock AlertDialog unchanged.
4. Run Android public retained and stock regressions. Update the
   standalone FreshLine SDK from matching verified sources, preserve all
   authored files and identifiers, and build both app targets.

The independent UIKit prototype ran two tests per appearance on iPhone 18
Pro Max with iOS 27. The light and dark runs each passed. A plain “Hello
Dialog” label appeared centered and an outside tap dismissed it once. A
locked editor retained its draft through size and keyboard changes and
returned one explicit result. A separate macOS geometry test covered natural
fit, docked keyboard bounds, overflow clamping and an out-of-bounds keyboard.
These results cover the UIKit prototype. The production public-path checks
above remain open.
