# Adaptive-search acceptance completion — 30 October 2026

The bounded physical VoiceOver check is complete for default disposal and optional
retention. Fresh native comparisons pass on Android and iOS 26.4/27.0. No new
production defect was established by these checks; no production correction was
made. The accepted Column publication correction is preserved.

**Complete-search acceptance remains blocked by two concrete prerequisites:**
legacy iOS execution and an implemented production Dev transport. These are not
waived by the passes below. The combined experimental slice can be reviewed for
packaging with those explicit gates; this report is not a clean commit-tree
validation, an unqualified acceptance claim or permission to commit. Phase 15 stays open.

## Source and finite checklist

HEAD `773cd7c91fa65eb6a8d41a43684c5dec1389f297`, branch
`phase/15-android-page-transition`, existing dirty search checkout. The
[manifest](manifest.json) records protected-file hashes, retained probe sources
and local-only raw artifacts. The owner's example and Xcode project were not
edited. No index changes, commit or push.

This follow-up closes the outstanding bounded checks rather than repeating
publication, IME or lifecycle suites:

| Check | Result and provenance |
| --- | --- |
| Actual VoiceOver, default disposal | **Fresh owner-assisted pass**, separate profile Search Acceptance on identified iPhone 14 Pro Max / iOS 27.2 (24B119). Actual swipes/double taps, query entry, keyboard submission, dimmed result, Annual activation, asynchronous replacement, dismissal/focus and fresh reopen checklist: owner replied “It works fine.” This is a checklist-level observation, not a detailed spoken transcript or new instrumented callback count. |
| Actual VoiceOver, retention | **Fresh owner-assisted pass.** After enabling retention, activating Annual and waiting for New, owner reported “New report was still visible when I closes and open search again”; asked specifically whether this was an announcement or sight alone, owner clarified **“Announced; focus usable.”** This establishes accessible retained content on reopen. |
| Device restoration | VoiceOver restored **OFF**, verified by device status. Separate app did not replace Counter. No phone OS change. Phone-call interruption was recovered by foregrounding the test app; it is not a search lifecycle failure. |
| Android matched native theme interruption/style clearing | **Fresh pass**, API 37.2, MDC 1.14.0, debug, Fold emulator using host GPU/Metal, font scale 1.5. Owner/reference each pass; recorded runs 1 / 9.251 s and 1 / 15.296 s. SHOWING → dark construction-theme replacement → SHOWN; explicit query color/size → light → clear to native defaults; HIDING → dark replacement → HIDDEN; reopen; query/selection/results-root retention and retired submission listener checked. Final geometry runs pass 1 / 4.559 s and 1 / 4.272 s. |
| UIKit matched native theme interruption/style clearing | **Fresh pass**, scene-backed debug native fixtures on iOS 26.4 (23E244) and 27.0 (24A434), accessibility XXXL trait. Each test runs Natively owner and independent UIKit reference: **1 / 44.972 s**, **1 / 50.551 s**, zero failures. Actual software keyboard Search is mandatory; each observes `Submission 1: report`, one result activation, disabled result, explicit style, light update, clearing, completed dismissal and reopen. Theme changes occur in willPresent/willDismiss. |
| Full Dart application / ordinary Column | **Reused accepted pass**, not replaced by native probes: [Column correction](../column-publication-fix/README.md), 39 publication + 5 bootstrap tests, Android original application two runs and iOS 26.4/27.0 two asynchronous cycles. Original loading-label removal with retained results now works. |
| Full Dart Android essential input/disposal/retention | **Reused pass**, API 24 combined tests 2 / 10.539 s, API 37.2 1 / 11.180 s. Real keyboard submission, async interaction, close/dispose/fresh reopen and retained reopen. Native probe programmatic input is supplementary, not substituted for those tests. |
| Lifecycle, composition, Back, focused-row publication | **Reused pass** in linked extended matrix: actual English/Japanese IME, predictive cancellation, TalkBack swipes/focused-row removal, Android owner/theme teardown, iOS timing-gap/scene-backed removal, cleanup leases and ABI 8 failures/recovery. No new change invalidates those checks. |

The manual “dimmed button” announcement is UIKit's disabled terminology, not a
failure to expose disabled state. Exact once-only application events and disposal
counts remain backed by the reused instrumented flows; a brief manual reply is
not presented as a new event trace. The physical pass does not cover every
VoiceOver setting or older OS.

