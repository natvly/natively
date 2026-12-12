# Four bounded decisions needed for the original Chat design

**Status: bounded investigation approved; production contracts remain proposed.**
7 November 2026. The owner authorized preparing these contracts and focused probes,
explicitly withholding automatic approval of architecture changes. Fresh findings,
exact representations and outstanding decisions are in [CONTRACT_PROBES.md](CONTRACT_PROBES.md).
The owner approved native control sizing, suffix composition and explicit icon
leaves in composed buttons. None of those admits the mappings below. Each decision
is independent. Existing defaults and unrelated work remain outside these changes.
Relevant accepted ADRs must be amended before production implementation; this
proposal is not such acceptance. The original screen remains the acceptance case.

## H — supplementary native leading content and predecessor back title

Expected: photo/name/status immediately after the system back/count, with the
native back action/gesture retained. Current ContactHeader is a centered titleView.
AppBar.centerTitle is explicitly a compatibility no-op on iOS. Existing leading
replaces the back; NativelyIosHost sets leftItemsSupplementBackButton=false.

Smallest proposed public extension to existing IOSAppBarStyle:

```dart
// On the predecessor's AppBar: UIKit owns the next route's back title.
AppBar(ios: const IOSAppBarStyle(backButtonTitle: '7'))

// On the conversation's AppBar: the existing passive subtree is supplementary.
AppBar(
  leading: const ContactHeader(),
  ios: const IOSAppBarStyle(leadingSupplementsBackButton: true),
  actions: [ChatOptions(/* existing callbacks */)],
)
```

Both members optional. Null/false preserve today's replacement/default behavior;
clearing restores it. backButtonTitle=null restores the predecessor's ordinary
native title. A supplied count represents fictional unread count, never route
stack depth. Android retains ordinary native navigation and ignores these explicitly
iOS-only properties. centerTitle, AppBar defaults and action controls stay unchanged.

Owners: packages/natively_widgets/lib/src/app_bar.dart and existing AppBar property
validation; native/ios/Sources/NativelyIos/NativelyIosHost.swift's AppBar binding
and native route UINavigationItem. Existing subtree slot/measurement remains the
content owner; no new native view type, touch target, navigation coordinator or
transport opcode. API property/capability representation needs the corresponding
existing model/host validation. Amend ADR-0041/0045, document defaults/clearing.

