# Reusable native image composition — implementation and evidence

7 November 2026. **Approved I1–I4 implemented; experimental bounded slice.**
The owner explicitly approved the revised [proposal](proposal.md), recorded by
[ADR-0048](../../adr/0048-reusable-native-image-composition.md). Phase 15 remains
open. Approval and passing tests do not imply full device/accessibility acceptance.

## Implemented scope and runnable API

`Image`, `Image.asset`, `Image.network`, `ImageFrameBuilder` and
`ImageErrorWidgetBuilder` are exported through `natively`. Exact managed assets
and HTTP/HTTPS sources support source scale, oriented intrinsic dimensions,
finite explicit dimensions, all seven BoxFit values, AlignmentGeometry, RTL
mirroring and image accessibility configuration. Native loaders retain their
cache and sampling behavior. No special Avatar widget, gesture recognizer,
AppBar image API, download-progress protocol or rendering dependency was added.

The independent [runnable application](../../../examples/image_composition/README.md)
contains circle/rounded assets and network images, initials, body/list composition,
large AppBar leading/actions, ordinary native IconButtons, source replacement,
removal, direction, theme, text-scale and enabled-state controls. Its loopback
fixture uses synthetic images and controlled delays/HTTP/decode failures.

```dart
SizedBox(
  width: 48,
  height: 48,
  child: ClipOval(
    child: Image.network(
      url,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      frameBuilder: (context, child, frame, synchronous) =>
          frame == null ? const ProfileInitials() : child,
      errorBuilder: (context, error, stack) => const ProfileInitials(),
    ),
  ),
)
```

`ProfileInitials` is a dedicated ordinary StatelessWidget. Returning the supplied
child at frame 0 replaces the placeholder. The source continues loading when that
child is omitted. Error replacement precedes frameBuilder. Only the supplied
pixels child receives Image dimensions and semantics; an outer SizedBox applies
to every branch. An ordinary IconButton containing this composition owns the
single accessible action/current callback, disabled state, feedback and background.

Equal providers retain the request/result, including failure. Source replacement
clears old pixels/dimensions/error/frame. Native per-acquisition identity and the
Dart source token reject stale completion, including A → B → A, removal and reset.
A new key or changed provider permits a new acquisition. Native completion is
copied, deferred beyond commit and then applied on a later Dart turn. Compatible
reassembly retains source State, token, source proxy and pixels identity.

## Ownership and existing abstractions

Owning modules: `natively_widgets` owns public API and builder/Element lifecycle;
`natively_layout` owns pure intrinsic/aspect constraint sizing; native hosts own
acquisition, decode and image presentation. Existing model/FFI/composition-root
plumbing carries capability and metadata. CLI remains the managed-asset owner.

Existing abstractions inspected:
- ImageProvider/AssetImage/NetworkImage and native decoration image loaders,
  URLSession/HttpURLConnection, native caches, managed asset synchronization.
- Existing native fit calculation, BoxFit/AlignmentGeometry, proxy layout nodes,
  ClipOval/ClipRRect, BoxDecoration/Container/Text and intrinsic measurement context.
- NativeControl/Element, non-reusing root IDs, copied/deferred native event path,
  incremental materialization and lifecycle/reassembly.
- NativeSubtreeHost, AppBar live content (ADR-0045), ordinary body IconButton live
  hosting (ADR-0047 E2), native button sizing/background and descendant AX suppression.
- Optional native capability symbols and existing ABI v8 / NATM/NATR v23 formats.

Reason a new abstraction is necessary:
- There was no public Image or pure image intrinsic-size node. DecorationImage
  paints an existing box and cannot own Image structural sizing.
- Builders can omit the pixels child, so acquisition requires a retained ordinary
  source proxy and an optional passive pixels leaf. These reuse existing native
  views/loaders; no additional host, cache, transport or interaction coordinator.

Ownership analysis:
- Dart owns: immutable source configuration, builder output, constraints, structural
  size/position, direction resolution and compatible State/Element identity.
