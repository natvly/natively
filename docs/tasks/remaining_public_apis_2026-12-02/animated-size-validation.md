# AnimatedSize contract and verification

The [ADR-0067 amendment](../../adr/0067-implicit-layout-animation.md#animatedsize-amendment)
defines the child-driven transition. `natively_layout` owns measurement,
retargeting, the unstable-child rule, alignment and overflow. The widget
element owns its subscription to the shared display clock and queues
completion after the acknowledged endpoint commit. UIKit and Android
receive ordinary frame and rectangular clip mutations and own native
painting and input. No native ABI version, view type or event is added.

Existing abstractions inspected include the shared implicit frame clock,
single-child layout and element attachment, and the native rectangular
clip projection used by Stack and Wrap. The clip projection now accepts
single-child elements with the same boundary lifetime rules. An independent
layout policy is necessary because the transition target comes from
measuring a retained child, including when that child's configuration
self-updates without rebuilding AnimatedSize.

## Pinned API audit

Flutter API verified against `widgets/animated_size.dart` and
`rendering/animated_size.dart` at Flutter 3.47.2, Dart 3.13.2 and framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.

| Flutter constructor parameters and public properties | Implementation |
| --- | --- |
| `key`, `child` | Ordinary retained identity and a single child under the actual parent offer. An empty child or a tight offer cancels the run and uses the smallest offered size. |
| `alignment` | Defaults to center. Physical and directional alignment use existing resolution and the current animated allocation. |
| `curve`, `duration` | Linear default and required nonnegative duration. The shared clock samples both growth and shrink as forward transitions. |
| `reverseDuration` | Preserved as a nonnegative nullable field. The pinned widget never starts a reverse transition during child resizing, so both directions use `duration`. |
| `clipBehavior` | Defaults to hard-edge rectangular clipping while there is overflow. `none` keeps a virtual boundary. `antiAlias` uses the existing native equivalent. Isolated anti-alias save layers remain unsupported. |
| `onEnd` | Calls the latest callback once after the endpoint is acknowledged, on an ordinary runtime turn. Retarget, unmount and tight/empty reset retire a pending completion. |

Intentional differences include the existing native hit-testing behavior
for overflow with `Clip.none`, a committed-geometry completion boundary,
and immediate layout endpoints when an older host binary lacks the frame
request. Flutter's internal render-object, state-construction and ticker
interfaces are outside admission.

## Verification

Five independent pinned Flutter tests passed. The layout suite passed 371
tests and the mounted/regression run passed 289. Both native drivers passed
two tests against the production Flutter Zero app on existing devices.

| Native result | iOS 26.4, iPhone 17e simulator | Android 7.0, API 24 emulator |
| --- | --- | --- |
| Moving sibling | y 228 pt at start, 246.67 during growth, 369.33 during shrink, 328 after retarget. | y 505 px at start, 520 during growth, 810 during shrink, 705 after retarget, at 2 px per logical unit. |
| Clip state during growth | Inside red `[255,0,0]`. Outside black `[0,0,0]` with clipping and red with clipping disabled. | Inside red `[255,0,0]`. Outside surface `[254,247,255]` with clipping and red with clipping disabled. |
| Child driven by its own animation | Sibling moved from y 228 through 265.33 to 388 pt, with zero outer completions. | Sibling moved from y 505 through 526 to 825 px, with zero outer completions. |
| Completion and input | Growth and the replacement target each completed once. The sibling activated after moving. | Growth and the replacement target each completed once. The same mounted sibling view activated after moving. |

The Android driver verified live clip changes within one activity. An earlier
version that relaunched the activity mid-test did not deliver the expected
second click and logged an activity receiver leak in the existing host.
Neither run establishes an Android recreation contract. Other iOS runtimes
and physical-device motion performance were outside this verification.

## Reproduction

Run [the pinned oracle](animated_size_oracle_test.dart.txt) as a Flutter
test in a disposable project. Run `packages/natively/test/animated_size_test.dart`
with the pinned Dart SDK. The mounted tests separately cover rejected
endpoint commits, fallback hosts, zero duration, cancellation on removal,
native identity, and new sizes supplied by a descendant rebuild.

Use [the runtime fixture](animated_size_runtime_probe.dart.txt) in a copy
of the standard managed-runtime app. The
[iOS UI test](animated_size_ios_ui_test.swift.txt) uses the same disposable
XcodeGen driver as Switch. The
[Android instrumentation fixture](animated_size_android_runtime_test.kt.txt)
uses API 24 UI Automation. Both inspect intermediate native geometry and
sample actual paint on opposite sides of the rectangular clip. Preserve
existing devices and disable Xcode test parallelization.
