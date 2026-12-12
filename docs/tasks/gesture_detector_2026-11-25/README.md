# GestureDetector baseline audit

- **Date** 2026-11-25
- **Flutter API verified** Flutter 3.47.2, Dart 3.13.2
- **Framework revision** `d3b14c876900e553bc736ca19295fc09e3853e8e`
- **Engine revision** `a804b261645ef8c13eb3d5c44a5c2fb0340c5539`
- **Evidence schema** 1

The local oracle was clean and at the exact `3.47.2` tag. The Flutter SDK's
own `--version --machine` confirmed these pins. The table covers the 66
constructor arguments, including 58 callback arguments, and the corresponding
widget fields. The names in each row are individually listed. The proposed
feature belongs to `natively_widgets` for declarative configuration and Dart
callbacks, backed by a Class C native input subsystem in the two hosts.
Canonical mutation/event records belong to `natively_native_model` and their
encoding to `natively_ffi`.

## Constructor and public fields

Absent callbacks and the optional `key`, `child`, `behavior` and
`supportedDevices` default to null. `key` is inherited from `Widget`. The
constructor is non-const. The complete detector surface is **not admitted** in
Natively. Each row records what still governs admission. No field is classified
as deferred to a separate public release.

| Baseline parameters and fields | Type and observed or source-defined contract | Admission blocker |
| --- | --- | --- |
| `key`, `child` | `Key?`, `Widget?`. The child supplies size. Childless uses the maximum parent constraints. An unbounded axis can produce invalid infinite geometry. | No detector materialization or contract tests. |
| `onTapDown`, `onTapUp`, `onTap`, `onTapMove`, `onTapCancel` | Primary. Down arrives after the press deadline or on winning, whichever occurs first. Up precedes tap. Loss after down yields cancel. The pinned widget drops move, although its recognizer can emit move. | Provisional timing differs on the native hosts. Flutter 3.47.2 provides no widget tap-move output. |
| `onSecondaryTap`, `onSecondaryTapDown`, `onSecondaryTapUp`, `onSecondaryTapCancel` | Secondary button. Same down/up/activation/cancel rules with its own handlers. | Button mask and routing need native validation. |
| `onTertiaryTapDown`, `onTertiaryTapUp`, `onTertiaryTapCancel` | Tertiary button. There is no `onTertiaryTap` constructor argument. | Button mask and routing need native validation. |
| `onDoubleTapDown`, `onDoubleTap`, `onDoubleTapCancel` | Reports the second down when a first tap has qualified, followed by success or cancellation. Test same button, distance, timeout and competition with ordinary taps. Default recognizer admits the primary button. | Needs two-tap recognition and competition rather than a second independent single-tap callback. |
| `onLongPressDown`, `onLongPressCancel`, `onLongPress`, `onLongPressStart`, `onLongPressMoveUpdate`, `onLongPressUp`, `onLongPressEnd` | Primary. Down on candidacy, cancel on pre-acceptance loss, start before long-press notification, move while held, end before up. | Hold timing, movement, cancellation, and child/native priority need validation. |
| `onSecondaryLongPressDown`, `onSecondaryLongPressCancel`, `onSecondaryLongPress`, `onSecondaryLongPressStart`, `onSecondaryLongPressMoveUpdate`, `onSecondaryLongPressUp`, `onSecondaryLongPressEnd` | Same lifecycle for secondary button. | Native button delivery and lifecycle need validation. |
| `onTertiaryLongPressDown`, `onTertiaryLongPressCancel`, `onTertiaryLongPress`, `onTertiaryLongPressStart`, `onTertiaryLongPressMoveUpdate`, `onTertiaryLongPressUp`, `onTertiaryLongPressEnd` | Same lifecycle for tertiary button. | Native button delivery and lifecycle need validation. |
| `onVerticalDragDown`, `onVerticalDragStart`, `onVerticalDragUpdate`, `onVerticalDragEnd`, `onVerticalDragCancel` | Vertical movement. Update and terminal velocity project onto the primary axis. Down is provisional. | Candidate arbitration and interaction with native scrolling unresolved. |
| `onHorizontalDragDown`, `onHorizontalDragStart`, `onHorizontalDragUpdate`, `onHorizontalDragEnd`, `onHorizontalDragCancel` | Horizontal movement. Update and terminal velocity project onto the primary axis. Down is provisional. | Candidate arbitration and interaction with native Back unresolved. |
| `onForcePressStart`, `onForcePressPeak`, `onForcePressUpdate`, `onForcePressEnd` | Same `ForcePressDetails` type. Pinned recognizer declines streams with maximum pressure ≤ 1.0, normalizes eligible samples from the reported range, and crosses thresholds above 0.4 and 0.85. End reports zero pressure at the last recorded position. | Range and samples must be available and validated. Android deep-press classification alone supplies no peak or update data. |
| `onPanDown`, `onPanStart`, `onPanUpdate`, `onPanEnd`, `onPanCancel` | Two-axis movement. The ordinary pointer path has null scalar primary delta/velocity. | Candidate arbitration and native lifecycle unresolved. |
| `onScaleStart`, `onScaleUpdate`, `onScaleEnd` | Unified pan, scale and rotation, including one-pointer focal movement, per-axis scale, pointer count, rotation in radians, and velocities. Count changes can partition the lifecycle and rebase metrics. | UIKit and Android expose different primitives. A combined adapter must preserve the oracle lifecycle. |
| `behavior` | `HitTestBehavior?`. Effective defaults are `deferToChild` with a child and `translucent` without. Values `deferToChild`, `opaque`, `translucent` in that order. Translucency adds the detector to the path without stopping lower-sibling discovery when the child does not itself hit. | Stock native hit targeting alone cannot deliver the measured overlap semantics. |
| `excludeFromSemantics` | `bool = false`. Suppress this detector's actions, leaving descendant accessibility intact. Flutter registers tap, long press and directional scrolling actions from the corresponding recognizers. Spatial callbacks use transformed local center or the synthetic drag details, and normal pointer filters do not gate assistive activation. | Native accessibility projection, focused child control and real assistive input unverified. |
| `dragStartBehavior` | `DragStartBehavior = .start`. Enum `down`, `start`. Use initial contact or accepted position. Passed to directional drags, pan and scale. Pending displacement handling also differs. | Acceptance boundary must be defined and tested, including competition and scale. |
| `trackpadScrollCausesScale` | `bool = false`. Opts trackpad pan-zoom translation into scale and keeps focal point anchored. Physical scale and rotation remain independent. | Need actual platform delivery and distinction between trackpad pan-zoom, pinch and mouse-wheel scroll. |
| `trackpadScrollToScaleFactor` | `Offset = kDefaultTrackpadScrollToScaleFactor`. Default `Offset(0, -1 / 200)`. Both components contribute through `exp(pan.x * factor.x + pan.y * factor.y)`. | Native stream and coordinate normalization are unverified. |
| `supportedDevices` | `Set<PointerDeviceKind>?`. Null admits all kinds. Empty admits no pointer stream. Values `touch`, `mouse`, `stylus`, `invertedStylus`, `trackpad`, `unknown` in baseline order. Flutter updates the filter on retained recognizers. | Native button/source/tool-type mappings and existing stream behavior after update need evidence. |