- Natively owns: validated source/owner metadata, event routing, acquisition identity
  checks, binding lifetime, native geometry synchronization and capability admission.
- Native platform owns: request/cache/decode, oriented image data, native pixel
  presentation/filtering, clipping, native button activation/feedback/accessibility.

Platform requirement being satisfied:
- Native cancellation can race completion; an old acquisition must never replace
  a current source. The existing loader gained per-acquisition identity checks.
- UIImageView/ImageView own pixels; their intrinsic suggestions never own structural
  parent layout. Existing passive hosting keeps button interaction native.

Why existing ownership is insufficient:
- The old URI-only loader guard allowed an obsolete A completion after A → B → A.
- Tying acquisition to an optional pixels child cannot load a builder placeholder.
  Splitting that lifetime corrects ownership without hidden pixel rendering.

## Implementation evidence retained from the approved slice

The following checks preceded the application acceptance continuation below.
Their logs/fixtures remain valid: acceptance work changed only this task's
helpers, the independent example and its tests. No production Image, native host,
layout, protocol, loader or public constructor changed during acceptance.

| Evidence | Result and scope |
| --- | --- |
| Pinned Flutter oracle | **10 passed**; 21 sizing and 14 fit/direction fixtures; analysis clean. Builder omission/acquisition, null→0, wrappers/replacements, error precedence/latest builder, stale stream and ordinary button semantics. |
| Dart image widget tests | **8 passed**; real incremental materialization, exact assets/scale, capability, metadata, source races/removal, builder changes, native retention, direction/semantics and compatible reassembly. |
| Layout suite | **332 passed**, including 21 independent Image sizing cases and 2,000 seeded constraint invariants. |
| Widget regression suite | **1,310 passed** before the final additional exact-asset/reassembly test; focused image suite then passed all 8. |
| Native model suite | **48 passed**; deterministic model/property regressions. |
| FFI suite | **156 passed**, including optional image capability missing/0/1/unknown and unchanged measurement protocol. |
| CLI asset/create tests | **30 passed**; existing synchronization/source registration retained. |
| Android native image tests | **5 passed**, Robolectric API34 native graphics: controlled HTTP, native Canvas pixels, density/mirror/fit/resize, oriented JPEG, failure, A→B→A, removal/reset and atomic rejection. This is not emulator input/AX acceptance. |
| iOS native image tests | **5 passed** on existing iOS26.4 simulator; source-only acquisition, shared decoded image, fit/AX, oriented JPEG, races and atomic rejection. Final rerun also passed pending-reset/late-response and pixel equality against a plain UIKit scaleAspectFit control. |
| Actual iOS application | **1 integration test passed** on the existing iPhone17 Pro / iOS26.4 simulator: Dart builders and source changes, body/toolbar native controls and both callbacks, disabled state, descendant AX suppression, mounted native identity, resize, RTL, theme, 1.6 text scale, network-image disposal/reinsertion and collapsed scrolling. Spoken VoiceOver traversal remains open. |
| Example builds | Managed iOS simulator application and Android release APK built successfully. Final build/integration notes below. |
| Actual VM lifecycle smoke check | Managed iOS run: no-change hot reload completed in 29 ms (including reassembly); hot restart completed in 81 ms. Display captures show retained successful content after reload and reconstructed content/loading initials after restart. This smoke check does not prove changed-code identity or callbacks after restart. |
| Formatting / focused analysis | Changed Dart files formatted; scoped production/test/example analysis reports no issues. Broad repository analysis has existing warnings and is not claimed clean. |

Oracle SDK: Flutter 3.47.2 / Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, engine
`a804b261645ef8c13eb3d5c44a5c2fb0340c5539`, content hash
`1cf1c4773fb941c4c74a7f8bb144a8837596c0f4`.
The [guarded oracle runner](run_oracle.dart) rejects a mismatched SDK and runs
formatting, offline resolution, analysis and tests. Original compact oracle logs,
SDK identity and fixtures are in [evidence](evidence/).

