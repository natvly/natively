> Historical pre-correction record. See [current report](REPORT.md) for the paired-wallpaper implementation and fresh evidence.

# Standalone local chat example — 2026-11-07

## Outcome and scope

The example lives at [`examples/chat/`](../../../examples/chat/README.md), with its
own `lib/main.dart`, pubspec and Android/iOS projects. Both use
`dev.natively.example.chat`. It runs independently of Counter through the existing
managed Natively CLI. See its README for exact launch/build/test commands and the
file map.

This is a fictional, deterministic, in-memory garden conversation. It includes a
native compact AppBar, initials, native menu, variable-height rounded bubbles,
day separators, quotes, delivery symbols, local reply actions and a native growing
multiline composer. There is no backend or calling/attachment integration. The
menu labels the local call demonstration and disables real calling.

No production framework, search, navigation N1, Image implementation, API status or
ADR was changed by this task. No dependencies were added to the framework. These
results do not establish production messaging readiness, Flutter equivalence or
Phase 15 completion.

## Relocation and architecture

The first implementation used task-owned `examples/counter/lib/chat_example.dart`
and `examples/counter/lib/chat/`. Those task files were removed after moving the
feature into `examples/chat/lib/`. Counter's original entries were not rewired.
The three protected tracked Counter files still match
[`protected-before.sha256`](evidence/protected-before.sha256): `icon_button.dart`,
`RunnerTests.swift` and the Xcode project. Personal assets, heap dump, form example
and concurrent framework/Image edits were left alone. No staging, commit, push,
branch/worktree creation or cross-chat communication occurred.

Platform skeletons came from:

```sh
bin/natively create chat --output examples --org dev.natively.example
```

The generator's copied SDK snapshot was replaced by repository package/native
source references, following Counter's existing shared-SDK convention. Unrelated
sample Dart files, copied test/probe runners, heap dump and iOS fixture branches
were removed from the new app. Android's four CMake aliases bind the shared JNI
entry symbols to the new launcher package; they do not import Counter source.
Generated launcher artwork is retained; personal images, signing teams,
provisioning files and associated domains are absent. Debug signing follows the
normal generated convention; distribution signing was not tested.

Dependencies point inward:

```text
main.dart → data/InMemoryConversation + presentation/ChatController → domain
widgets → presentation controller + domain
```

- Domain: immutable `ChatMessage`, `Delivery`, `ConversationRepository`; pure Dart.
- Data: deterministic fixtures and `InMemoryConversation`, implementing that boundary.
- Presentation actions: `ChatController`; send validation, reply consumption,
  simulated incoming messages, one-time history loading and delivery advancement
  are independent of widgets and independently tested.
- Presentation widgets: screen, header/options, list, bubble, quote, status,
  separator, composer and preview each have dedicated classes/files. Shared
  initials composition lives under `lib/shared/widgets/`.
- Composition root: explicitly supplies the repository and controller factory.
  Opening chat constructs one conversation before the native route builder runs.
  Details retains it; leaving chat for home disposes it and reopening creates a
  fresh conversation. No locator, event bus or generic base/use-case hierarchy.

Existing abstractions inspected:
- `NativeApp`, `Navigator`/`NativePageRoute`, `Scaffold`, composed `AppBar` and
  existing example entry/build conventions.
- `MenuAnchor`, `MenuItemButton`, `CheckboxMenuButton`, `IconButton`, native
  AppBar hosting/menu capability fields and the existing native-actions fallback.
- `SingleChildScrollView`, reverse scrolling, `ScrollController`, `SafeArea`,
  constraints/Flex, decoration, directional padding and `ClipOval`.
- `Text`, `TextField`, editing/focus controllers, multiline limits, input
  decoration, text scale, direction and inherited native appearance.

Reason a new abstraction is necessary:
- Only application feature classes were added: a repository boundary allows the
  deterministic data implementation to remain outside presentation, a controller
  makes actions independently testable, and widget classes express distinct UI
  responsibilities. Existing framework mechanisms cover the implemented slice.

Ownership analysis:
- Dart owns: local conversation data/actions, selected reply, application toggles,
  stable semantic keys and editing-controller configuration.
- Natively owns: constraints/layout, reconciliation, native model publication and
  existing transport/controller contracts.
- Native platform owns: active editing/selection/IME, focus, scroll gestures,
  menu presentation, navigation interaction and native control appearance.

Platform requirement being satisfied:
- Real native editing, scrolling, menu and navigation interactions remain with
  UIKit/Android; application rebuilds use existing contracts.

Why existing ownership is insufficient:
- No new ownership boundary is needed for the example. Stable visible-message
  anchoring across an append is not supplied by the current reversed-scroll
  composition; this remains a gap rather than an application correction loop.

Flutter API verified: actual admitted Natively constructors/properties were
inspected against existing supported-surface and API-fidelity records, including
TextField multiline configuration, AppBar composition, menus and scrolling. No
Flutter-like framework class/constructor was added or completed.

Flutter baseline: repository Flutter 3.47.2 / Dart 3.13.2. Builds used the managed
Flutter Zero runtime, not a newly generated conformance oracle.

