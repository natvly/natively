# Evidence, scope and reproduction

This file and the adjacent original manifests/logs describe the **assessment**.
For fresh implementation tests, application input and native observations, see
[implementation evidence](implementation/README.md). Assessment-only claims below
about no production imports or no device execution do not describe that later work.

3 November 2026. Fresh checks use isolated temporary projects, no Natively
production imports, no simulator/emulator, and no physical device. They answer
specific mapping questions; they do not constitute new production acceptance.

## Fresh pinned Flutter oracle

Reference: [test snapshot](../reference/flutter_center_title_test.dart.txt).
Execution: existing detached Flutter 3.47.2 checkout at pinned framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`; macOS host test runner.
[Final log](flutter-test.log): **2 tests passed**.

| Independent check | Result |
| --- | --- |
| Explicit/theme/platform precedence | 54 cases: Android/iOS × 0/1/2 actions × null/true/false theme × null/true/false explicit. All match the pinned public resolution |
| Whole-widget placement | 12 cases, LTR/RTL × true/false × three asymmetric leading/trailing arrangements. Hand-calculated expected coordinates pass |
| Example: 400-wide toolbar, 100-wide middle, leading40/trailing120 | True x150; false x56 LTR / x244 RTL |
| Example: leading200/trailing40 | True shifts to x216 LTR / x84 RTL; center is a preference constrained by available allocation |

The [initial log](flutter-initial-unsettled.log) has one failed test because the
probe changed MaterialApp themes and read during AnimatedTheme's transition.
Waiting for settlement fixes the harness. It is retained as failed harness
evidence, not counted as a Flutter behavior defect. Geometry test expectations
are hand calculations, not calls to Flutter's layout delegate.

Reproduce without a device: copy the snapshot as `test/center_title_test.dart`
into a disposable package with Flutter SDK and flutter_test dependencies and
`environment.sdk: ^3.13.2`. Verify the SDK revision first, then run that pinned
SDK's `flutter pub get` and `flutter test --reporter expanded`. Do not use the
currently installed moving stable SDK as a substitute for the pinned checkout.

## Fresh independent Android reference

[Reference project](../reference/android/settings.gradle.kts) and
[test source](../reference/android/app/src/test/java/dev/natively/centertitlereference/CenterTitleReferenceTest.java).
MDC **1.14.0**, Expressive light NoActionBar theme and native AppBarWithSearch
overlay, Robolectric 4.14.1 **native graphics**, API34 framework, compile SDK36,
AGP9.1.1, Gradle9.3.1, JDK17.0.14. No device was started, installed to or created.
[Build log](android-build.log), [all compact records](android-native-reference.txt).
Final result: **2 tests, zero failures/errors**.

The fitting test has **192** configurations: native title/subtitle vs a composed
WRAP_CONTENT custom child × LTR/RTL × no leading/native nav icon/120px native
leading sibling × absent/present ordinary fixed-width action × center/start ×
absent/integrated search × 360/840px row width. Action is an ordinary native
MenuItem with a fixed action view; no application-menu content or behavior is
tested. Search uses the public themed native layout attributes. The sibling is
an independent LinearLayout native chrome assembly, not Natively's factory.

The custom child's preferred extent is100×20px and it obeys native measure specs.
An exploratory fixed-width version was replaced with WRAP_CONTENT to match the
actual existing representation. Legacy one-pixel-per-character JVM text fitting
was also replaced with native graphics before retaining the final evidence.
Only the final native-graphics/WRAP_CONTENT results are used below.

Representative final geometry, **px in this JVM configuration, not design tokens**.
Title/subtitle/custom coordinates below are Toolbar-local; add Toolbar origin for
coordinates in the complete row. “Center” here is the existing native request,
not an implemented shared Natively property.

| Case, row360px | Toolbar in row | Native result |
| --- | --- | --- |
| LTR, sibling120 + action80, centered plain labels | x120…360 | Title/subtitle x80…160: symmetric narrowing around Toolbar midpoint120; title center in whole row240, not180 |
| Same, centered custom child | x120…360 | x60…160: width100, center110; native custom-child placement shifts to fit the action |
| RTL, sibling120 + action80, centered plain labels | x0…240 | x80…160: Toolbar midpoint120 |
| Same, centered custom child | x0…240 | x80…180: center130; logical mirror of the shifted custom placement |
| LTR, native nav + action + integrated search, centered plain labels | x0…360 | Title/subtitle x180…180 (zero width); SearchBar56…272 and native action menu280…360 |
| Same, centered custom child | x0…360 | x280…280 (zero width), not a visible centered title |

Every positive-width centered native title and subtitle is asserted against the
Toolbar midpoint independently of Natively. Records also include native start,
wide rows and unoccupied cases. Do not turn the zero-width or shifted values
into new hard-coded Natively geometry or universal fit assertions.

The second test checks public CTL medium/large × LTR/RTL gravity setters and
clearing independently: compact default START|CENTER_VERTICAL, expanded default
START|BOTTOM in this theme. START and CENTER_HORIZONTAL preserve vertical bits;
restoring saved defaults succeeds in all four configurations. It is **setter and
default-restoration evidence**, not a new rendered expanded/collapse comparison.
Actual expanded/collapse presentation reuses the existing evidence below.

Reproduce by copying `reference/android/` outside the repository, then use the
existing Gradle wrapper against that copy:

```sh
examples/counter/android/gradlew -p /absolute/path/to/disposable/android \
  :app:testDebugUnitTest --console=plain
