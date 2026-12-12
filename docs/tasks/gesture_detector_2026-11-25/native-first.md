# Native-first gesture mapping assessment

The owner retains UIKit and Android ownership of recognition and gesture
winners. The existing event transport can deliver outcomes chosen by the
platform. The previous proposal to route and arbitrate among app detectors
in Natively was withdrawn.

**Disposition** The complete pinned widget stays unadmitted under this
ownership contract. The incompatible touch cases are reproducible on both
platforms. They are release blockers even when every required input device
is available. The framework and ABI have no implementation changes from
this task.

## Release-blocking differences

### Overlapping siblings select different candidate sets

The Flutter oracle places a tap detector above an overlapping drag detector.
A drag across the translucent foreground reaches the lower detector, while
a tap reaches the upper one. The foreground still participates in Flutter
hit testing. Changing it to opaque excludes the lower target.

Stock UIKit on iOS 27 and Android 17/API 37 reproduced this routing
difference using touch input. The interactive foreground received taps and
the lower sibling received no drag. Making the foreground passive let the
lower sibling recognize the drag and removed the foreground from recognition.
On Android, a standard foreground tap detector took down and declined to
handle movement. The underlying recognizer still had no stream. UIKit
returns one view from hit testing, and a recognizer on a different sibling
is outside the selected view's ancestor chain. [UIKit hit
testing](https://developer.apple.com/documentation/uikit/uiview/hittest(_:with:))
· [UIKit recognizers](https://developer.apple.com/documentation/uikit/uigesturerecognizer)
· [Android ViewGroup dispatch](https://developer.android.com/develop/ui/views/touch-and-input/gestures/viewgroup)

A recognizer attached to a common ancestor can receive touches destined for
its descendant. Discovering conditional overlapping candidates on behalf of
both logical siblings at that boundary would add Natively hit routing. The
owner's constraint excludes that approach. This hard conflict uses ordinary
touch input and exists independently of pressure, pointer or trackpad
hardware.

### Final recognition does not provide the entire Flutter provisional lifecycle

A pinned Flutter nested-tap trace records inner and outer tap-down after
100 ms, inner tap on release, and outer cancel. On Android, ordinary nested
on-touch listeners produced inner down and inner tap only. Giving the parent
an observational Android detector through `onInterceptTouchEvent` without
intercepting resulted in both recognizers calling single-tap-up. Its outer
recognizer received no native loss outcome. Suppressing that outer success
would require introducing a winner policy or changing which native
recognizer sees the sequence.

UIKit public failure dependencies are appropriate when a relationship is
expressible, for example waiting for a double-tap recognizer to fail before
allowing a single tap on the same view. A stock discrete recognizer invokes
its target on recognition and sends no action when it fails. A UIKit view
can report a genuine cancellation after its delivery is cancelled, but a
native view cancellation is distinct from the failure of one recognizer
among several that considered the same touch. Reproducing the pinned
provisional deadline and recognizer-specific cancel would require additional
semantics. [UIKit recognizer state
machine](https://developer.apple.com/documentation/uikit/about-the-gesture-recognizer-state-machine)
· [Android gesture
callbacks](https://developer.android.com/reference/android/view/GestureDetector.OnGestureListener)

### `onTapMove`

Flutter 3.47.2 declares this parameter but never wires it into the widget's
tap recognizer. The focused oracle confirms silence both alone and with
`onTap`. The upstream low-level recognizer test confirms that
`TapGestureRecognizer` itself can dispatch it. The owner declined an
invented widget interpretation. Exact pinned widget behavior would be a
documented omission, which conflicts with the delegated requirement to
provide a functional callback for every parameter. Public admission would
require an explicit compatibility decision even if other conflicts were
resolved.

## Native capability by behavior

A mapping in this table is scoped to the cited primitive or measured
composition. It does not establish application end-to-end compatibility.

| Semantics | Native forwarding or configuration | Contract that still needs a decision or evidence |
| --- | --- | --- |
| Layout and identity | Use existing Dart sizing, placement and reconciliation. A view-backed native wrapper can expose local bounds, while existing controls keep their own identities. | Bounded/unbounded layout, transforms, retained configuration, and route retirement need framework-level coverage. Native dispatch and Flutter render-tree hit participation can differ for noninteractive painted children. |
| Primary tap, tap-up, double tap | UIKit has native tap recognizers with tap count and public failure dependencies. Android supplies single-tap-up and double-tap listeners. A recognized tap can supply its final location. | Independently forwarding native down/up can yield phases different from the Flutter accepted tap callbacks. Native single/double conflict policy, second-down detail and rejection ordering need evidence. |
| Primary long press | UIKit's continuous recognizer reports began, changed, ended and active cancellation. Android's standard recognizer reports long-press recognition. | The Flutter provisional down/cancel and post-recognition move/end/velocity do not correspond to the Android standard long-press listener. Correlating continued input to an existing native long press is a candidate for adaptation. Natural velocity and terminal behavior are unverified. |
| Secondary and tertiary tap/hold | Android reports an action button and button state. UIKit exposes button mask and touch types. | Hardware was not exercised. The existence of a button mask does not establish tertiary or simultaneous-button delivery, button identity during a hold, or a reliable mapping through default native control behavior. |
| Directional drag and pan | `UIPanGestureRecognizer` reports recognized phase, translation and velocity. Android has native motion/scroll/fling callbacks and a velocity tracker. Physical scroll retains the native scroll owner. | Flutter directional recognizers can compete with one another or a scroll. Axis projection of a native winner is a payload calculation. Selecting which axis or detector wins or changing an already accepted native gesture is a policy decision. On `.down`, preserving the admitted stream's native initial contact can be a detail conversion. Pinned provisional timing and acceptance remain separate. |
| Touch scale and rotation | UIKit has separate pinch, rotation and pan recognizers. Android scale reports focus and spans and individual pointer data is available. A rotation value or coordinate unit can be converted from native data when available. | Neither stock recognizer admits the full Flutter one-pointer pan and combined scale lifecycle with pointer-count rebasing. Starting and ending a combined gesture from independent recognizers requires defining a new recognition lifecycle. Android scale exposes no rotation callback. A pointer-angle calculation alone does not solve recognition ownership. |
| Force press | UIKit exposes touch force and its maximum. Android exposes pressure and input-device ranges. Android deep press is a classification rather than a continuous force lifecycle. | Flutter threshold crossing chooses recognition and can beat a long press or drag. Implementing this winner and emitting Flutter start/peak from raw pressure exceeds ordinary forwarding. No supported native mapping to all four callbacks has been established. Physical capability was not measured. |
| Trackpad | UIKit has indirect pointer touch types and scroll-enabled pan; indirect pinch and rotation can be delivered separately. Some Android inputs report two-finger swipe or pinch classifications. Applying the configured conversion to a native accepted pan-zoom is a payload calculation. | Platform and driver delivery, OS availability, genuine pinch vs scrolling, desktop-class external mouse distinction and compatible session lifecycle remain unverified. A wheel event must not be assumed to be a trackpad gesture. The pinned Android embedder recognizes a mouse-source, buttonless pan pattern, so native API availability does not by itself establish Flutter baseline delivery. |
| Device filtering | Android exposes tools and input sources. UIKit has allowed touch types and a delegate for admission. | Filters require evidence for mouse versus indirect trackpad, stylus versus inverted stylus, unknown and indirect input configuration. Filter update during an active stream is unverified. |
| Accessibility | Native activation, context/long-click and exposed accessibility actions have documented hooks. Excluding detector actions while retaining native children is a composition requirement. | Flutter sends synthetic detail coordinates, delta and velocity through its tap, long-press and drag callbacks on semantic actions. No input gesture produced those samples. Forwarding the native semantic action is distinct from generating that Flutter callback sequence. Native screen-reader actions, independent child focus and exclusion need application verification. |

Platform references for the table include [UIKit touch
force](https://developer.apple.com/documentation/uikit/uitouch/maximumpossibleforce),
[UIKit scroll-enabled
pan](https://developer.apple.com/documentation/uikit/uipangesturerecognizer/allowedscrolltypesmask),
[UIKit custom accessibility
actions](https://developer.apple.com/documentation/uikit/uiaccessibilitycustomaction),
[Android MotionEvent](https://developer.android.com/reference/android/view/MotionEvent),
[Android scale
detector](https://developer.android.com/reference/android/view/ScaleGestureDetector),
and [Android accessibility
actions](https://developer.android.com/reference/android/view/accessibility/AccessibilityNodeInfo.AccessibilityAction).

## Compact probe results

### Flutter 3.47.2

137 tests passed under the pinned Flutter SDK. This includes four focused
widget tests and the unmodified upstream widget and tap, double-tap,
long-press, drag, scale and force recognizer suites. The focused tests cover
nested callback order, overlapping candidates, the unused tap-move parameter
and both scale-factor axes. These tests use Flutter events rather than
platform input. [Focused oracle](oracle/ownership_test.dart.txt)

### Android 17 / API 37

Pixel 10 Pro existing AVD. A standalone platform-views probe received actual
Android input injected through adb. Tap and swipe positions came from the
Android accessibility tree. The foreground overlap detector accepted down
and single-tap-up, with a false return for scroll. The foreground in the
pass-through variant was nonclickable and installed no touch listener.

| Interaction | Observed Android callbacks |
| --- | --- |
| Nested views with stock gesture listeners | `innerDown,innerTap` |
| Parent observes via native intercept hook without intercepting | `outerDown,innerDown,outerTap,innerTap` |
| Drag over the foreground tap target | `topDown` |
| Tap over the foreground tap target | Additional `topDown,topTap` |
| Drag over the same area with a passive foreground | `lowerDown,lowerPan` |
| Tap the child standard Button, then tap the row body | `button`, then `rowDown,rowTap` |
| Swipe over row inside native ScrollView | `rowDown,rowCancelInput,scroll` |

`rowCancelInput` records the platform's `ACTION_CANCEL` reaching the losing
touch target. This is a real native cancellation and can be forwarded.
It does not establish the pinned tap recognizer's 100 ms down deadline
or its rule for dispatching cancel only after a reported down.
The probe installed no production Natively code and does not verify
Natively event delivery, routing or lifecycle.

### UIKit on iOS 27.0

An existing iPhone Air simulator ran a standalone scene-based UIKit probe.
XCUITest delivered taps, drags, a scroll swipe and a sustained press against
real views. The overlap had identical frames for the front tap and lower
pan, with ordinary UIKit hit testing in both variants.

| Interaction | Observed UIKit outcomes |
| --- | --- |
| Nested tap recognizers, default configuration | Only inner target action |
| Nested tap recognizers, outer requires inner to fail | Only inner target action |
| Drag then tap over interactive foreground | No action on drag. Foreground tap on tap. |
| Drag over same area with noninteractive foreground | Lower pan starts |
| Tap child UIButton, then tap row text outside it | Native button action, then row tap. Same with the optional control-excluding delegate. |
| Swipe over a tappable row inside UIScrollView | Native scroll starts. Row tap does not fire. |
| Sustain press on a stock UILongPressGestureRecognizer | Native began and ended actions |

These observations are scope-limited to stock views. XCTest found a
tappable UILabel under the button element type in some cases. The targeted
rerun selected the same element without assuming its accessibility role.
The accessibility tree was inspected for targeting. Screen-reader
activation was outside this probe. An iOS 26.4 run stalled before
interaction, so the results apply to iOS 27.0.

### Verification still needed for any revised release contract

Application interactions, native Back/predictive Back, native text-selection
coexistence, multitouch integration, VoiceOver/TalkBack activation, physical
pressure input, external mouse buttons and physical trackpad gestures remain
unverified. Keyboard/Switch Control and older supported runtime execution
also remain unverified. No claim is made about behavior that depends on
these inputs or availability boundaries.