## Native visual and motion findings

The probes use equivalent native results, theme, text scale and starting layout.
Android's independent reference synchronizes query into its closed SearchBar;
both retain `report`. Both use one valid content root and observed system top
insets. Neither puts the title behind the status bar. Reference construction-theme
replacement uses public MDC APIs to model the same approved application policy.

Inspected settled comparisons and transition samples show matching native search
placement, surfaces, style clearing, usable results and completed dismissal/reopen
under these conditions. There is no newly demonstrated Natively-specific visual
defect. Captures do **not** establish frame-exact motion equivalence or performance.

- Android SHOWING captures initially appeared to have different spacing. The
  final public geometry logs show identical allocated bounds in every recorded
  phase: entry `(534,9,989,137)`, parent `(0,156,2076,156)`, horizontal padding
  `(20,20)`, viewport `(2076,2152)`, results Y `0`, all in pixels. Screenshots sample
  different animation/keyboard phases; positive geometry alone is not visual
  acceptance. The inspected recordings show both native opening/closing paths.
- Android's results/page controls are deliberately constructed in the initial
  light context on both sides, while search construction themes change. This
  compares the search owner, not whole-page dynamic color or contrast acceptance.
- iOS 27 captures immediately after appearance changes show transient doubled
  application text on **both** sides. Sampled transitions settle without a
  stranded surface. This is retained as comparison evidence; no unsupported
  claim about UIKit's internal cause or perfect frame timing is made.
- The iOS search receives accessibility XXXL. Results use equivalent native
  buttons, but not a preferred-font scaling oracle; this is not a claim that
  every application result font scales identically.
- Native comparison fixtures do not run Dart. The application/publication and
  State guarantees come from the linked full-Dart evidence and physical app.

[Android comparison](android-contained-comparison.jpg) ·
[iOS 26.4 comparison](ios26-matched-theme.jpg) ·
[iOS 27.0 comparison](ios27-matched-theme.jpg)

Inspected row-major motion samples: [Android owner](android-owner-contained-samples.jpg),
[MDC reference](android-reference-contained-samples.jpg) at 2 fps;
[iOS 26.4](ios26-theme-final-samples.jpg), [iOS 27.0](ios27-theme-final-samples.jpg)
at 1 fps. iOS recordings contain owner then reference. Home-screen/launch frames
are recording lead-in/out, not search results. Sampling can miss shorter artifacts;
these are not physical display-hitch or finger-latency measurements. Raw movies
and full logs are **local, not included in Git**; exact paths/hashes are in the manifest.

## Failed harness evidence reconciled

No passing rerun is used as the explanation of an earlier failure:

1. The initial disposable iOS fixture asserted that UIKit's pre-presentation
   UITextField stayed identical across presentation, crashing at its own
   precondition. The independent reference owns that editor lifecycle too.
   The final assertion checks identity **within style application**, which is
   the relevant Natively guarantee, and logs cross-presentation changes separately.
2. The next driver required a software keyboard before tapping the native search
   field. Both runtimes failed that observation. Final input taps the field,
   requires the keyboard, then requires its Search action and callback assertion.
   Submission is not optional and result activation is not substituted.
3. A temporary results button accessed the presenting page's `view.window` after
   UIKit could detach that view. The fixture now captures its presentation window
   weakly in willPresent. No production observer or lifecycle mechanism was added.
4. Android's initial disposable overlay exposed the underlying Flutter root and
   captured frames before a frame commit. The final fixture uses one Activity
   content root and the public frame-commit callback. This is a fixture correction,
   not production geometry compensation.

[Run excerpts](run-excerpts.txt) retain failures and final passes. Full failed
logs/result bundles remain local. No arbitrary delay/retry or weakened production
assertion was added.

## Exact remaining prerequisites and separate observations