Native test sources: [iOS](../../../native/ios/Tests/NativelyIosTests/ImageCompositionTests.swift),
[Android](native/android/ImageCompositionTest.kt). Android's task-scoped
[Gradle initialization file](native/android-tests.gradle) registers the test source
without modifying Counter. Example iOS sources use already registered host files;
Android uses its existing shared Kotlin source directory and CMake target.

## Reproduction

Run Dart suites from each owning package directory using `dart test`. Run focused
widgets via `dart test test/image_test.dart` in `packages/natively_widgets`.
From this task directory: `dart run_oracle.dart /path/to/pinned/flutter`.

From `examples/counter/android` (compiles existing shared native sources, without
editing Counter):

```sh
./gradlew :app:testDebugUnitTest --tests com.natively.android.ImageCompositionTest \
  -I '../../../docs/tasks/reusable_image_composition_2026-11-07/native/android-tests.gradle' --offline
```

From `native/ios`, using an existing idle simulator ID:

```sh
xcodebuild test -scheme NativelyIos \
  -destination 'platform=iOS Simulator,id=EXISTING_SIMULATOR_ID' \
  -derivedDataPath /tmp/natively-image-ios-build -parallel-testing-enabled NO \
  -maximum-concurrent-test-simulator-destinations 1 \
  -only-testing:NativelyIosTests/ImageCompositionTests ARCHS=arm64 ONLY_ACTIVE_ARCH=YES
```

The example's RunnerTests exercises actual Dart composition and UIKit controls.
Use its Runner workspace/test scheme with the same no-parallel existing-device
settings, plus `BUILD_DIR` set to the absolute `examples/image_composition/build/ios`
directory and `CONFIGURATION_BUILD_DIR` to its `iphonesimulator` directory so
managed build and test outputs agree. Select
`RunnerTests/RunnerTests/testLiveImagesButtonsAndAppearance`.
Do not let tooling create or clone simulators.

## Inspected rendering and packaging

Saved captures: [loading](evidence/screenshots/loading.png),
[successful pixels](evidence/screenshots/ready.png),
[failure / RTL / theme / large text](evidence/screenshots/failure-rtl-theme-large-text.png),
and [collapsed native AppBar and list](evidence/screenshots/collapsed-device.png).
The first three use UIKit screen-hierarchy capture; the collapsed view was also
captured directly from the simulator display. CALayer-only capture omitted live
hosted content and was discarded. Successful images, circle/rounded clipping,
EXIF orientation and intrinsic 80×40 / 40×80 sizes were visually inspected.
Theme changes the application's initials color; native chrome keeps system
appearance. Button callbacks and AX suppression are asserted independently of
these static captures.

Both final packages contain all three synthetic assets byte-for-byte identical
to their sources. [Packaging evidence](evidence/packaging.json) records sizes,
SHA-256 values and font manifests: no iOS icon font, one Android Material Icons
font. The Android release APK is 23.9 MB. No personal assets were packaged.

The [interactive lifecycle log](evidence/hot-reload-restart.txt) and device captures
[after reload](evidence/screenshots/after-hot-reload.png) /
[after restart](evidence/screenshots/after-hot-restart.png) record the actual managed
VM commands. Reload changed no libraries; compatible identity is established by
the focused Dart reassembly test, not inferred from these screenshots.

The example removes actual network Image children inside retained clips, buttons
and list rows. An exploratory version that conditionally removed several unkeyed
native siblings hit the existing publication-admission guard. That broader sibling
reconciliation case was not changed or accepted by this image slice.

## Reused evidence and remaining limits

Reused: accepted structural layout/reconciliation, native button ownership and
AppBar live hosting (ADR-0045/0047), existing managed assets/caches/clipping and
previous AppBar lifecycle/accessibility results. These do not substitute for
fresh acceptance of every new Image composition.