The debug constructor checks consider Start, Update and End when determining
pan, scale, horizontal drag and vertical drag presence. It rejects pan plus
scale, and rejects both directional drags plus either pan or scale. Both
directional drags without pan/scale are valid despite the constructor doc
comment. Down-only and cancel-only handler registrations do not trigger
these conflicts. That does not remove those handlers from recognition.
Inherited diagnostic API adds `startBehavior` to `debugFillProperties`.
Pinned detector internals take `DeviceGestureSettings` from MediaQuery and
the multitouch drag strategy from ScrollConfiguration. The default is
average boundary pointers on iOS and latest pointer on Android.
`RawGestureDetector`, recognizer factories, and `Listener` are separate
public APIs and are outside this task.

## Callback signatures

All aliases return void. Names in the table are the suffix after `Gesture`.

| Alias suffix | Single argument, or none |
| --- | --- |
| `TapDownCallback` | `TapDownDetails` |
| `TapUpCallback` | `TapUpDetails` |
| `TapMoveCallback` | `TapMoveDetails` |
| `TapCallback`, `TapCancelCallback` | None |
| `LongPressDownCallback` | `LongPressDownDetails` |
| `LongPressStartCallback` | `LongPressStartDetails` |
| `LongPressMoveUpdateCallback` | `LongPressMoveUpdateDetails` |
| `LongPressEndCallback` | `LongPressEndDetails` |
| `LongPressCallback`, `LongPressUpCallback`, `LongPressCancelCallback` | None |
| `DragDownCallback` | `DragDownDetails` |
| `DragStartCallback` | `DragStartDetails` |
| `DragUpdateCallback` | `DragUpdateDetails` |
| `DragEndCallback` | `DragEndDetails` |
| `DragCancelCallback` | None |
| `ScaleStartCallback` | `ScaleStartDetails` |
| `ScaleUpdateCallback` | `ScaleUpdateDetails` |
| `ScaleEndCallback` | `ScaleEndDetails` |
| `ForcePressStartCallback`, `ForcePressPeakCallback`, `ForcePressUpdateCallback`, `ForcePressEndCallback` | `ForcePressDetails` |