Intentional deviations: initials, native platform control/menu styling, explicit
local actions, rounded bubbles without tails, eager bounded history and the
already documented experimental Natively subsets. No new source-compatibility or
full Flutter text-layout claim is made.

## Verification

Fresh standalone checks used the existing Pixel 9 Pro / Android API 36
(`emulator-5554`) and iPhone 18 Pro Max / iOS 27
(`394B2939-328F-412D-9199-74C45E9164E6`). The owner approved booting the existing AVD
and temporarily using iOS 27 with a separate identifier. No device was created,
cloned, erased or used physically; iOS 26.4 was not operated.

- Formatting: 23 Dart files, no changes needed in final check.
- Focused analysis: no issues.
- Tests: **10 passed** — six action/data tests, two mounted identity tests and two
  dependency/Counter-wiring checks. Identity tests use a fake measurement service
  to inspect retained Element/State and native-model IDs; they do not prove
  actual UIKit/View pointer identity or native geometry.
- Managed Android debug APK: built successfully, final clean runner build 21.7s;
  installed and independently launched again after removing copied debug probes.
- Managed iOS simulator debug app: built successfully, final build 108.5s;
  installed and independently launched. No distribution signing test.
- Final iOS XCTest interaction driver: **1 passed, 0 failures**, 97.079s.
  [Selected results](evidence/ios-interactions.log) record the visible keyboard and
  unchanged details-return anchor `(24,299,327,39)`.
- Build toolchain warned about future Gradle/AGP/Kotlin support thresholds; builds
  succeeded. This task did not upgrade shared tooling.

Logs: [format](evidence/format.log), [analysis](evidence/analysis.log),
[tests](evidence/tests.log), [Android build](evidence/android-build.log),
[iOS build](evidence/ios-build.log). The managed runtime was
`0.1.0-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-f98b486b54eb4fa6237be0c29842fd0ef5c76412`.
Repository HEAD during verification was `080379bd916f31e81e3ea229cf93705b84dcc28c`,
with existing concurrent local edits; this was not a clean release snapshot.

| Interaction | Android | iOS |
| --- | --- | --- |
| Empty send | No insertion | No insertion |
| Three-line send | Appears once; editor clears | Appears once; editor clears |
| Grow/shrink composer | Three to two lines observed | Height growth/shrink asserted and captured |
| Visible keyboard | Gboard shown; composer remains above it; dismiss works | Editing and dismiss work; software keyboard visible in final full run; editor bottom 601 ≤ keyboard top 653 points |
| Newest send/receive | Newest visible at reversed offset zero | Newest visible at reversed offset zero |
| Receive while reading older | No jump to bottom; visible message shifts upward | No jump to bottom; visible message shifts upward |
| Load older | One batch; current viewport retained | One batch; current viewport retained |
| Reply/select/cancel/quoted send | Exercised successfully | Exercised successfully |
| Delivery update | Display advances; mounted identity tests pass | Display advances; same structural test coverage |
| Menu/callback/disabled action | Current callbacks, open counter and disabled tap checked | Disabled accessibility state and current callbacks checked |
| Details and back | Draft and visible history retained | Draft and visible history checked |
| Long text/emoji/direction/scale | Wrapped text, emoji and RTL exercised; clipping under narrow/large mode is a defect below | Exercised; see captures and gap qualifications |
| Light/dark | Both captured | Both captured |
| Accessibility | Native labels/tree inspected | XCTest accessibility tree inspected |

No actual TalkBack/VoiceOver traversal was performed. Structural labels include
contact/status, editor hint, send/dismiss, per-message reply IDs and delivery
semantics. The initials are decorative next to the spoken contact text. Native
UI trees include offscreen history/covered routes; these inspections do not
establish traversal order, grouping or focus restoration.

## Evidence and provenance

All files under [`evidence/standalone/`](evidence/standalone/) are fresh captures
from `dev.natively.example.chat`. Screenshots were visually inspected; the short
recordings were sampled across their timelines before retention. They contain
fictional task content only. Recordings are reduced-size H.264, silent, with no
claim of frame-accurate performance measurement.

- [Android composer](evidence/standalone/android-composer.mp4),
  [Android history/updates](evidence/standalone/android-history-updates.mp4).
- [iOS composer](evidence/standalone/ios-composer.mp4),
  [iOS history/updates](evidence/standalone/ios-history-updates.mp4).
- Android `grown`, `shrunk`, `sent`, `quoted`, `menu`, `before-details`, `returned`,
  `reading`, `incoming-reading`, `older`, `rtl-large-narrow`, `light` and `dark`
  screenshots retain the relevant states.
- iOS named screenshots retain the same interaction stages. Whole-display
  screenshots, rather than the application's sometimes taller AX frame, were used.

The iOS recordings come from the first standalone automation attempt; its
composer/update flows completed before a later test-query error stopped the run.
They are fresh standalone evidence, not a claim that that entire driver run
passed. Subsequent full checks use the durable [`ChatUITests.swift`](ChatUITests.swift).
The first query used an offscreen incoming label incorrectly; a second attempt
used an outside-menu tap inside UIKit's larger menu hit region. These driver
failures were corrected without changing application behavior.

