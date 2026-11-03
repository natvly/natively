> Repository tooling update (2026-11-03): executable replacements are in `tool/evidence/`. See [tooling instructions](../../../../tool/evidence/README.md) and the complete old-to-new command inventory. Historical measurements remain unchanged. Capture recipes require explicit targets and fresh output paths.

# iOS subtitle navigation transition follow-up — 2026-10-27

**Bounded remedy follow-up:** [new public-configuration comparisons, primary-source check and owner decision](subtitle-navigation-remedy-followup.md). No production correction retained. The new no-subtitle reference has no navigation delegate/appearance writes; the tested hard-edge candidate changes default appearance.

**Verdict: reproduced, not fixed; visual acceptance remains open.** The reported
white/invisible title and very pale subtitle during a held interactive pop also
occur in an independent UIKit application on iOS **26.4**. The matched iOS **27.0**
comparison remains readable during the transition. Returning to a correct settled
appearance is not a pass for the reported defect. No production workaround is
retained, and the combined subtitle/alignment slice is not ready for an
unqualified visual-acceptance verdict. Subsequent owner decision (2026-10-27):
retain native defaults, document the exact 26.4 limitation and add no hard-edge
workaround. See [the final bounded investigation and decision](subtitle-navigation-remedy-followup.md#owner-decision--2026-10-27)
and [combined commit review](subtitle-alignment-commit-review.md).

## Source and method

Checkout: `phase/15-android-page-transition`, HEAD
`0566e9cce0f5d42fbe4381c5ed1139d20f4db44c`, with the existing uncommitted
subtitle/alignment/v15 and Android theme work. This was not a clean-tree test.
Xcode simulator SDK 27.1; actual runtimes 26.4 (iPhone 17 Pro Max) and 27.0
(iPhone 18 Pro Max). Pinned Flutter Zero, simulator **debug** application build.
No physical-device or performance claim.

The separate Dart application initially copied the owner's current example,
including the large Chats bar, subtitle, colored/image rows, mixed actions and
Buttons destination. The owner file was never used as an edit target. A simpler
retained-update fixture then exercised subtitle state changes and callbacks.
A plain UIKit reference uses `UINavigationController`, `UIViewController`,
`UIScrollView`, public item groups and the same managed compact/expanded
attributed subtitle representation. It does not call Natively. Root scroll content
uses green rows and black image-sized areas; it is a controlled analogous backdrop,
not a pixel-identical copy of the photograph or Dart layout.

Protocol: launch light appearance; scroll Chats to a compact bar; push Buttons;
content-swipe from normalized (0.25, 0.65) to (0.50, 0.65), at XCUITest `.slow`
(250 pixels/s), hold three seconds, release to cancel; then swipe to (0.98, 0.65)
to complete pop. Record the screen throughout with `simctl io recordVideo`.
Inspect transition frames as well as settled screens. Repeat push/pop in the
retained-update run. These are real simulator input paths, not delegate calls.

The final reference is the window's direct root navigation controller. An earlier
ordinary child-containment reference reproduced the same 26.4 issue; removing that
containment did not remove the failure. In both final reference variants there
are **no title/appearance writes in navigation delegate callbacks**.

![Matched settled, held-pop and cancelled-pop frames](subtitle-navigation-transition-comparison.jpg)

The sheet shows cropped native bar/content regions, with raw-video timestamps.
It is qualitative visibility evidence, not a contrast-ratio or frame-pacing
measurement. Crops retain the incoming page edge and outgoing title position;
no color/opacity manipulation was applied.

## Observations and controls

| Configuration | iOS 26.4 | iOS 27.0 |
|---|---|---|
| Separate full-example Dart fixture, managed subtitles | Push has late legibility; held/cancelled and completed pop include white/invisible title and pale subtitle; cancellation restores readable text | Title/subtitle remain readable in inspected push, held/cancelled and completed-pop frames |
| Independent direct-root UIKit, managed attributed subtitles | Same transient failure on push and pop, with no framework or appearance writes during navigation | Readable during the matched transitions |
| Independent ordinarily contained UIKit, managed attributed subtitles, no appearance writes | Same transient failure | Readable during matched transitions |
| Dart detail subtitle removed, root subtitle retained | Title still disappears during pop; this is not a both-pages-without-subtitles control | Not separately repeated |
| Independent UIKit, both subtitles absent | Title still disappears in the recorded 26.4 control; this earlier variant resets native title attributes to nil in `willShow`, so it is not the no-write reference above | Not separately repeated |

The initial simple light-background reference did not reproduce. Matching the
scrolled root/content backdrop was important. These observations disprove a claim
that the disappearance is uniquely caused by a Natively subtitle setter, but do
not establish which internal UIKit legibility operation is responsible. They do
not imply that all subtitle configurations or all iOS 26 releases fail.

Public label inspection during a diagnostic run found title/subtitle labels
present, with alpha 1 and semantic label/secondary-label colors, while the screen
rendered them white/pale. This supports a transition-rendering/legibility issue,
not deletion of navigation-item text. It does not identify a private algorithm.
No private APIs or private view types were used as a fix.

## Existing path traced; rejected hypotheses

- `NativelyIosHost.applyAppBarSubtitle` assigns managed compact and expanded
  attributed subtitles, resolving only explicit partial typography/direction/color.
  Removal clears all four plain/attributed properties. The pre-26 branch returns
  without installing content, prompt or titleView.
- The AppBar configuration path assigns title and subtitle when that AppBar's
  properties change. Narrow disposable logging did not show repeated subtitle
  application during the held gesture.
- `NativelyPageNavigation.applyChrome`, `willShow` and `didShow` manage the existing
  bar appearance/direction and navigation lifecycle. They do not themselves set
  subtitle content. Their title-attribute and direction writes were investigated.
- Disposable trials normalizing nil/empty title-attribute writes, avoiding
  unchanged compact/expanded attribute writes, removing the layout-direction
  trait override, and using plain subtitle setters for unstyled text did **not**
  fix the full-example 26.4 reproduction. None is retained.
- A reference with an empty attributed title also failed. The final direct UIKit
  reference proves that Natively's publication callbacks or nested containment
  are not necessary to reproduce this observed rendering failure.

**Confirmed cause boundary:** the current public UIKit representation can render
this way on 26.4 independently of Natively. An exclusively Natively-specific
cause, or a supported native correction preserving all requested semantics, has
not been established. Calling this an exact diagnosis of Apple's internals would
exceed the evidence.

Primary API references: [managed navigation-item subtitle](https://developer.apple.com/documentation/uikit/uinavigationitem/subtitle),
[navigation item](https://developer.apple.com/documentation/uikit/uinavigationitem),
[customizing navigation-bar appearance](https://developer.apple.com/documentation/technotes/tn3106-customizing-uinavigationbar-appearance),
and [standard appearance](https://developer.apple.com/documentation/uikit/uinavigationbar/standardappearance).
The refined attributed subtitle accessors were checked against the public UIKit
SDK headers. API availability does not promise correct rendering in every runtime
transition. The accepted older-runtime no-op and Android v15 mapping are unchanged.

## Fresh checks and limits

| Check | Actual result |
|---|---|
| `natively_widgets/test/icon_button_app_bar_test.dart` | 159 passed |
| Native `AppBarSubtitleTests`, 26.4 | 2 passed: partial compact/expanded attributes and clearing; simulated legacy availability branch |
| Native `AppBarSubtitleTests`, 27.0 | Same 2 passed |
| Full-example Dart + direct UIKit transition input test, each runtime | One test passed per runtime for settled push/cancel/completed-pop assertions; **26.4 transition visuals fail** |
| No-appearance-write contained UIKit reference input test, each runtime | One test passed per runtime for settled assertions; **26.4 transition visuals fail** |
| Retained subtitle update/removal/restoration flow, 26.4 | One input test passed (130.177 s), exercising both applications; reference transition visuals still fail |
| Retained subtitle update/removal/restoration flow, 27.0 | One input test passed (129.524 s), exercising both applications; inspected transition text remains readable |

Each retained-update application completes two pushes, six cancelled pops and two
completed pops. On the Dart fixture the detail counter stays at one while cycling
Subtitle → bold Updated subtitle → removed → restored, establishing retained State
and current input handling across the updates. These checks do not establish
native control pointer identity or comprehensive callback/lifecycle coverage.

![Retained subtitle changes during held transitions](subtitle-navigation-retained-comparison.jpg)

The smaller Dart retained-update fixture has a simpler green root backdrop and
**does not reproduce** the 26.4 legibility failure; this is not an after-fix result.
The independent UIKit reference still reproduces on 26.4 with original, updated
and removed detail subtitles, while its root subtitle remains present. It has no
appearance writes in navigation callbacks. Both runtimes pass settled assertions,
but only 27.0 stays readable in the inspected reference transition frames.

No fresh full-suite, Android, accessibility, RTL, physical-device or iOS 16–25 execution
claim is made. Existing Android theme fixes and v15 tests are reused, not rerun.
The availability-branch unit test is not execution on an older OS.

**No failing-before/passing-after correction is claimed.** The disposable input
probe is a reproducible visual regression case; its settled XCTest assertions
cannot detect the rendering failure by themselves. There is no retained production
change or automated pixel oracle purporting to resolve it.

## Reproduction artifacts and local recordings

- [Disposable Control source/test patch](SubtitleNavigationProbe.patch).
- [Full-example copy fixture](SubtitleNavigationOwnerCopy.dart.txt), built before
  the final full-example transition runs. Copy to
  `examples/counter/lib/subtitle_navigation_acceptance.dart` and build with the
  pinned Flutter Zero simulator command. It references the example's existing
  resources; it does not replace the owner's file.
- [Retained-update fixture](SubtitleNavigationRetainedFixture.dart.txt), used by
  the cycle-enabled version of the retained patch. For the full-example version
  of that test, use action `camera`, one pass/mode and omit the Count/Cycle steps.
- Contact-sheet extraction source (`dart run tool/evidence/media.dart MEDIA.json`).
- Named `*.subtitle-navigation.excerpt.log` files retain only transition markers,
  test-case outcomes and summaries. Exact names are whitelisted in `.gitignore`.

Raw movies and full logs are **local artifacts, not included in Git**, under
`/tmp/subtitle-navigation-followup/`: `final-transition264.mov`,
`final-transition270.mov`, `no-appearance-reference264.mov`,
`no-appearance-reference270.mov`, `no-subtitles-reference264.mov`,
`no-subtitle-valid264.mov`, and `retained264.mov` / `retained270.mov`.
`SUBTITLE_TRANSITION` markers use wall-clock Unix time for locating input in the
video's creation-time timeline, not performance measurements. The final comparison
sheet uses the explicit times printed in its labels. Cancel markers precede the
held gesture; release/cancellation settles later. Only inspected frames support
the visual conclusions; no exhaustive per-frame absence claim.

## Ownership, abstraction and next decision

Existing abstractions inspected:
- AppBar plain-Text projection and retained native-property synchronization.
- Host managed subtitle/partial-font resolver and scroll association.
- Page navigation chrome owner, delegate callbacks and UIKit containment.
- Existing Control fixture/XCUITest and native subtitle regression owners.

Reason a new abstraction is necessary: **none established; none added**.

Ownership analysis:
- Dart owns content, explicit styles, keys and structural constraints.
- Natively owns faithful property translation, capabilities and existing route
  lifecycle integration.
- UIKit owns title/subtitle placement, navigation animation, interactive-pop
  cancellation and transient native legibility.
- Platform requirement being satisfied: preserve UIKit's transition ownership
  while keeping the requested native content readable.
- Why existing ownership is insufficient: not established. The independent native
  reference has the same runtime-specific limitation. New replay/state machinery
  is not justified by this evidence.

Do not change the approved subtitle contract, disable gestures, force colors or
opacity, remove content, or adopt a custom titleView on this evidence. Keep visual
acceptance open. The [bounded public-remedy check](subtitle-navigation-remedy-followup.md)
has now been executed: no native-default-preserving correction was established,
and the readable hard-edge comparison changes scroll-under appearance. The
owner has now accepted the exact documented limitation while preserving native
defaults (2026-10-27); no hard-edge workaround is authorized. These observations
remain evidence of an unfixed native limitation, not completion of overall visual
acceptance or Phase 15.

Flutter API verified: existing complete AppBar inventory reused; no public API
changed by this investigation. Flutter baseline: pinned 3.47.2. Intentional
deviations: managed subtitle/alignment are documented Natively extensions, not a
claim of identical Flutter title animation. Phase 15 and the six-area task remain
open.

## Restoration and protected files

All temporary production trials, both Control Swift sources and the native subtitle
test source match their saved task-start copies byte-for-byte. The disposable Dart
fixture was removed after retaining its source above. No production change is
retained by this follow-up; existing uncommitted subtitle/v15/Android changes remain.
Only evidence/report updates are retained. No index changes, commits, pushes,
physical-device operations or simulator creation; no XCTestDevices clones remain.

The owner files were never edited by this task. `icon_button.dart` changed
externally during execution: initial SHA-256
`a088f39a9a9429508d3bcbfc2303a1448d028f2231f388ab6f462411cbe102ca`, final
`e197e5b48e99f3fac7abea1a0d1597612a6333cec5655ee3339a354fe4a193a0`.
That external version was preserved without restoring it. The Xcode project hash
is unchanged:
`3a52ef51eadd37f7061aa5ef45c3cf4c692346dda24f7761f5a6f23d99a09eb8`.
The owner's recording was not changed or removed.