| Item | Status, evidence and smallest next action |
| --- | --- |
| iOS 16–18 runtime execution | **Not executed; external setup blocked.** Available simulator runtimes are 26.4/27.0/27.1, Xcode 27.1 (27A9275), macOS 27.0.1. Reused official download attempts for 17.5 universal, 18.0 default, 18.5 universal/ARM64/default and 18.6 default report unavailable catalog variants (exit 70). No matching runtime DMG or alternative installed Xcode was found; accessible phones do not provide a legacy runtime. Obtain an Apple-distributed compatible 17/18 runtime DMG and import with `xcodebuild -importPlatform`; if this toolchain cannot execute it, use the matching supported Xcode/host. iOS 16 needs its compatible toolchain/host or an authorized device. Newer runs/conditionals do not establish this acceptance. No physical OS change was attempted. |
| Android API 23 generated app | **Concrete substrate mismatch**, image installed but pinned Flutter's minimum is API 24. API 24 is the oldest executed full app. Resolve native declared support versus runtime minimum separately before claiming generated API 23 support. No minSdk change made. |
| Live Dev | **Production transport absent.** `docs/SUPPORTED_SURFACE.md` marks it planned; bootstrap constructs `FfiMutationConsumer` (`packages/natively/lib/src/bootstrap.dart:636`). The only production MutationConsumer is FFI; other consumers are test fakes. ADR-0003/0008 and TESTING require parity but do not supply the missing mutation/measurement/event/capability bridge or bootstrap selection. Smallest prerequisite: implement that approved framework subsystem, then execute this app through it. It is not another search renderer and is not supplied by Flutter debug mode. Codec parity is supplementary. This task did not invent a mock or silently waive the requirement. |
| Historical pre-tap publication rejection | Exact trigger remains unknown; passing manual/automated flows do not explain it. Retain failed evidence. The later confirmed Column failure had a logged cause and accepted correction; causal equivalence is not claimed. No supersession amendment is justified by the historical observation. |
| Whole-application root replacement | Separate guarded framework restriction; not the admitted search results/query or owning page/sheet removal path. No broadened publication permission. |
| Ordinary Column restriction | The confirmed retained-suffix classification defect is **fixed and accepted**, with original composition verified. Do not keep listing it as an unresolved search limitation. |

The owner verified `resizeToAvoidBottomInset: false` as existing Scaffold policy;
its default and native AppBar movement remain unchanged. Accepted iOS 26.4 native
navigation legibility remains unfixed and bounded to the documented conditions;
no hard-edge workaround. Separate Android image-memory scrolling work remains out
of scope.

## Reproduction, inventory and ownership

Retained actual sources: [Android native comparison](AndroidSearchThemeMotionComparisonTest.kt.txt),
[UIKit fixture](SearchThemeProbe.swift.txt), [scene entry patch](SceneDelegate-probe.patch),
[mandatory-input driver](ControlTests.swift.txt). Apply the scene patch and append
the UIKit fixture only in the separate generated acceptance project. Build its
Runner Simulator app, install on the selected runtime, then run the Control test
`testMatchedThemeInterruptionAndStyleClearing` with parallel testing disabled.
For Android, compile the comparison into that generated project's AndroidTest APK,
install it and the matching app APK, then invoke AndroidJUnitRunner with
`-e class com.natively.android.SearchThemeMotionComparisonTest`; run once with
`-e reference false`, once with `-e reference true`. Use an explicit emulator serial.
No local filesystem path is used as a committed dependency.

The temporary generated-project SceneDelegate was restored byte-for-byte after
retaining its patch. Owner project/source registration was never edited. Retained
changes in this follow-up are this evidence package and status reconciliation in
the extended matrix, manual VoiceOver record, final review and supported surface.
No production abstraction, ABI, lifecycle or public API change.

Existing abstractions inspected:
- Native search construction/theme, editor configuration and delegate owners.
- Search Element/controller observation, retained presentation root, ordinary
  reconciliation/publication, capabilities and bootstrap transport selection.
- Existing independent native and full-Dart acceptance fixtures.

Reason a new abstraction is necessary: none.

Ownership analysis:
- Dart owns intent, query/results configuration, application State and structural layout.
- Natively owns translation, approved lifetime release and validated publication.
- UIKit/MDC own editing, accessibility, presentation, keyboard and native motion.

Platform requirement being satisfied: verify actual interaction and native
configuration without replacing native behavior. Existing ownership is sufficient;
the corrected problems here were test/reference setup, not a new ownership gap.

Flutter API verified: no new public surface. The existing pinned Flutter 3.47.2
audit is reused. Intentional deviations: adaptive AppBar search/results retention
are documented Natively extensions, not Flutter rendering/navigation equivalence.