[UIKit leftItemsSupplementBackButton](https://developer.apple.com/documentation/uikit/uinavigationitem/leftitemssupplementbackbutton)
is an established public mapping, as is UINavigationItem.backButtonTitle.
Native fitting may constrain the supplementary content; assess actual allocation,
RTL, long predecessor labels, 1.6× text and back swipe before choosing responsive
example composition. Do not force a custom back control or silently suppress status.

Minimal reproduction: push the current ContactHeader title with centerTitle:false;
it remains centered. Putting it in leading removes system back. Acceptance requires
both supplementary content and native back together, retained updates/clearing,
working back/menu/gesture, larger text and no clipped name/status.

## B — stretchable native bubble decoration

Expected: small incoming/outgoing tails and rounded corners at natural bubble sizes.
Current BoxDecoration supports rectangles/circles/radii; it has no tail path.
Arbitrary clipped/rotated fragments would disguise that missing capability.

Proposed admission: existing Flutter DecorationImage.centerSlice: Rect?, currently
absent from Natively. Extend DecorationImage and the existing decoration-image
measurement/serialization/native drawable owners, not the concurrent Image widget.
Use original local nine-slice bubble rasters with transparent tail margins,
fixed corner/tail regions and a stretchable interior. Eight palette/side/direction assets
are example artwork, not proprietary source or screenshot extractions. Content
padding reserves the tail; the entire bubble retains natural constrained sizing.

Native public paths: UIImage.resizableImage(withCapInsets:resizingMode:.stretch)
and Android NinePatchDrawable. The pinned Flutter contract determines source
coordinates, image scale, fit/repeat restrictions and undersized-destination behavior;
verify the complete DecorationImage public surface before admission. Native density,
RTL/matchTextDirection, loading/update/clearing and too-tight constraints require
independent comparisons. No new dependency, path renderer or layout owner.
Amend the decoration/native mapping admission; leave Image.centerSlice deferred.

Minimal reproduction: same message at short/long/multiline/quoted natural widths;
current radius-only decoration lacks a tail at every size. Acceptance must show
fixed logical corner/tail dimensions while the center stretches on both platforms.

## T — native final-line geometry and reusable trailing text composition

Expected: timestamp plus native delivery mark at the trailing edge of the final
message line when it fits; otherwise a new metadata line. Current Column always
adds a footer. TextSpan supports styled text only; adding spaces, estimating glyph
width in Dart or assuming the widest paragraph line is the final line is incorrect.

Proposed bounded extension: request optional final-line metrics through the existing
native text measurement owner, then admit one Natively extension widget,
TextWithTrailing, composed from an existing Text and a passive trailing widget.
This is not a claim to Flutter WidgetSpan semantics. Proposed constructor:

```dart
TextWithTrailing(
  text: Text(message.text, style: bodyStyle),
  trailing: MessageStatus(message: message),
  gap: 6,
)
```

The proposed default gap is 0; Chat supplies 6 explicitly. The bounded internal
baseline query and exact candidate measurement record are in CONTRACT_PROBES.md.
Its refined native comparison rejects borrowing text-view metrics for UILabel.
The proposed body instead reuses the existing passive SelectableText native owner
with interactive selection disabled, so rendering and final-line geometry have
one native owner. Ordinary Text rendering is unchanged. This opt-in mapping is
part of the requested T decision, not an already-approved implementation.

Native shaping supplies the final line's typographic rectangle, baseline and resolved
direction in paragraph coordinates, including explicit newlines/mixed scripts.
The existing Dart layout owner fits both allocations within parent constraints:
use the final line if its occupied interval leaves the trailing allocation plus gap;
otherwise put trailing on the next line. Ambient direction determines the bubble's
trailing edge independently of message glyph direction. Preserve natural width,
text scale and quoted-content minimum width; don't truncate content to fit metadata.
Text and trailing native leaves retain their separate semantic identities.

Owners: natively_layout intrinsic measurement contract, natively/FFI measurement
request/result representation and corresponding UIKit TextKit / Android StaticLayout
measurement hosts; natively_widgets text composition. This requires a versioned
optional measurement result/capability (old hosts must reject requests clearly,
ordinary text measurement unchanged), layout conformance/invariants and ABI tests.
Exact wire fields/version must be recorded in an ADR amendment before implementation;
this proposal authorizes no unrelated text attachments or transport redesign.

Public native line APIs exist; exact bidi/last-line fitting and trailing baselines
need a narrow native comparison before production. Minimal reproduction: long quote
with short body 'Yes', multiline body and RTL body with LTR timestamp. Current own-line
footer persists. Acceptance includes both fitting and wrapping final-line cases,
retained keys, native measurement and tight constraints on both platforms.

## K — actual intermediate keyboard geometry through the existing environment path

Expected: composer and viewport follow actual native interactive keyboard movement,
including reversal/cancellation, while native gestures/editing remain authoritative.
Current iOS will-change publishes a positive target endpoint; zero waits for did-hide.
Android uses onApplyWindowInsets without an admitted continuous-motion mapping.
ADR-0036 is proposed/blocked and its idle synchronous handoff cannot handle a
keyboard dismissal nested inside a native commit.

Proposed smallest ownership correction: admit **observed intermediate occlusion**
in the existing environment/insets path. UIKit's UIKeyboardLayoutGuide and Android
WindowInsetsAnimation.Callback.onProgress supply actual local geometry. Existing
runtime scheduling stages the latest actual environment and performs normal Dart
layout and canonical commits after native callbacks/active commits return. Do not
recursively flush an active commit. No new public Scaffold parameter, layout owner,
transport shape or second keyboard animator is proposed. Existing MediaQuery.viewInsets
continues to describe local occlusion; resizeToAvoidBottomInset keeps its contract.

On iOS, observe actual guide geometry during native layout callbacks; the reused
probe already records all 75 distinct guide positions in layout callbacks, so a
new display-frame observer is unnecessary and excluded. Request the existing runtime
frame service after publishing an observed environment change; do not interpolate
notification targets or use a guessed keyboard height/duration. On Android API30+ use onProgress
actual insets through the same environment owner; on earlier Android retain and
explicitly test the established endpoint fallback. The supported iOS deployment
starts at 17.4, after the guide's iOS 15 introduction; no pre-guide fallback is
newly claimed.
Exact availability/capability and observer disposal belong in the ADR amendment.

Owners: existing NativelyIosHost environment observers, NativelyAndroidHost /
NativelyViewGroup insets adaptation, bootstrap.updateEnvironment and existing runtime
frame scheduler. Dart retains structural constraints/frames; native platform retains
keyboard/focus/selection/scroll physics. No Auto Layout constraints on Dart structural
nodes, inputAccessoryView reparenting, gesture replay, offset replay, new queue/epoch
or synchronous commit reentrancy. This replaces ADR-0036's endpoint-only candidate,
not its guard with a more permissive guard.

Reused independent evidence: the UIKit guide probe records 75 distinct positions
in 1,000 samples with one retained editor, while ordinary model keyboard notifications
supply endpoints. It proves geometry availability, not Natively latency/acceptance.
The first approved bounded implementation must establish that normal existing
frame scheduling consumes intermediate geometry without the growing blank strip,
including nested hide/cancel, and without a second correction/animation path. If that
fails, stop and present the exact scheduler boundary; this proposal does not authorize
another synchronization mechanism. Amend ADR-0016/0036 and the native presentation
contract after owner approval, with integrated motion remaining an acceptance gate.

Minimal reproduction: type a multiline draft, slowly drag the native list downward,
reverse before release, then complete dismissal/reopen; record keyboard/composer edges
and viewport at multiple intermediate frames, both at end and in older history.
Acceptance is continuous measured motion plus preserved selection/draft/native ID,
not endpoint images. Android's native dismissal behavior is assessed independently;
it must not be forced to mimic an unsupported iOS gesture.

## Common approval boundary

These are native mapping/measurement/interaction contract extensions, requiring the
owner's decision under AGENTS.md. No production implementation is authorized by
writing this file. After approval, verify the pinned Flutter baseline for each
Flutter-like class touched, record intentional Natively extensions, amend relevant
ADRs first and add independently grounded regressions. Finish the combined Chat
screen, rather than stopping after API/probe completion.