Tap aliases serve all button families, and double tap uses the tap, tap-down
and tap-cancel aliases. Long press aliases serve all three button families.
Drag aliases serve both directional families and pan. Natively already defines
`GestureTapCallback` in foundation and should reuse it.

## Detail constructors and properties

All arguments are named. Unless listed otherwise, positioned details have
`Offset globalPosition = Offset.zero` and an optional `Offset? localPosition`
constructor argument. The public `localPosition` field is non-null and
defaults to `globalPosition`. These are logical coordinates. `Velocity` is
expressed in logical pixels per second. The whole table remains not admitted
with the detector callbacks that produce it.

| Type | Constructor and public fields beyond the shared position pair |
| --- | --- |
| `TapDownDetails` | Nullable `PointerDeviceKind? kind`. |
| `TapUpDetails` | Required non-null `PointerDeviceKind kind`. |
| `TapMoveDetails` | Required non-null `kind`, `Offset delta = Offset.zero`. Its recognizer reports global `delta`. |
| `LongPressDownDetails` | Const. Nullable `kind`. |
| `LongPressStartDetails` | Const. Shared positions only. |
| `LongPressMoveUpdateDetails` | Const. `Offset offsetFromOrigin = Offset.zero`, optional `Offset? localOffsetFromOrigin` stored non-null and defaulting to the global offset. |
| `LongPressEndDetails` | Const. `Velocity velocity = Velocity.zero`. |
| `DragDownDetails` | Shared positions only. |
| `DragStartDetails` | Nullable `Duration? sourceTimeStamp` and `PointerDeviceKind? kind`. |
| `DragUpdateDetails` | Required `globalPosition`. Nullable `sourceTimeStamp` and `kind`. `Offset delta = Offset.zero`, `double? primaryDelta`. When supplied, primary delta must match one axis and the other component must be zero. |
| `DragEndDetails` | `Velocity velocity = Velocity.zero`, `double? primaryVelocity`. When supplied, primary velocity must match one axis and the other component must be zero. |
| `ScaleStartDetails` | Instead of positions, `Offset focalPoint = Offset.zero` and optional `Offset? localFocalPoint` stored non-null and defaulting to the global focal point. `int pointerCount = 0`, nullable `sourceTimeStamp` and `kind`. |
| `ScaleUpdateDetails` | Same focal point pair. `scale`, `horizontalScale` and `verticalScale` are doubles defaulting to 1.0 and assert nonnegative. `double rotation = 0.0`, `int pointerCount = 0`, `Offset focalPointDelta = Offset.zero`, nullable `sourceTimeStamp`. |
| `ScaleEndDetails` | No positions. `Velocity velocity = Velocity.zero`, `double scaleVelocity = 0`, `int pointerCount = 0`. |
| `ForcePressDetails` | Required `globalPosition` and `double pressure`. |
| `PositionedGestureDetails` | Abstract interface with const constructor and required global and local positions. All positioned details above implement it except `TapMoveDetails`. Scale details have their own focal-point contract. |
| `Velocity` | Const with required `Offset pixelsPerSecond`, static `zero`. Value equality/hash, negation, addition, subtraction and `clampMagnitude(minValue, maxValue)`. Clamp asserts an ordered nonnegative range and operates on the vector magnitude. |

Pinned details mix in `Diagnosticable` except for `TapMoveDetails`,
`PositionedGestureDetails` and `Velocity`. Natively's public diagnostics
mapping still needs to be reviewed. The audit includes payload types
exposed to a detector caller. Gesture recognizer implementation classes,
`VelocityEstimate` and pointer event constructors are outside this API.

## Compatibility decisions

- Flutter 3.47.2 declares a widget tap-move callback without dispatching it.
  Its low-level recognizer does dispatch it. The owner declined a Natively
  tap-move interpretation. No behavior has been admitted.
- UIKit and Android retain control, scroll, navigation, editor and gesture
  recognition ownership. The owner declined the
  [local routing proposal](proposed-adr.md). Observable differences are
  recorded in the [native-first assessment](native-first.md).
- Hardware or event support may limit a given callback with an agreed,
  tested platform contract. Missing hardware, missing host mapping, and
  known platform capability gaps are independent conditions.

## Independent tests and pending verification

The task oracle covers differences that can change architecture.
[Focused oracle source](oracle/ownership_test.dart.txt)

The checked-in source is a Flutter fixture. It can run from a scratch package
that depends on `flutter` and `flutter_test` from the exact pinned SDK.
Copy it as `test/ownership_test.dart` and run `flutter test`. The same
scratch package can run the unmodified upstream widget and recognizer suites.

The [native-first assessment](native-first.md) records the separate stock
iOS and Android probes and the contract that prevents release. Natively
application behavior, lifecycle and ABI testing remain pending.