[`AndroidQA.mjs`](AndroidQA.mjs) is a QA-only adb input/tree/screenshot helper for
this approved device size; it is not application behavior or a build pipeline.
Its brief waits allow capture settling and are absent from application code.
The iOS driver used an existing test-control project copied to `/tmp`, with
parallel simulator testing disabled and the exact existing destination selected.

Historical evidence is separate: [`historical/unkeyed-reply-android.log`](evidence/historical/unkeyed-reply-android.log)
records the earlier pre-relocation native-publication failure. It was captured
using the temporary runner `dev.natively.chatlab.chatrunner`, not the final
standalone identifier. Earlier Counter/temporary-runner screenshots are not
relabeled as standalone acceptance evidence.

An Android emulator process hung/crashed during one pass (QEMU thread-hang logs;
target became offline). The same AVD was cold-booted without loading/saving a
snapshot, preserving data, and the remaining checks were repeated. This is not
attributed to the chat app. Temporary Android handwriting configuration was
restored to its prior absent value and night mode to its original `yes`.

## Framework gaps and next actions

Reproduction steps and the historical failure signature are in
[`REPRODUCTIONS.md`](REPRODUCTIONS.md). No framework fix is included.

| Category | Observed / expected | Owning module | Smallest next step |
| --- | --- | --- | --- |
| Confirmed framework failure, historical | Inserting an unkeyed reply preview ahead of the editor row threw `Coupled removal changed retained native structure`; a valid update should reconcile/dispose incompatible children without an internal publication failure. Explicit semantic keys make the current sample retain the intended editor identity. | `natively_widgets/native_control.dart`, coupled-removal publication, with reconciliation boundary | Reduce the conditional sibling insertion against a native editor; distinguish required unkeyed replacement semantics from intended keyed retention, then add a native integration regression before any repair. |
| Confirmed visual defect | Android narrow body + 1.6× text shows a partially clipped final line in the multilingual message and quote; the unconstrained-height text should accommodate its wrapped native lines. No app `maxLines`, fixed bubble height or overflow truncation was requested. A fresh light launch also clipped the final line of a normal-size fixture; a subsequent appearance update changed its wrapping. | Native text measurement/materialization boundary (`natively_layout` text metrics; Android host TextView measurement/application); exact root cause unisolated | Probe the supplied text at the exact allocated width, scale and RTL direction; compare native measured versus materialized line count/frame before choosing an ownership correction. |
| Confirmed visual defect | Switching a retained Android editor from dark to light left its draft very pale on a light body; a fresh light launch rendered dark draft text. Expected native default foreground contrast to follow the new appearance. | Android native TextField default-style/theme invalidation; exact cause unisolated | Compare retained versus newly created EditText default colors across the same appearance change; add native evidence before changing theme ownership. |
| Missing public behavior/contract | Appending incoming content while reading older history shifts the visible message by the new content height on both platforms. It does not forcibly jump to bottom. Expected: keep the same visible message/within-message position while allowing normal native scrolling. Prepending older content already retains the tested viewport. | `SingleChildScrollView`/`ScrollController`, layout/native scroll extent mapping | Establish an explicit mutation/visible-anchor contract from native platform behavior, then test append/prepend, reverse mode, variable heights, keyboard and active gestures. Do not add repeated app offset corrections. |
| Native-platform difference | UIKit and Android use different menu surfaces, button/icon metrics, selection and navigation appearance; emoji and bidirectional text shaping differ. | Existing native hosts/control mappings | Preserve native ownership; assess per-platform behavior rather than pixel equality. |
| Optional visual polish | Bubbles have rounded corners without tails; quotes show the full message. Compact native title slots can clip the contact name/status at 1.6× scale. | App composition; arbitrary `ClipPath` is deferred, `Text` has no admitted `maxLines`/ellipsis surface | Keep honest bounded composition; consider accessible compact header content separately. Do not add a renderer or silently discard quote content. |
| Evidence limitation, superseded for static obstruction | Earlier iOS recordings had an off-display keyboard; the final full run showed a visible keyboard at `(0,653,440,245)`, with the editor ending at 601. The grown/shrunk/sent screenshots and assertion pass establish unobscured final states; earlier recordings do not establish keyboard transition quality. | Device/test evidence | Keep the provenance distinction; capture a fresh visible-keyboard recording for any future motion-quality acceptance. |
| Checks not executed | VoiceOver/TalkBack traversal, older runtime fallback, physical devices, long-history performance, reload/restart and native pointer identity. | Accessibility/native hosts, capabilities/runtime and test coverage | Run focused checks on approved available targets; retain the distinction between structural AX/model tests and actual assistive/native lifecycle evidence. |

**Recommended next framework work:** first isolate the text-clipping and
publication invariant failures as bounded regressions. For the next capability
slice, prioritize stable visible-message anchoring for history mutation over
additional chat decoration. That enables an essential conversation behavior the
working example cannot honestly supply with today's reversed-scroll surface.
Define native ownership and the observable contract before designing any
coordination mechanism. This recommendation is separate from implementing it.