Primary native orientation paths: [Android ImageDecoder](https://developer.android.com/reference/android/graphics/ImageDecoder)
(API28+) and [ExifInterface](https://developer.android.com/reference/android/media/ExifInterface)
(API24 fallback), plus UIKit UIImage orientation. Both Android branches have now
executed in the application; details and evidence limits follow. No minimum
runtime was raised.

Remaining unavailable checks are older supported iOS runtimes and spoken
VoiceOver/TalkBack traversal. These are unverified, not failures or passes.
Image-level narrow constraints and encoded JPEG orientation were exercised;
additional physical-device/display-rotation coverage is not claimed. No occupied
session was operated and no new simulator/emulator or physical device was used.
Full iOS regression execution
stalled in the existing clipboard C-ABI test and was interrupted; image-focused
results are reported separately, not as a full-suite pass.

Deferred: file/memory constructors, asset variants/package/bundle resolution,
animated frames, byte-progress/loadingBuilder, request headers, decode-sizing,
opacity/animation, gapless replacement, color/filter modes and tiling/nine-slice.
Not admitted: arbitrary custom ImageProvider/ImageStream contracts, Flutter
filterQuality/isAntiAlias guarantees, unsupported blend semantics and web HTML
strategy. See the complete [final API audit](api-audit.md) for per-parameter reasons.

Flutter API verified: all five pinned Image constructors, all 19 configuration
properties, inherited key and three builder contracts. Flutter baseline: 3.47.2 /
Dart 3.13.2 at the revisions above. Intentional deviations: exact managed keys,
restricted providers, finite explicit dimensions, static first frame, asynchronous
native delivery, native cache/filtering, sanitized Exception/null stack and native
accessibility utterances. No Flutter debug error widget; unhandled failures use
the existing Dart zone policy. No phase-completion claim.

Counter/sample application sources, personal assets and concurrent Xcode/signing
changes were preserved. No staging, commit, push, Python or cross-chat operation.

## Application acceptance continuation — fresh evidence

**No production defect was demonstrated.** Approved I1–I4, native acquisition and
rendering, Dart layout, acquisition/token guards, button ownership and existing
AppBar hosting remain unchanged. There was consequently no production correction
or new defect regression to claim. Existing race/reset/orientation regressions
remain the independent protection for those contracts.

Acceptance additions belong to the example and task tooling: a dedicated geometry
gallery, asset/network avatar switch, external restart fixture, adb input/capture
helper and an opt-in UIKit observation test. These extend the existing ImageLab,
ProfileAvatar, RunnerTests and managed VM tooling; no framework owner was added.
The gallery uses dedicated widget classes. The final example's title and +1/+10
callbacks were restored after the changed-code checks.

| Actual target | Executed checks and runtime path |
| --- | --- |
| Existing owner-approved NativelyAvatarApi24, emulator-5556, API24, 1080×1920, density 320 | Real adb input; managed Dart application; Image.asset/network in body, list, native buttons and expanded/collapsed AppBars; loading→success, HTTP/decode failure, source replacement, A→B→A, removal while loading, late responses; resize, RTL, theme, 1.6 text, scrolling; changed-code reload and restart. BitmapFactory + platform ExifInterface(InputStream) + orientation Matrix fallback executed. EXIF6 encoded 80×40 JPEG displays 40×80. API24 ExifInterface emits caught warnings for PNG inputs; successful PNG output and JPEG rotation were inspected. ImageDecoder cannot execute on this runtime. |
| Existing owner-selected Pixel_10_Pro, emulator-5558, Android17/API37, image build CP41.260831.007/16416850, 1280×2856, density 480 | Real adb input and application captures: network/asset avatars, callbacks, disabled state, source changes, HTTP/decode failure replacements, RTL/resize/theme/1.6 text, geometry and scrolling. A cold-boot rerun additionally sampled NativelyAndroidHost.decodeImageBytes → ImageDecoder.decodeBitmap/nDecodeBitmap with no trace overflow; see decoder-sampled.txt. This is API37 coverage, not API36. |
| Existing iPhone17 Pro, 18F53B70-F4CB-43B8-98E8-D624D5E1059C, iOS26.4/23E244 | Real managed Dart/UIKit application, native control activation, original integration checks, meaningful VM reload, restart, held old requests released after reset, identity/callback observations. UIKit's orientation/presentation path executed; no older-iOS execution inferred. |

API24 input changed the counter 0→11 using toolbar +1/body +10. Disabled taps
left it at 11. Asset-mode input also reached 11 on Pixel10; the API24 collapsed
toolbar received real input with its asset child mounted. On Pixel10, a further
collapsed toolbar tap advanced 11→12; disabled toolbar/body asset-button taps left
12 unchanged. `assets-callbacks`, `assets-collapsed`, `assets-collapsed-callback`
and `assets-disabled` captures record the inspected output and counter states.
Rapid two-tap A→B→A settled at Source3/slow-a with current wide-image pixels.
Removing children during the initial delay left body/action images absent after
the old load interval. Reinserted images loaded again. These are application
observations, separate from native tests that directly inject obsolete completion.

Intrinsic/scale geometry was inspected on both Android runtimes. API37 XML records
wide 240×120 physical pixels (80×40 logical), oriented 120×240 (40×80), scale2
120×60 (40×20), narrow 48×24 (16×8). All seven fits use the same 80×40 asset in
72×72 bounds with directional bottomEnd alignment; RTL reverses the color halves.
Circle/rounded clipping and cover crops agree with these inputs. No uncertain
rendering discrepancy remained requiring a new native comparison. The existing
plain Android FIT_CENTER and UIKit scaleAspectFit pixel comparisons remain reused
native evidence under matching inputs, not application acceptance substitutes.

API24 path attribution uses its actual SDK level, the observed platform
ExifInterface call stack through `decodeImageBytes`, successful PNG rendering and
the oriented JPEG output, together with the existing SDK branch in the native
loader. An attempted full decoder method trace overflowed before acquisition and
is not decoder-execution evidence. Only the newer runtime has a valid retained
decode method sample; no API24 method trace is claimed.

### Meaningful reload and restart

On **each platform**, the running Dart title changed to `Image composition reloaded`
and callbacks changed from +1/+10 to +2/+20 before real VM `r`:

- Android reloaded **1/206 libraries**, 311 ms; iOS **1/206**, 115 ms.
- Existing State retained counter11; current callbacks then produced 33.
- All 16 mounted native image view identities remained the same on each platform.
  iOS additionally compared actual retained UIView objects with `===`.
- Real `R` reset application State to zero and replaced native ownership; no old
  image view identity overlapped. New callbacks produced 22 on both platforms.

[Identity snapshots](evidence/lifecycle-identity-summary.json), Android captures
`lifecycle-state-11`, `changed-code-retained`, `changed-callbacks-33`,
`restart-new-owner`, `restart-callbacks-22`, and
[iOS VM output](evidence/ios-lifecycle/vm-reload-restart.txt) record these checks.
The earlier **zero-library** reload smoke above remains separate and is not
counted as changed-code acceptance.

For pending work across restart, [late_response_server.dart](late_response_server.dart)
ran outside both Dart applications. Wave2 held eight old requests across the two
platforms; `/__new` made new requests return wide pixels; both VMs restarted;
`/__release` then closed all eight old responses with different square pixels.
The coordinated switch/restarts/release completed in about seven seconds, before
the old timeout. New wide pixels remained visible and callbacks worked afterward.
See [held status](evidence/pending-wave2.json), [server log](evidence/late-response-wave2.txt),
and `wave2-pending` / `wave2-after-release` captures for both platforms. This
establishes absence of visible cross-application contamination; cancellation can
prevent delivery, so it does not claim every canceled completion callback ran.
Existing native/Dart stale-result tests establish rejection when callbacks arrive.

The first slower external-server attempt timed out before release and is **not**
the strong late-response evidence; its timeout appears in the full iOS test log.
An initial iOS attach/edit sequence compiled zero changed libraries and was
repeated after attachment initialization. Neither harness attempt is an Image
defect. The final lifecycle integration test passed with all assertions.

### Inspected visuals, recordings and accessibility

Fresh API24 screenshots/XML/native hierarchies are in [android-api24](evidence/android-api24/):
`ready`, `disabled`, `rtl-large`, `failure`, `geometry-rtl`, `list-collapsed`,
`rapid-aba`/`rapid-aba-settled`, `removed-during-loading`/`removed-after-late-load`,
`assets-body-buttons-appbar` and `assets-list-collapsed` were inspected.
[API24 recording](evidence/android-api24/input-recording.mp4) contains 176 actual
display samples with measured timestamps across 52.7 seconds. API24's screenrecord
encoder failed (`err=-38`), so [record_android.dart](record_android.dart) sampled
the display; its 10fps encoded output does not imply 10fps capture or motion fidelity.

Fresh [Pixel10 captures](evidence/android-pixel10/) include `ready`, `disabled`,
`rtl-large`, `square-b`, `failure`, `invalid-bytes`, `geometry-large`,
`list-collapsed` and asset mode. Its [screen recording](evidence/android-pixel10/recording.mp4)
was inspected through a six-second contact sheet showing real taps, disable/enable,
resize and RTL/text changes. [iOS lifecycle captures and video](evidence/ios-lifecycle/)
were also inspected, including baseline11, changed-title/callback33, pending
initials and post-release wide pixels. Recordings establish visible state changes;
no performance, audio or smoothness threshold is claimed.

[Accessibility structure](evidence/accessibility-structure.json) records Android
labels, enabled state, placeholder/error initials and button subtrees. There are
two visible `Open profile` button nodes and no descendant accessibility nodes in
either; excluded avatars do not add image nodes. Labeled standalone images retain
their image labels. Body initials appear as ordinary text while loading/failed;
inside buttons they remain suppressed under the one button. iOS integration tests
assert accessible native buttons and hidden hosted descendants, including pending
content. This is structural evidence, not spoken focus traversal acceptance.

Owner manual steps, on one of the approved idle targets:

1. Enable VoiceOver/TalkBack and relaunch the example. Traverse both profile buttons
   while initials are pending, after success, after HTTP failure and after invalid
   bytes. Each must be one `Open profile` action without an extra avatar/initials stop.
2. Activate each once: counter must advance +1/+10. Disable them; verify the disabled
   announcement and absence of activation. Re-enable and repeat after collapse.
3. Traverse standalone labeled assets (including `Wide test image` and `Oriented
   test image`), excluded avatar pixels, and standalone loading/error initials.
   Confirm labels are read once, excluded pixels add no stop, and replacements use
   their ordinary text semantics. Repeat with RTL/large text and asset mode.

No spoken result has been supplied or observed. Exact remaining prerequisites:
owner participation for spoken traversal, and an available approved simulator
running a supported iOS version below26.4 (installed runtimes are only26.4/27/27.1;
[inventory](evidence/installed-ios-runtimes.json)). No runtime download is authorized.

### Reproducible application checks and final validation

Use only an existing approved idle target. From the repository root, after the
managed run command in the example README:

```sh
IMAGE_ACCEPTANCE_DEVICE=emulator-5556 \
  dart docs/tasks/reusable_image_composition_2026-11-07/android_acceptance.dart capture ready
IMAGE_ACCEPTANCE_DEVICE=emulator-5556 \
  dart docs/tasks/reusable_image_composition_2026-11-07/android_acceptance.dart exercise
```

`tap LABEL [INDEX]`, `scroll NAME`, `capture NAME` and `rapid` use coordinates from
fresh UIAutomator XML. `rapid` assumes the initial Source1. Set
`IMAGE_ACCEPTANCE_EVIDENCE` to an output directory for another target. The Pixel10
run used emulator-5558 and `evidence/android-pixel10`. The external fixture command
is `dart docs/tasks/reusable_image_composition_2026-11-07/late_response_server.dart`;
use an origin such as `http://127.0.0.1:19846/wave2`, forwarding that port with
`adb -s TARGET reverse tcp:19846 tcp:19846` on Android. During this run the temporary
origin was set in the example before restart and restored afterward. Its
`IMAGE_ACCEPTANCE_ORIGIN` compile-time override is confined to the example.

The UIKit lifecycle harness is opt-in with `NATIVELY_IMAGE_INTERACTIVE=1` in the
test runner environment. Attach the managed VM **before editing** the Dart title
and callbacks. In the app data container's Documents directory write commands to
`image-acceptance-command`, waiting for matching `image-acceptance-response.json`
after each: `baseline`, edit+VM `r`, `after-reload`, VM `R`, `after-restart`,
`finish`. Arbitrary other names snapshot without assertions; required steps are
checked before finish. Select only `testChangedCodeLifecycle` for this interactive
run. Without opt-in it skips immediately, verified separately.

For xcodebuild, set **both** `BUILD_DIR` to the absolute example `build/ios` and
`CONFIGURATION_BUILD_DIR` to its `iphonesimulator` directory. The Flutter-generated
product path otherwise allowed an older test bundle to be launched; the initial
guard verification was discarded and repeated with matching paths. This is a
test invocation correction, not an Image production correction. No Xcode project
setting was changed. Keep `-parallel-testing-enabled NO`, one destination and the
explicit existing simulator ID. The original meaningful lifecycle pass remains
valid for its recorded source; guard-only verification is not another lifecycle pass.

The final unattended UIKit application test was repeated with those matching
product paths: **1 test, zero failures, 10.100 seconds**. Its compact output is
[ios-application-final.txt](evidence/ios-application-final.txt), and the local result
bundle is `examples/image_composition/build/ios/Logs/Test/Test-Runner-2026.11.07_11-02-57-+0100.xcresult`.
From `examples/image_composition/ios`, reproduce with:

```sh
IMAGE_BUILD_DIR="$PWD/../build/ios"
xcodebuild test -scheme Runner -workspace Runner.xcworkspace \
  -destination 'platform=iOS Simulator,id=18F53B70-F4CB-43B8-98E8-D624D5E1059C' \
  -derivedDataPath ../build/ios -parallel-testing-enabled NO \
  -maximum-concurrent-test-simulator-destinations 1 \
  -only-testing:RunnerTests/RunnerTests/testLiveImagesButtonsAndAppearance \
  "BUILD_DIR=$IMAGE_BUILD_DIR" \
  "CONFIGURATION_BUILD_DIR=$IMAGE_BUILD_DIR/iphonesimulator" \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO
```

The modern decoder sample used `adb -s emulator-5558 shell am profile start
--sampling 100 dev.natively.example.imagecomposition /data/local/tmp/image-sampled.trace`,
real `Next source` input, then `am profile stop` for that package. After the trace
finished writing it was pulled and its method table retained in
[decoder-sampled.txt](evidence/android-pixel10/decoder-sampled.txt). Unlike an earlier
overflowing full trace, this sample reports `data-file-overflow=false` and includes
the decode calls. Raw traces remain disposable local diagnostics.

Fresh focused reruns: **22 layout tests** and **8 widget tests**, all passed.
Final example/helper analysis reports no issues; changed Dart is formatted and
reviewed for meaningful spacing/dedicated composition classes. Broader original
oracle/native/model/FFI/CLI evidence is reused with its recorded provenance above;
no production change invalidated it. The complete pinned API audit remains current.

The Pixel10 emulator session ended during extra decoder inspection; the same
existing device was cold-booted and the decoder sample rerun successfully. API24
also ended after its acceptance checks. These session interruptions do not count
as Image failures, and no occupied target was restarted or configured by this work.

**Verdict:** available-target application, changed-code lifecycle and structural
accessibility checks pass with no demonstrated production defect. The experimental
slice is reviewable, but **complete acceptance and unconditional commit readiness
are not established** while spoken traversal and older-iOS checks remain open.
No staging, commit or push was performed; I1–I4 and Phase15 scope are unchanged.