```

This command uses only the wrapper; it does not build/run Counter. Configure
the existing Android SDK/JDK in that disposable project. No managed devices,
connected tests, instrumentation or device creation is configured in the probe.

## UIKit source/availability assessment — no new native execution

Inspected the public `UINavigationItem.h` from installed iPhoneSimulator27.1.sdk.
It declares the existing title/titleView, native large-title behavior and
navigator/browser/editor styles, but no `titleAlignment` setter. The current
Natively title mapping does not change UINavigationItem's navigation style.
Text/paragraph alignment operates inside content bounds; it is not a bar title
placement API. Changing to browser/editor is a different navigation-style
contract, not an isolated alignment preference.

Apple's current official documentation introduces a preferred title alignment
in **iOS27.2**, with automatic/center/leading choices. The actually resolved
alignment remains native-owned. A compact [availability/facts snapshot](apple-api.json)
records the official DocC URLs and SDK inspection. This is a concrete future
mapping path; no 27.2 compact/large/subtitle/custom-title/search/transition mapping
was executed or admitted here. SDK absence is not proof of platform impossibility.

No additional UIKit probe was necessary to choose the proposed initial no-op:
the installed public contract and existing native representation settle that
bounded decision. A real 27.2 mapping, or changing navigation style, would require
fresh targeted native evidence before a different public contract is approved.
Do not use runtime selectors or private APIs to evade the installed SDK boundary.

## Reused native evidence and what it proves

| Existing evidence | Reused conclusion | Limits |
| --- | --- | --- |
| [Subtitle/alignment native comparison](../../stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/subtitle-alignment.md) | Android independent MDC five-mode compact-center/expanded-start comparison:15 settled edge/scrolled/returned bar pairs with zero differing pixels in that fixture; medium/large static and collapsing native title/subtitle. iOS26.4/27.0 compact/expanded subtitle/style/clear/RTL and native transitions | Historical point-in-time evidence; not a fresh centerTitle alias, broad Android RTL/dark/scale rendering or older-iOS execution claim. The accepted26.4 backdrop/title-legibility limitation remains |
| [Retained native leading correction](../../stage_3_appbar_evidence/android_leading_2026-11-02/implementation-followup.md) | Configured leading sibling, remaining Toolbar width, RTL ordering; actual collapse/search and retained native identity; independent narrow/wide fitting | Reuses the approved assembly. No claim that compact center is the whole AppBar midpoint |
| [Search amendment](../../../adr/0044-adaptive-native-appbar-search.md) (Android mapping and bounded coexistence contract, revised Oct 30) | Existing accepted integrated heading forwarding/native fitting and separate-row behavior. Narrow native heading width can be zero; wide headings remain possible; expanded CTL title ownership preserved | Reference and captures cover named cases, not guaranteed title visibility beside all search/action combinations |
| [Composition review](../../app_bar_composition_2026-11-03/README.md) and [independent UIKit reference](../../app_bar_composition_2026-11-03/reference/ios/README.md) | Standard native titleView/custom-child allocation, finite slot clipping; corrected under-bar viewport restores ordinary native expanded/compact titles; State/root/control retention, direction/scale/search under existing mapping | No arbitrary expanded composition or new iOS alignment control. Corrected viewport evidence supersedes the earlier unsafe viewport interpretation |

No existing count is represented as a newly executed test. No unrelated menu
acceptance is repeated. Future implementation acceptance must still prove alias
projection/clearing/identity and unchanged native behavior under the proposed
contract; the current probes do not test nonexistent production centerTitle code.

## Final validation and preservation

[Validation manifest](validation.json) records the final native suite and reference
source hashes. [Source manifest](source-manifest.json) pins inspected framework,
native, SDK and Flutter sources. [Preservation check](preservation.json) compared
4,031 starting repository files: production, Counter, Xcode and existing menu
files are unchanged from the starting snapshot. Only AGENTS.md changed
concurrently; its new cross-chat communication rule was reread. This task wrote
only this assessment directory in the repository and sent no cross-chat messages.
No work was added in response to messages from another chat.
