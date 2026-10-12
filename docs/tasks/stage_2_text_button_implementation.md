# Stage 2 — First TextButton implementation

## Current continuation: coordinated production-ready TextButton

**Status: approved H1–H3 implemented; shared removal/publication correction
VERIFIED and both complete expanded native flows PASS (2026-10-12).**
The 2026-10-11 owner instruction accepts the exact styled-text v4 schema,
non-layout component wrappers and ordinary styling/interactions in
[ADR-0037 H](../adr/0037-button-content-projection-and-native-fitting.md#h-expanded-button-contract--partially-accepted).
H4 contains the one remaining concrete resource/v5, composed-host and
public-semantic proposal. Those dependent APIs are unapproved; they do not stop
independent H1–H3 implementation. Full TextButton production readiness is not
claimed. The completed first-slice record below is historical and preserved.

The current developer example is
[text_button_demo.dart](../../examples/counter/lib/text_button_demo.dart).
Historical test orchestration described below now lives in
[text_button_acceptance.dart](../../examples/counter/lib/text_button_acceptance.dart);
the example/fixture separation and quick-tap correction are recorded next.

| Coordinated implementation checklist | Current outcome |
|---|---|
| Styled fitting and shared configuration | Implemented separate optional v4 capability, mappingVersion 2, exact 36-byte padding extension and typed metric key. Legacy text v1/v2 and button v3 dispatch/capability retained. Detached/live/Phase A use the same descriptor; explicit Android content padding replaces managed insets once. |
| Component wrappers | Implemented scoped Element child inflation and normal ComponentElement lifecycle, validating the current plain Text terminal before physical registration. No layout terminal is dropped. Added lazy-mount initial completion through the existing adapter; no engine/queue change. |
| Styling/theme/state/focus | ButtonStyle, TextButtonTheme/Data, ThemeData aspect, WidgetStateProperty/controller, styleFrom, property resolution, Dart size constraints/alignment and native event/focus mappings implemented. Caller-owned inputs detach without disposal. Complete iOS and Android expanded flows now pass, including removal and final continuing input. UIKit pointer/hardware-key coverage is not established. |
| Deterministic/reference checks | 23 expanded Flutter cases PASS (reused). 18 public/wire cases, 24 projection cases including five unsized layouts and lazy removal, 245 shared regressions, 19 Android measurement tests, 10 distinct UIKit fitting cases and 12-package architecture checks PASS. Native mounted acceptance is recorded separately below. |
| Unapproved content/public choices | H4 supplies exact glyph-resource/v5 fields, native composed-content strategy and shape/hit/role/render limitations. No icon fields encoded into accepted v4; no composed host or extra public parameter implemented. |
| Final completion | Bounded shared publication repair and full native runtime acceptance pass. H4 remains unapproved, AppBar BLOCKED and ADR-0036 Proposed/BLOCKED; whole TextButton production readiness is not claimed. Independent release and hygiene checks are recorded separately. No staging/commit/push. Routine logs are outside the repository; historical evidence is unchanged. |

Existing abstractions inspected: Element/ComponentElement scoped child inflation;
NativeControlElement/root event/focus/materialisation ownership; Theme/MediaQuery/
TextStyle and ChangeNotifier; intrinsic service/context/cache; FFI codec/transport/
bindings; both native descriptors, Phase A validators, registration/cleanup and
resource owners; original Control probes. New abstractions are limited to missing
shared style/state values, typed padding descriptor and private projected adapter.
No second scheduler, layout, environment, navigation, cache or native owner.

Ownership: Dart owns configuration, inherited lifecycle and final structural
frames; Natively owns projection, cache/transport and one canonical transaction;
UIKit/Android own native views, internal content, input, focus eligibility and
feedback. Styled detached fitting must describe the displayed control. Existing
ownership is sufficient; approved H1/H2 extend its inputs/terminal selection.

### Readable examples and immediate native press feedback — 2026-10-12

The developer demo now has four private widget sections for ordinary/disabled,
styled, tap/long-press and naturally sized TextButtons. Constructor usage stays
visible; it contains no acceptance controllers, artificial size wrappers or
callback phases. The separate acceptance fixture preserves its original labels,
keys, counters, contact updates, focus, coverage, removal and completion checks.
Named callback modes replace numeric modes. Its styled flow is the default;
`NATIVELY_STYLED_BUTTON_DEMO=false` selects the earlier projection flow. See the
[Counter instructions](../../examples/counter/README.md#textbutton-examples).
All extracted subtrees use dedicated widget classes, with meaningful declaration
groups and one blank line between sibling widgets in multiline lists.

The owner separately authorised moving the entire `example/` directory to
`examples/`, including navigation unchanged, and replacing exactly two ignore
paths. The move check recorded 2,767 unchanged navigation entries with identical
inode, size, modification time and symlink targets. Subsequent concurrent
navigation edits are preserved. Active template/tool/documentation paths follow
the rename; historical evidence bytes and recorded commands are retained.

Held-press fading did not prove quick-tap feedback. UIKit's default
`UIScrollView.delaysContentTouches` delayed touch-down until short taps had ended.
The owner approved a narrow native scroll-delivery correction. The existing
`NativelyScrollView` now delivers touch-down immediately and permits UIKit's
`touchesShouldCancel(in:)` hook to cancel UIButton tracking when scrolling begins.
Both ordinary UIButton and `NativelyConfiguredButton` must yield: limiting the
hook to TextButton blocked genuine drags beginning on the fixture's ordinary
buttons after text scaling. Text fields and sliders keep the superclass policy.
Neither button configuration, highlighting nor fade timing is emulated.

Existing abstractions inspected: the public demo/fixture components, retained
`NativelyConfiguredButton`, `NativelyScrollView` and its UIKit delegate hooks,
independent Control references and existing mounted/input acceptance pairs.
Reason a new abstraction is necessary: none. Dart owns declared composition and
frames; Natively owns the existing adapter/transport; UIKit owns contact,
highlighting, cancellation and scrolling. The native scroll owner's existing
hooks are sufficient, with no additional scheduler, state machine or view.

The running introductory Natively app was recorded under genuine short taps.
Intermediate frames visibly show **OK**, **Save document** and **Save** fading
and restoring; the save counter advances once per tap. This is actual public
runtime evidence, not just a highlighted flag or an independent native fixture.
The diagnostic's unrelated final offset assertion failed because the short page
fits its viewport and elastically returns; it is not counted as a passing test.
Real scrolling and cancellation are verified by the complete styled fixture.

| Affected verification | Result |
|---|---|
| Introductory public demo | iOS genuine-input smoke: one test, zero failures, 16.408 s. Android isolated native-input smoke passes counters, disabled/re-enabled, style, tap/hold and natural sizes. Both debug builds pass. |
| Styled acceptance fixture | iPhone 17 Pro / iOS 26.0: driver 107.659 s and mounted observer 135.710 s, one test each, zero failures, all 17 checkpoints. Android API 36: one test, zero failures, 22.475 s. |
| Earlier projection fixture | Same iOS runtime: driver 52.742 s and mounted observer 93.505 s, one test each, zero failures. Android API 36: one test, zero failures, 12.358 s. |
| Scroll delivery regression | One real-UIKit native method, zero failures, 0.095 s: immediate delivery, both button types yield, text-field/slider superclass policies retained. |
| Final source/project checks | Four targeted Dart files format without changes; example/fixture analysis has no issues; six CLI template cases, 12-package architecture and all six hygiene suites pass. |

Android uses the responsive API 36 control AVD
`Natively_Phase15E_Pixel9Pro_API36_Control_20261011`; iOS uses simulator
`A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`. Earlier contaminated/failed attempts
remain separate from these passes. Routine logs, recordings and captures stay
outside the repository under `/tmp/natively-text-button-readability-20261012/`.
Unchanged fitting, API, conformance and other-phase evidence is reused.
Updated relative documentation targets resolve. The pre-existing Phase 4 report
link in `native/ios/README.md` remains unresolved and is outside this correction.
Flutter API verified: the existing complete TextButton/styleFrom audit, baseline
**Flutter 3.47.2 / Dart 3.13.2**; no public member or new intentional deviation.
H4 remains unapproved, AppBar BLOCKED and ADR-0036 Proposed/BLOCKED. No staging,
commit, push or further phase work is authorised.

### Historical native plain appearance correction — 2026-10-12

This corrected the resting fill under the previous `.plain()` profile. Its
passing comparisons did not prove the traditional default system-button fade
requested by the owner. The correction below supersedes that iOS appearance
mapping; the earlier results remain evidence for their recorded profile only.

The solid-blue resting fill was caused by assigning an absent resolved colour
to `UIBackgroundConfiguration.backgroundColor`: UIKit interprets `nil` as tint,
rather than preserving the fresh `UIButton.Configuration.plain()` background.
[Apple's background contract](https://developer.apple.com/documentation/uikit/uibackgroundconfiguration-swift.struct/backgroundcolor)
establishes that distinction. The shared
[configuration builder](../../native/ios/Sources/NativelyIos/NativelyMeasurementHost.swift)
now assigns the background only when `buttonBackground` resolves an explicit
background or overlay. Retained updates still use a freshly prepared template,
so removing a fill restores the native plain baseline on the same button.
Explicit transparent colour remains a present override. Nearby foreground
fallbacks intentionally retain UIKit's disabled-colour resolution.

The existing fitting harness reproduced the defect before the correction:
two new methods failed with 24 assertions, including rendered differences.
After correction, **13 distinct UIKit methods pass** (12 in 1.809 s and one in
1.769 s), including all ten existing affected fitting/style cases. **48 rendered
comparisons** match an independently configured UIKit plain reference exactly
on white and nonwhite surfaces. They cover default/foreground/font-padding,
fill replacement/clearing/transparency/overlay removal, light/dark and native
normal/pressed/held-update/cancelled/disabled/re-enabled states. State observations
and nonblank rendered pixels are both checked; genuine input is verified below.

The rebuilt public Dart demo passed one cooperating iOS flow on iPhone 17 Pro,
iOS 26.0: the input driver passed in **82.829 s**, and the mounted observer passed
in **103.917 s**, each with zero failures. Android API 36 on
`Natively_Phase15E_Pixel9Pro_API36_Control_20261011` passed **one public-runtime
instrumentation test, zero failures, 22.006 s**, plus two existing focused native
unit cases. Real input covers tap/hold/release/cancellation, style while held,
child-colour clearing, disable/re-enable and focus; Android also proves native
hover and hardware-key activation. Identity and intrinsic fitting remain stable.
I inspected actual public-runtime screenshots: iOS labels are readable without
blue fill; Android and the lower generic controls retain their native appearance.
The public Dart fixture and Android production mapping were not changed.

The focused variants stop before removal and preserve every original full-flow
assertion. At that checkpoint the publication blocker below was unresolved;
the subsequent approved repair is recorded separately. H4 remains unapproved.
This is an appearance pass, not full TextButton production readiness. Existing
23-case Flutter 3.47.2 / Dart 3.13.2 reference evidence is reused because shared
style resolution and null/clear semantics are unchanged. Native plain appearance
was the intentional UIKit mapping at that checkpoint; the traditional system
mapping below supersedes it. Routine logs
and captures are local under `/tmp/natively-text-button-appearance-*` and
`/tmp/natively-text-button-*-public-*.png`; no new repository evidence collection
was created. Architecture (12 packages), hygiene (six suites), documentation
links and whitespace pass. No staging, commits, ABI or ownership changes.

### Traditional system-button press fade correction — 2026-10-12

The Control reference uses `UIButton(type: .system)` with no configuration.
Natively assigned `.plain()`, selecting a different UIKit feedback profile.
The earlier 48 rendered comparisons used another `.plain()` button, so they
could not establish the requested traditional fade. The owner's recording
shows that distinction during contact, rather than merely at rest.

Existing abstractions inspected: `NativelyMeasurementHost.configureButton`,
`makeConfiguredButton`, `applyConfiguredButton`, `NativelyConfiguredButton`,
the shared native preferred-fit query and metric context, Control's native
reference and the public mounted observer/input driver. Reason a new abstraction
is necessary: none. The existing subclass and its native state-event handling
are retained without changes.

The shared native builder now leaves configuration unset. It applies the title,
resolved font, normal/declared disabled foreground, physical content insets and
optional composed background/overlay through UIKit value setters. Absent normal
foreground stays unset, so clearing an explicit colour restores inherited tint.
No highlighted colour, opacity or animation is assigned. Absent fill clears the
background. Prepared measurement and live updates use the same native profile;
compatible updates preserve the control and its active highlighting. Actual
disable still cancels contact through the existing subclass. The native resource
identity is `TextButton/system-default/map2`, preventing reuse of the old profile's
metric cache entry without changing an ABI or wire shape.

Ownership analysis: Dart owns declared styling and structural constraints;
Natively owns shared preparation and value transport; UIKit owns internal title
layout, touch/highlight state and the visible fade. The platform requirement is
traditional system-button feedback under genuine touch. Existing ownership is
sufficient; removing the conflicting configuration restores that native mapping.
No generic Button, Android, navigation or publication implementation changed.

The focused fitting harness uses independently configured default system buttons,
including foreground clearing and inherited tint, explicit padding/fill, disabled
state, light/dark appearance, retained held updates and restrictive allocations.
**13 distinct native methods pass**: 12 in the first focused selection, followed
by the corrected required-self-constraint diagnostic alone. **48 rendered
comparisons** have zero channel difference. One initial diagnostic expectation
encoded the old plain profile's self-constraint behaviour; the default system
reference honours those constraints without allocating a frame. Production
compressed preferred fitting installs no self constraints and remains unchanged.

The mounted public test adds one independent default system reference solely
inside the test window. Genuine Android input and previously completed expanded
publication/removal evidence are reused; neither programme is rerun. The iOS
driver retains every existing appearance-flow callback/style assertion and then
presses the independent reference and the ordinary Dart-created Natural Row
TextButton. Comparing Natural Row before the callback checks initially offset
their shared demo tap counter; moving that comparison afterwards preserves all
original assertions and verifies its one real activation. Disabled foreground
and pressed-overlay expectations now use the existing resolved style inputs.
The reference also follows actual enabled transitions when a previously seen
phase recurs after disable-during-contact; otherwise it remains disabled and
cannot supply genuine held reference evidence. That failed observer attempt is
preserved separately from the corrected comparison.
These are test-fixture corrections, not new native event or layout mechanisms.

The final paired public-runtime comparison passes on **iPhone 17 Pro / iOS 26.0**
(simulator `A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`): the genuine-input Control driver
executes **one test, zero failures, 92.032 seconds**; the mounted Natively observer
executes **one test, zero failures, 139.247 seconds**. The existing 15 appearance
checkpoints retain their fitting, callback, style, enabled-state and native-identity
assertions. Genuine holds, release, drag-out cancellation, long press, disable and
re-enable, explicit foreground/clearing and style change during contact are exercised.
The ordinary public Natural Row TextButton and styled public action both visibly
fade in the running app, alongside the independently configured system button.
Intermediate full-window captures were inspected, including contact and release.
All three controls have a measured held title-presentation strength of approximately
0.20 against resting 1.0; release captures show intermediate restoration. These are
observations of UIKit, not production opacity/timing constants. Ordinary buttons
remain unfilled. The original report incorrectly described the styled action's
faint held background as an explicit demo overlay: current source confirms that
`styleFrom` derived it from foreground colour without an explicit overlay request.
The focused correction below removes that implicit iOS fill. This earlier pair
established fade, not absence of an unwanted styled background. It is recorded in `public-driver-reference.log`,
`public-observer-reference.log` and `public-press-reference.mov`.

Routine build/test logs, genuine-input recording and intermediate window captures
are outside the repository under `/tmp/natively-system-fade-20261012/`. Historical
failed attempts remain there and are not counted as passes. The current mapping
is the owner-approved amendment in
[ADR-0037 E](../adr/0037-button-content-projection-and-native-fitting.md#e-configured-native-admission-appearance-and-preparation--accepted).
Existing Flutter 3.47.2 / Dart 3.13.2 public/style-resolution evidence remains
valid; this correction changes the intentional UIKit appearance mapping only.
Final architecture (12 packages), hygiene (six suites), relative documentation
links and whitespace checks pass. The public Dart demo and excluded `.gitignore`
remain byte-identical to the start of this correction; no navigation files changed.
H4 remains unapproved, AppBar BLOCKED and ADR-0036 Proposed/BLOCKED. There is no
new public API, production-ready claim, staging, commit or push.

### Implicit foreground overlay correction — verified 2026-10-12

The readable public `text_button_demo.dart` supplies foreground, typography and
padding for **Save changes**, with no background or overlay. `styleFrom` derived
a Material overlay from that foreground; the existing resolver transported it
as `buttonOverlay`, and the unchanged UIKit setter composited it into the native
background during contact. The fault was in native style resolution, not the
example or UIKit's default fade.

Existing abstractions inspected: `TextButton.styleFrom`, `ButtonStyle.copyWith`
and `merge`, `WidgetStateProperty`, `TextButtonTheme`, `_ButtonConfiguration`,
the shared detached/live UIKit configuration and the existing frame observer and
genuine-input driver. The owning module is `natively_widgets`. One private
`WidgetStateProperty` subtype retains overlay provenance because resolved colour
alone cannot distinguish an implicit foreground overlay from an explicit one.
It preserves the same public pressed/focused/hover/resting values through
copy/merge and theme reuse. The existing resolver filters only implicit overlays
on iOS, **before** widget-to-theme fallback; explicit component overlays therefore
remain eligible even under locally supplied foreground styling. No new renderer,
view, scheduler, state machine or public API is introduced.

Explicit backgrounds and overlays retain their accepted native mapping, including
replacement, transparent values and clearing. An explicit iOS overlay is a
state-resolved native background fill, not Material ink; it is not silently lost.
Android continues receiving the derived Material overlay. UIKit owns highlighting,
fade and scroll cancellation; Dart owns immutable style inputs; Natively resolves
and transports admitted properties. Detached/live configuration, fitting and
quick-touch delivery remain unchanged. H4 is not started.

Focused deterministic verification passes **31 projection/state cases**, including
three new iOS implicit/explicit/theme and Android regressions, plus **nine public
style/API cases**. The implicit-overlay case failed against the original mapping
before the correction. A broader unchanged public API compile-fixture test still
fails because `named-icon` expects omitted `icon` to be rejected, although the
existing `TextButton.icon` factory admits its default null icon. This pre-existing
test inconsistency is preserved separately; the broader file is **not** reported
green. Affected analysis reports no issues.

The actual readable public demo passes its paired genuine-input comparison on
**iPhone 17 Pro / iOS 26.0**, simulator
`A0A9D995-A770-4D4B-BC0F-1CA93F3B8F2B`: **one driver test, zero failures,
36.603 seconds**, and **one mounted observer test, zero failures, 64.635 seconds**.
The independent reference is a traditional `UIButton(type: .system)` with equivalent
explicit foreground, font and content insets. The running Dart-created default
and purple/red styled buttons visibly fade during quick taps and holds with a
clear background. Held and intermediate release captures were inspected; styled
and reference held title strength is approximately 0.20 against resting 1.0.
These are UIKit observations, not hard-coded production opacity or timing.
Every observed frame asserts nil configuration and background for the actual
default/styled buttons. Fitting matches the independent reference, native IDs
**9** and **14** retain their objects, disable/re-enable succeeds, and a genuine
drag beginning on the styled button scrolls without activation or stuck highlight.
Long press also runs through genuine input. An initial observer failure used
Flutter Material red in the independent fixture; correcting it to Natively's
actual pure `Colors.red` preserves the failed evidence and the original assertions.

Android's focused existing Material native test
`styledV4PaddingReplacesManagedInsetsAndRetainsFeedback` passes **one test, zero
failures, 4.132 seconds**. It checks independent native fitting, padding, retained
feedback/background identity and disabled cleanup. Unchanged explicit UIKit
background/overlay replacement and clearing evidence, held style-update behaviour
and prior quick-tap/scroll acceptance are reused; completed platform programmes
are not repeated.

Flutter API verified: the existing complete TextButton/default-icon/29-argument
`styleFrom` inventory and eleven-input style oracle remain unchanged. The
foreground/overlay derivation was rechecked in pinned Flutter **3.47.2 / Dart
3.13.2**, revision `d3b14c876900e553bc736ca19295fc09e3853e8e`. Intentional deviation:
implicit Material overlays do not request an iOS fill; explicit overlays retain
the admitted native composition. Diagnostics, video and contact captures remain
outside the repository under `/tmp/natively-text-button-overlay-20261012/`, with
corrected captures in `public-corrected/` and paired results in
`public-driver-corrected.log` / `public-observer-corrected.log`.

### Ordinary Text scale correction — verified 2026-10-12

The demo does not constrain its heading/status rows to fixed heights. The defect
was in the existing widgets adapter: Text display read the nearest MediaQuery,
while its intrinsic node retained the application-root scale. A local 1.0 → 1.5
change displayed font 21 inside the previous 17-point allocation. An additional
compatible-update defect recomputed both old/new properties after the inherited
media changed, losing the native font update for fresh Text widgets with unchanged
content; the first corrected native flow exposed this on the input-status row.

[Text](../../packages/natively_widgets/lib/src/text.dart) now resolves local scale
and rich metric runs before layout.
[NativeControlElement](../../packages/natively_widgets/lib/src/native_control.dart)
applies that existing-owner context hook during both inherited rebuild and
compatible update, compares properties against the last resolved configuration,
and uses existing geometry/property invalidation. The root-scale walk respects
Text's local override. Existing abstractions inspected: MediaQuery/InheritedModel,
NativeControlElement/RootElement, IntrinsicLeafLayoutNode, MeasurementRequest/cache,
LayoutOwner, dirty queue and native UILabel/TextView mappings. No new abstraction
or transaction phase is needed. Dart owns configuration and structural layout;
Natively connects inherited metric inputs to the existing measurement/layout and
mutation owners; UIKit/Android retain intrinsic measurement and presentation.

Four focused regressions (plain/rich × Column/ListView) fail before the correction
and pass after it. They cover short/wrapping text, const retained and freshly
configured siblings, effective width/scale/runs, parent and sibling geometry,
Element/native IDs, property invalidation, explicit local scale over root changes,
and cache reuse: two initial native measurements, two at 1.5, none on return to
1.0. The five affected widget-test files pass **64 distinct cases**, including
these four and existing theme/media/projection checks. Final widgets analysis,
formatting, architecture (12 packages), hygiene (six suites), links and whitespace
checks pass.

Genuine public-demo iOS input passes **one driver test (12.861 s)** and **one
mounted inspection (27.785 s)** on iPhone 17 Pro/iOS 26. At width 362 points,
scale-1.5 labels independently fit in **25.33 points** and receive **26 points**,
with sibling origins **0, 26, 52**; baseline/return allocations are **17 points**
at origins **0, 17, 34**. Native labels retain IDs 5/6/7. The actual scale-1.5
window capture was visually inspected: all three rows are readable without
unintended overlap. Android API 36 public-runtime input passes **one test,
zero failures (3.685 s)**: font 14 → 21 → 14, allocation 17 → 25 → 17 logical
units, independent native fit 16.33 → 24.33 → 16.33, consecutive sibling frames
and retained row/action identities. This Android flow uses the existing
NativelyScrollView's measured visible viewport and normal native touch input.

Routine logs/captures remain outside the repository in
`/tmp/natively-text-scale-20261012/`; earlier diagnostic/test-coordination failures
are retained there and excluded from pass counts. The public Dart demo, iOS
TextButton configuration/fade code, prior evidence, `.gitignore`, ADR-0037, API
classifications and ABI remain unchanged. Flutter API verified: existing Text,
Text.rich and TextStyle inventory; baseline **Flutter 3.47.2 / Dart 3.13.2**.
No public member or intentional compatibility deviation is added. Existing Text
limitations and H4/AppBar/ADR-0036 stop conditions remain unchanged. No staging,
commit or push.

### Expanded verification log (current continuation)

Routine outputs: `/tmp/natively-text-button-production-20261011/`.
`dart-api-wire.log` (18), `projection-expanded.log` (23) plus
`lazy-removal.log` (one additional distinct case), `shared-regressions.log` (245),
`android-measurement-final.log` (19), `ios-padding.log` plus the initial focused
fitting selection (10 distinct methods), `architecture.log` (12 packages).
Successful simulator-debug and Android-debug builds are build evidence only.
At this historical checkpoint neither expanded public flow was a complete pass;
the attempts and first established failure are recorded below. The approved
repair and subsequent complete passes follow them.

The shared public entry point is
[lib/text_button_demo.dart](../../examples/counter/lib/text_button_demo.dart).
Its ordinary styled TextButton has no forced size wrapper. Five additional real
native controls exercise Row, Column, Center, finite constraints and valid scroll
content; a separate sized control protects incoming parent constraints. Native
observers independently construct configured reference controls. Input uses real
measured native viewports and actual platform touch, not direct callbacks.

The earlier failed Android flow reached styling, input, held-style/disable,
native focus and page restoration, then failed retained-control removal. A
bounded cleanup wait and deterministic lazy-removal check investigate that
failure without removing its assertions. A subsequent startup attempt crashed
before test-entry evidence; it is not a button acceptance pass/failure. iOS input
reached held updates; its first driver failed reading an offscreen AX status
label. The corrected driver reveals that measured label before AX querying and
checks the whole target against the current scroll viewport. Initial button AX
is checked by the actual XCUI snapshot; later phases inspect the retained native
role. These historical attempts remain separate from final acceptance.

The subsequent iOS identity failure occurred when the lazy ListView legitimately
recycled the offscreen action row. The comparison fixture now retains its controls
in one Column scroll item, preserving genuine native scrolling and every identity
assertion while isolating compatible updates from lazy lifetime. The deterministic
lazy-removal case still protects actual unmount cleanup. This is a public Dart
fixture correction, not a production lifecycle workaround. Android's next flow
also uses actual mouse hover and keyboard activation through platform input;
controller writes are not substituted for those events.

### Shared publication blocker established by the expanded flow

The final iOS attempt at that checkpoint uses the retained one-item Column
fixture and verifies the measured UIKit control rectangle, viewport containment
and native hit-test target
before tapping each control. It reaches all preceding styling, input, real held
update, disable-during-contact and actual cover/return assertions. After the
genuine **Remove styled** tap, materialisation throws:

`Bad state: Publication boundary geometry or properties changed before OPEN.`

The first exception is at 2026-10-11 23:28:20 +0100 in
`ios-styled-host-7.log`. The driver reports **one test, five failures, 160.958 s**;
the mounted observer reports **one test, one failure, 210.035 s**, having seen
15 of 17 required phase names. The missing removal/completion checks remain
requirements, not omitted assertions. This is a framework transaction failure,
not an offscreen-input error or an accepted native visual deviation.

The existing owner is
[NativeControlRootElement](../../packages/natively_widgets/lib/src/native_control.dart):
`prepareIncompatibleChildReplacement` admits ordinary removals when a runtime
navigation session is present; `_resolvePublicationBoundary` requires unchanged
boundary geometry/properties before OPEN. Removing the action shrinks its
retained Column parent and moves retained siblings. A disposable deterministic
check in `coupled-removal-reproduction.log` reproduces this with ordinary UIView
leaves: parent height 100 → 50, retained sibling id unchanged. Without the
session, the canonical ordinary diff succeeds; with session 33, the same
publication guard rejects it. The earlier lazy-removal test did not exercise this
runtime publication path and is not evidence that this native removal passes.

[ADR-0026](../adr/0026-coherent-native-replacement-publication.md) and
[ADR-0027](../adr/0027-native-staging-and-publication-abi.md) require coupled
geometry to join the coherent handoff. Existing no-slot publication tests cover
unchanged boundary/sibling geometry and deliberately reject an external sibling
move. Skipping this guard, freezing the demo's height, or silently narrowing all
ordinary-removal admission would bypass the accepted contract. No such change
was made at that checkpoint. The affected integration stopped for a bounded
owner decision about repairing the existing publication owner's coupled-removal
scope; no second
scheduler, native tree, layout path or ABI is proposed.

Android's earlier API 36 attempt reports **one test, one failure, 44.322 s** at
retained-control removal after successful preceding native styling/input checks.
It did not record the matching Dart exception, so an identical native cause is
not claimed. Its later attempt crashed before test entry under recorded system
startup pressure. At that checkpoint, pointer/key checks were unverified and no
further Android flow was run. The focused appearance continuation above now
proves the pre-removal pointer/key checks; complete Android removal/publication
acceptance remained open until the approved repair below.

The matching independent UIKit `.plain()` reference checks foreground, native
highlight feedback, disabled styling, metrics and style changes while held
before the removal failure. This is explicitly a reconstructed configuration,
not identification of the source/binary in the owner's original recording.
UIKit touch evidence does not establish hardware-key or pointer support.

**Historical stopping condition:** keep expanded native completion open until the coupled
removal commits coherently, cleanup/remaining phases pass, and the complete
current Android flow passes. Owner approval is needed to take on that bounded
shared publication correction; H1–H3 approvals are not being requested again.
H4's separate resource/v5, composed-host and public-semantic proposal also remains
unapproved. The accepted first-slice and prior Phase 15 evidence are preserved.

### Shared removal/publication correction verified — 2026-10-12

The owner's **Repair Coupled-Removal Publication and Finish Native Acceptance**
instruction authorises this bounded correction. Narrow clarifications in
[ADR-0026](../adr/0026-coherent-native-replacement-publication.md#owner-approved-coupled-removal-clarification-2026-10-12)
and [ADR-0027](../adr/0027-native-staging-and-publication-abi.md) were recorded
before the corresponding production changes. The ordinary-view reproduction is
now a maintained regression, not solely a disposable diagnostic.

Existing abstractions inspected: `NativeControlRootElement` admission, physical
materialisation and scoped projection; bootstrap's pending PUBLISHED proof;
the canonical differ and both hosts' Phase A validation, publication holds,
scroll child-owner mapping and cleanup. Reason a new abstraction is necessary:
none. The engine, dirty queue, layout owner, navigation owner, mutation ABI v5
and publication phases are unchanged.

The root now captures the committed retained frames and the boundary's four
layout-derived scroll fields (`contentWidth`, `contentHeight`,
`preparedScrollMin`, `preparedScrollMax`) separately from completed desired
layout. It freezes that geometry in ordinary published projection until the
existing PUBLISH handoff. Only current registered/materialised geometry within
the direct physical parent is admitted; changed retained structure, boundary
non-layout properties/events, geometry above the boundary, fabricated frames,
leased nodes and another presentation owner still fail. Virtual Column ancestry
uses the actual existing native parent; no wrapper is added.

The canonical PUBLISH diff includes removal and those retained fields. Bootstrap
stores its frozen proof only after successful submission; exact matching
PUBLISHED advances the scoped baseline. Failed submission and stale/duplicate
acknowledgements cannot advance it. The native validators retain candidate-only
STAGE and validate the final retained records before synchronous cutover.
Scroll publication now checks both the retained logical scroll host and its
existing physical `contentContainer`, as canonical insertion/removal already do.
Nonzero-candidate scroll staging/replacement is not newly admitted.

Android then exposed a distinct `PUBLICATION_PLATFORM_UNAVAILABLE` (-28) after
real hardware-key activation left the otherwise idle removed button focused.
The 43.677 s failed attempt is preserved separately from emulator startup
instability. The existing local OPEN input barrier now permits only a direct
no-slot ordinary Button with no active press to lose focus through Android's
public focusability/`clearFocus` operations. Focused editors, focused subtrees,
pressed focused buttons and replacement admission keep their rejection rules.
ADR-0027 records this narrow mapping before implementation; no focus state
machine, forced active cancellation or new terminal protocol is introduced.

Ownership analysis: Dart owns reconciliation, retained State/keys and measured
structural geometry. Natively owns the existing publication lease, projection,
validation and exact acknowledgement. UIKit/Android own view objects, physical
child attachment, input/focus and native terminal cleanup. The requirement is a
coherent native removal with its completed Dart layout. Existing owners were
sufficient; their scope/proof omitted retained geometry and the actual scroll
child owner, while Android's focus guard rejected a safe idle-button transition.

| Required proof | Final result |
|---|---|
| Ordinary-view and actual runtime publication | **208 distinct affected Dart cases PASS**: publication/open/sequence/retirement 29, bootstrap 82, materialisation/container 6, native model/diff/events 37, reconciliation/keyed/State 29 and layout/property/scroll 25. The ordinary parent independently shrinks 100 → 50 and sibling y=50 → 0 in sessionless and session-33 cases. Actual bootstrap/engine/queue integration verifies no early frame escape, failed-submit retry, exact/stale/duplicate proof, retained Element/State, removed callback rejection and continuing sibling input. |
| Android native publication | **10 affected host methods PASS**, 4.702 s, including retained parent/sibling frames, rejection of outside node 999, existing terminal/retirement cases, real scroll content owner, idle focused removal and rejection without altering a pressed button or focused editor. |
| UIKit native publication | **Four distinct affected host methods PASS**, including ordinary coupled frames, outside-scope rejection, existing terminal behaviour and scene-attached scroll content-owner removal. A local test-dispatcher retirement correction avoids releasing another test's shared dispatcher; it changes no production terminal lifecycle. |
| Complete Android public runtime | **One test, zero failures, 26.685 s**: `styledTextButtonPublicDemo` on API 36, `Natively_Phase15E_Pixel9Pro_API36_Control_20261011`, Google arm64 ps16k image revision 7, automatic ANGLE/Vulkan SwiftShader renderer. Test-entry is recorded. All styling/input/hover/hardware-key/cover-return/removal/finish assertions pass. |
| Complete iOS public runtime | **One paired flow, zero failures** on iPhone 17 Pro / iOS 26.0: mounted inspector `testStyledTextButtonPublicMountedInspection` **130.899 s**; genuine-input driver `testNativelyStyledTextButtonPublicFlow` **103.638 s**. All 17 required phases include actual Remove and Finish input. |

Both full flows independently check parent/content shrinkage and the remaining
Finish button's shift by the removed measured height, preserve compatible scroll,
parent, sibling and control objects/IDs, reject removed event/listener/controller
activation, and accept final continuing input. The automatically sized controls,
demo selectors/keys and navigation session remain unchanged.

Three iOS observer corrections distinguish observation failures from production:
freeze the old geometry only while the actual old object remains attached;
serialise driver-observation coordinates to millionth-point precision while raw
UIKit geometry/hit-test assertions remain intact; and keep the inspector's app
alive for the existing 10-second harness grace after complete so the driver can
reveal/read the final AX label. Failed observation/teardown attempts remain
failures; no assertion, readiness barrier or acceptance deadline was weakened.

Android's earlier unhealthy system-app/ADB control was restored with one normal
reboot, without wiping data or changing its image/renderer. Before Counter ran,
boot completion and Settings/ADB responsiveness were confirmed; host resources
were 67 GiB free disk and 48% free memory. The later -28 defect occurred after
genuine test entry on that responsive control. Historical API 37 ANR is separate.

Final relevant release builds pass: Android APK **21.7 MB**, Gradle **16.9 s**;
iOS unsigned device Runner.app **8.4 MB**, Xcode **36.5 s**. Builds do not substitute
for the native runtime passes. Affected Dart analysis, formatting, architecture,
hygiene, local documentation links/anchors, whitespace and preservation checks
pass. Unchanged pinned **Flutter 3.47.2 / Dart 3.13.2** oracle results are reused;
Flutter does not specify this private publication protocol. Native plain
appearance and natural metrics remain intentional platform mappings.

Final logs are `/tmp/natively-coupled-removal-verified-{android-flow,ios-inspector,ios-driver,android-release,ios-release}.log`;
affected suite/native/check outputs use the same `/tmp/natively-coupled-removal-`
prefix. No new repository evidence directory, checksum ledger or source snapshot
collection was created. Historical accepted evidence remains intact; HEAD,
index and the `.gitignore` hash are unchanged, and `example/navigation/` is not
traversed or changed. No staging, commit or push.

The final preservation check identified a concurrent public-demo edit at
10:22:10 +0100: removal of the trailing `SizedBox(height: 300)` after Finish styled
and cleanup of one whitespace-only line. Reconstructing the earlier source read
reproduces the recorded pre-edit hash and proves those are the only differences.
This repair did not edit or restore the demo. Its current source was used by both
final native flows and release builds; selectors, keys, automatically sized
controls and every acceptance assertion remain intact. The concurrent change is
preserved and reported separately from this repair.

**Stopping boundary:** shared removal/publication correction verified. Whole
TextButton production readiness is not claimed: H4 resource/v5/composed content
and hit/role/render choices remain unapproved; UIKit pointer/hardware-key coverage
remains unverified; AppBar remains BLOCKED; ADR-0036 remains Proposed/BLOCKED.
No further implementation or example refactor is begun.

### Historical independent release and final checks

The managed-runtime public entry point builds successfully for **iOS device
release without signing** (`ios-release.log`, Runner.app 8.4 MB) and **Android
release** (`android-release.log`, APK 21.6 MB). These are build outcomes, not
native acceptance or a claim of deployable signed iOS distribution. The iOS
application contains no RunnerTests/Control test bundle; the Android release
contains no acceptance-test classes. The revised Android input-test source
compiles successfully in 4 s without rerunning its blocked flow. The two affected
Dart counterpart test files analyse without issues and format with zero changes.
Final documentation verification checks nine authored documents and 178 local
links/anchors with zero failures; whitespace checks pass. HEAD is unchanged, the
index is empty and the excluded `.gitignore` hash is preserved. These results
are recorded alongside the routine logs.

### Corresponding Natively checks for the 23-case Flutter reference

The reference's 23 passes are not 23 Natively passes. The following grouping
accounts for every reference case, including the four enabled combinations and
five layout cases. Independent native fitting supplies natural metrics; Flutter
supplies the shared resolution/constraint expectations.

| Flutter reference cases | Corresponding Natively outcome / boundary |
|---|---|
| 1: constructors, icon-null and defaults | Public API tests pass for the admitted constructor and null-icon text branch. Clip/role options and non-null icons remain H4 proposals. |
| 2–5: four enabled combinations | Public OR-semantics and event-dispatch tests pass. Real native callback/hold combinations pass in both complete expanded runtime flows. |
| 6: cancellation, callback replacement and disable during contact | Deterministic dispatch/current-callback checks and actual platform cancellation/contact checks pass in both complete expanded runtime flows. |
| 7: state style values, merge/copy and clearing | Public state-resolution checks pass. Three additional counterpart cases pass in `oracle-counterparts-final.log`, including independently specified values for all eleven admitted styleFrom inputs. |
| 8: complete 29-input styleFrom mapping | Eleven inputs are implemented/tested. The other eighteen are classified in API fidelity as pending H4 approval or not admitted; this complete-surface reference case is not a Natively conformance pass. |
| 9: widget/component/default and resolved-null fallback | Projection/theme resolution passes, including a new const application-theme update/clearing counterpart. Native defaults intentionally retain platform typography/colour rather than Flutter Material defaults. |
| 10: resolved typography, foreground and explicit child precedence | Projection/style precedence and clearing cases pass. Native colour/metric checks remain separately required. |
| 11: explicit disabled foreground | Independent UIKit fitting/configuration, Android measurement and both expanded mounted disabled checks pass. |
| 12–16: five unsized layouts | Row, Column, Center, finite-parent and valid unbounded-scroll structural cases pass with injected independent measurements. Both complete public flows verify all five through actual native fitting. |
| 17: label, font and scale metrics | Projection/cache invalidation and independent native fitting pass. Unchanged first-slice evidence is retained; both expanded flows verify styled live font/scale metrics. |
| 18: fixed/min/max sizes followed by parent bounds | New exact counterpart passes: 120×44 fixed/min, 110×40 max yields 110×40, then a 70×20 parent yields 70×20, preserving native id. Expected sizes come from the pinned oracle fixture. |
| 19: once-only directional padding and alignment | Projection/typed-request tests and independent UIKit/Android padding fitting pass. Final frame allocation and nine content alignments retain the accepted Dart/native ownership split. |
| 20: visual versus padded interaction bounds | New hit-routing ownership is unapproved H4 work; no equivalent Natively pass is claimed. |
| 21: hover/focus and caller-owned controller replacement | Deterministic event/controller ownership checks pass. Android's expanded flow uses actual mouse/key input; UIKit touch evidence does not establish pointer or hardware-key coverage. Native focus eligibility remains authoritative. |
| 22: keyed wrapper State and const inherited consumers | Scoped projection/reconciliation tests pass, including const theme/media consumers and unrelated dependency isolation. |
| 23: non-null icon and clip/semantic flags | Dependent H4 contracts remain unapproved. The tested null-icon branch does not admit non-null icon resources, clipping or semantic-role suppression. |

The additional three counterparts are distinct from the earlier 18 public/wire
and 24 projection cases. Their affected analysis reports no issues and formatting
reports no changes. No completed platform programme was rerun for these additions.

### Executed expanded Flutter reference

Flutter API verified: rechecked default and icon constructors, ButtonStyleButton's
state/constraint/style resolution and TextButton.styleFrom against the earlier
complete inventory. The expanded
[fixture template](../../tool/flutter_button_oracle/text_button_complete_test.dart.template)
executes all four press/long-press combinations, exclusivity/cancellation/current
callback/disable cleanup; all **29 styleFrom inputs** mapped to all **25 ButtonStyle
fields**; widget/component/default and resolved-null fallback; foreground versus
style/child typography; clearing/merge; unsized Row/Column/Center/finite/unbounded
scroll; label/font/scale updates; style-versus-parent sizing, once-only RTL padding
and visual-versus-hit bounds; genuine Flutter mouse/focus/controller lifecycle;
keyed wrapper State/const inherited consumers; icon mounting and clip/semantic flags.
This is representative executed behaviour, not a claim that all rendering branches
or a Natively implementation have passed.

Flutter baseline: **3.47.2 / Dart 3.13.2**, executable
`/tmp/natively-phase15-flutter-oracle/bin/flutter`, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The existing disposable project is
`/tmp/natively-text-button-public-oracle`; copy the new template into its `test/`
directory. Final command from that project:

```sh
/tmp/natively-phase15-flutter-oracle/bin/flutter test --reporter expanded test/text_button_complete_test.dart
```

Actual result: **23 distinct cases, zero failures**. No old minimal-oracle or
native acceptance programme was rerun. Fixture corrections were made against the
pin: `.icon` has no isSemanticButton argument; foreground-only styleFrom resolves
disabled colour to null; derived overlay alpha uses 8-bit rounding; theme clearing
must be observed after its transition settles. These were reference-fixture errors,
not Natively failures or modified expectations to match Natively. Routine version/
execution logs stay outside the repository at
`/tmp/natively-text-button-production-20261011/`.

Final fixture analysis reports **no issues**; formatting reports no changes. A
protected-listener query was exposed through the test controller subclass and
the affected hover/focus/controller case passed again (not a 24th distinct case).
Whitespace and all **109 local documentation links/anchors** across the five
authored files pass. The index remains empty and the protected `.gitignore` hash
matches the starting state. No platform programme was rerun for these checks.

Intentional deviations: the previously accepted native appearance/natural metrics
remain for the working subset. Any **new** style/hit-region/content deviation in H
is proposed only; missing ordinary interaction is not relabelled a visual deviation.

The located Control sources (`tool/ios_navigation_control/AppDelegate.swift` and
the existing local single-AppBar probe) use legacy `UIButton(type: .system)` with
setTitle, without UIButton.Configuration or a configurationUpdateHandler. Natively
uses `.plain()` configuration and a font-only title transformer. This proves the
located configurations differ; it does **not** identify which source/binary appears
in `Screen Recording 2026-10-11 at 20.46.47.mov`, or prove the reported discrepancy
fixed. The expanded iOS observer now constructs a matching independent `.plain()`
reference and checks intermediate foreground/highlight, disabled and held-update
behaviour. Those assertions precede the recorded removal failure; they do not
turn the incomplete whole flow into a pass or identify the original binary.

The earlier reference-only continuation changed only the template and records.
The separately approved H1–H3 continuation above changes production/test/demo/native
code and styled measurement v4; it leaves the historical first-slice evidence intact. Original evidence/accepted checksum artifacts are untouched; their
authored-source hashes describe the historical first-slice snapshot, not these
later documentation additions. ADR-0036 and AppBar remain separately blocked.

## Completed first-slice evidence (preserved)

**Status: COMPLETE for the owner-approved experimental direct-plain-Text slice.**
[ADR-0037](../adr/0037-button-content-projection-and-native-fitting.md) decisions
A–F were explicitly accepted on 2026-10-11, with separate implementation approval.
The same day's continuation authorised the narrow UIKit preferred-fit/outer-frame
amendment and foreground correction. G1–G7 now pass; approval and evidence are
recorded separately in the [ledger](stage_2_text_button_evidence/checks/test-and-gate-ledger.json).
This completes neither the button family nor AppBar, Stage 2 or Phase 15.

## Baseline and preservation

Branch `phase/15-theme-adaptive-design`; unchanged HEAD
`f4b632bbb8a37bf8331cd4c0690ff579116c078f`; index remains empty. The pre-existing
`.gitignore` change is untouched. Nothing under `example/navigation/`, including
ignored files, was modified, staged, restored or deleted. No Git checkpoint,
dependency upgrade or SDK-floor change occurred. ADR-0036 remains Proposed/BLOCKED;
AppBar remains separately BLOCKED.

The older `phase_15e_evidence/android/completion-attempt/emulator-clean-auto.log`
gained 13 shutdown/warning lines concurrently. Its original accepted bytes remain
an exact prefix; the append is preserved, excluded from this task's authored
manifest and reported in [preservation](stage_2_text_button_evidence/checks/preservation.json).
The emulator was unavailable at the post-acceptance metadata capture; that later
state is separated from the responsive control and completed passing API 36 flow.
No completed Phase 15A–15E acceptance programme was rerun.

## Existing owners and implemented mapping

Existing abstractions inspected:

| Existing owner | Bounded change |
|---|---|
| `IntrinsicMeasurementService`, `MeasurementCache`, intrinsic layout adapter | Typed configured-button request/context/result; text and button keys share the existing bounded LRU. Bounds and native resource identity participate; state/brightness/foreground do not affect this profile's verified metric key. Failed batches insert none of their misses; hits perform no fitting or context query. Dart constrains validated native information in both axes. |
| `FfiMeasurementService`, codec, transport/bindings, native measurement hosts | Approved NATM/NATR v3 context/fit operations and optional capability 3; strict framing, capacity, enum, bounds, UTF-8, context and result checks. Legacy text v1/v2 remains separately dispatched. Missing/wrong capability leaves ordinary Text/generic Button usable and explicitly rejects TextButton. |
| `Element`, `NativeControlElement`, `Text`, `NativeControlRootElement` | Immediate parent selects a private projected role holding the actual Text Widget. Normal keyed lifecycle/dependencies persist; no label ID, LayoutNode or frame is created. Opt-in child-first/completion/readiness hooks preserve default control ordering. Full and incremental materialisation reject unresolved configuration; validated comparison state survives failure and existing retry commits once. |
| `bootstrap` / `NativelySession`, existing native environment callbacks | Negotiate/seed context before first mount. Refresh before media equality; equal NATE with new context reaches active configured controls, equal media/context coalesces. Errors report through the existing zone and block stale publication until normal recovery. Retiring leases remain frozen. Reload refreshes with retained identity; restart resets/reseeds. No per-layout polling or second environment channel. |
| Existing iOS/Android Phase A validation, factories, property updates and cleanup | Validate the final merged sets/clears and prepare detached resource configuration before live application. Adopt prepared controls or update retained objects; exclude configured buttons from generic pooling. Native internal title/input/appearance remains authoritative. Cleanup clears handlers/events/references. Predictable Phase A failure leaves live state unchanged; arbitrary Phase B rollback is not promised. |
| Existing engine / dirty queue / model / differ | Reused unchanged. Rebuild → Layout → Materialise → Commit remains one canonical transaction; no additional scheduler, commit or layout owner. |

Reason a new abstraction is necessary: the private projected Text role represents
logical lifecycle without a physical label; the private intrinsic button node and
typed request represent whole-control fitting, which text shaping cannot provide.
Local native descriptors carry complete profile configuration for detached fitting
and Phase A preparation. All extend existing owners rather than adding services,
registries or queues. The sole new public widget is the explicitly approved TextButton.

Ownership analysis:

- Dart owns immutable configuration, Element/State/keys, inherited dependencies,
  structural constraints and the final outer rectangle.
- Natively owns validated projection, the shared cache/wire, context ingress and
  the existing transaction/materialisation boundaries.
- Native platform owns internal title arrangement, resources, view objects,
  gestures, native feedback, focus eligibility and accessibility.
- Platform requirement being satisfied: one real native button owns its title and
  interaction; detached fitting describes that same configuration.
- Why existing ownership was insufficient: generic Button has no intrinsic fit;
  ordinary Text creates a separate label; media equality previously omitted native
  measurement-resource changes. No ownership transfer is needed.

## UIKit G4 and G5 resolution

The original restrictive-query failures remain failed in the
[historical evidence](stage_2_text_button_evidence/README.md#historical-failures).
Active required self constraints proved the fixture, not UIButton's query semantics.
The bounded comparison also passed the actual requested target with required
priorities: configured UIButton still returned its natural preferred size.

At 14 points the independent `Continue` control returns
82.33333333333333 × 31; at 28 points, 134 × 47.666666666666664.
The approved amendment obtains synchronous detached native preferred information
without self constraints, validates it, and uses Dart's existing
`BoxConstraints.constrain` before the ordinary frame mutation. All four request
bounds remain in the unchanged v3 schema/key. Independent controls verify actual
natural, 180 × 60, 20 × 12 and 24 × 16 allocated bounds, title viewport/truncation,
accessibility label and hit bounds. Restrictive allocations can have zero-width
title viewports; they promise neither readability nor an adequate touch target.
There is no native clamp, guessed padding, title-frame assignment, wrapper,
transform, second pass or post-commit repair.

The foreground failure had two concrete causes: initial configuration did not
contain the enabled base override, and the fixture observed it before UIKit's
scheduled state update. Complete synchronous initial input now includes enabled
foreground. Retained changes use `setNeedsUpdateConfiguration` and UIKit's actual
`configurationUpdateHandler`; a font-only transformer preserves native attributes.
Independent controls distinguish configured base input from resolved title colour:
highlighted red keeps native alpha, disabled appearance drops the override, and
clearing restores native tint. No direct `updateConfiguration`/manual handler call,
polling, hard-coded disabled colour or replacement press feedback is used.

UIKit uses plain configured UIButton; Android uses the installed locally themed
`Theme.Material3.DayNight.NoActionBar` / borderless Material TextButton profile,
without retheming the Activity. Android detached MeasureSpec fitting and retained
public setters match independent controls, including native minima/insets, actual
density conversion, once-only scale, resource/state appearance and background
identity. API 24–27 keeps the accepted normal/bold numeric-weight fallback;
API 28+ supports numeric weights. Native contrast is retained; synthetic contrast
alone does not manufacture a palette. UIKit's plain controls in this fixture are
not focus-eligible; Android's attached Activity proves genuine focus. Neither is
an admitted public FocusNode API.

## Gate results and distinct counts

| Gate | Result | Exact proof layer |
|---|---|---|
| G1 projected lifecycle | PASS | 12 widget adapter cases include actual Text identity/key replacement, State, const dependencies, teardown, unsupported mount/update and corrected retry; unchanged standalone Text/generic controls are covered by nine affected regressions. |
| G2 ordering/failure/one commit | PASS | Same adapter cases run the actual engine/dirty queue with independently recorded service values and physical snapshots: one button/no label; metric versus property work; no failed fit/publication commit; corrected retry exactly once. Engine/queue production code is unchanged. |
| G3 wire/capability/cache | PASS | Six new golden/validation cases, five shared-cache cases, one new FFI mapping case; six legacy wire, three legacy service and 22 legacy cache/intrinsic cases. Independent bytes and failed-batch atomicity are preserved. Both native hosts/builds exercise v3 while retaining text dispatch. |
| G4 native fit/preparation | PASS | Eight new UIKit fitting/wire/appearance methods plus iOS host admission; six new Android measurement methods plus Android host admission. Independent control configurations, restrictive actual allocation, point/pixel scaling, validation/purity, final set/clear preparation and no-live-change failures; public flows independently compare actual outer geometry. |
| G5 retained appearance/invariance | PASS | Same focused native selections plus shared runtime flows: enabled/disabled/highlighted/native focus eligibility, local light/dark/native contrast, explicit foreground/clear, native resources/insets/minima, accessibility and retained identity. Synthetic contrast fallback and UIKit focus eligibility remain explicit. |
| G6 context/recovery/lifecycle | PASS | Four focused bootstrap cases and one host context-ingress method per platform exercise actual native delivery, same-packet changes/coalescing, failure/report/no stale commit, equal-media recovery, retiring roots, reload and restart; legacy capability control retained. |
| G7 public/native admission | PASS | Two public Dart cases (11 compile fixtures), one pinned Flutter oracle, one shared public flow per platform. iOS pairs one hosted observer with one XCUI driver; Android is one instrumentation method, not a native-only substitute. |

Distinct passing totals: **70 Dart cases** (30 new + 40 affected legacy),
**18 iOS native unit methods** (10 new + eight legacy), **20 Android native unit
methods** (eight new + 12 legacy), **one Flutter oracle**, and **one public flow
per platform**. The iOS public flow has two cooperating test methods; Android
passes one test, zero failures, **12.694 seconds** on API 36. Repeated corrections
and the three shared service regressions are counted once, not added together.
These are affected selections, not a whole-repository or all-version test claim.

The public demo is [text_button_demo.dart](../../examples/counter/lib/text_button_demo.dart),
launched as the actual runtime entry point with current `natively run --target` /
accepted build tooling. Both flows use measured uncovered native touch input.
They cover all 16 shared phases, old callback once/current callback twice,
disable/re-enable, title/font/red/clear, local scale 1.5 and Theme brightness,
native page coverage/return/removal and cleanup. Native button ID 7 and compatible
parent/sibling objects remain stable. iOS retains 16 native observations and 15
input screenshots; Android retains 12 native observations with all phase/input
assertions. Local scale is genuine public MediaQuery configuration, not a claim
that device accessibility settings were changed. Larger-system scale mapping is
reused from accepted Phase 15A; no OS setting changed for this task.

## Public API closure and limitations

Flutter API verified: complete pinned TextButton default/icon constructors,
inherited public properties/helpers and all 29 `styleFrom` arguments, with the
prior complete family/Text inventories retained. See the
[completion audit](../API_FIDELITY.md#experimental-textbutton-completion--2026-10-11).
Flutter baseline: Flutter **3.47.2 / Dart 3.13.2**, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`.

```dart
const TextButton({Key? key, required VoidCallback? onPressed, required Widget child});
// Inherited Widget? child is preserved.
// bool get enabled => onPressed != null;
```

Only direct concrete single-line plain Text is admitted, with existing size,
weight/style/family, explicit enabled foreground, direction/alignment and semantics.
CR/LF/other line separators, Text.rich/subclasses, wrappers, icons and arbitrary
subtrees fail before publication. The projected Text has Element/key/dependency
identity but no separate physical label identity. Native style/minima/truncation,
14-point/system defaults and enabled-only foreground are intentional deviations
from Flutter Material. No `enabled` parameter, style facade, external state
controller, long-press/hover/focus API or icon constructor is admitted.

Rich text, native icon/label, stateful terminal projection and arbitrary content
remain separate later admission boundaries. No competing native-specific button
family, CupertinoButton, generic Button retirement, AppBar or animation path was
introduced. Mutation v5, root NATE v3/192 bytes and route v2/176 bytes remain;
measurement NATM/NATR v3 is the explicit approved ABI extension.

## Final checks and stopping boundary

[Evidence index](stage_2_text_button_evidence/README.md), exact
[manifest](stage_2_text_button_evidence/changed_files.json) and
[checksums](stage_2_text_button_evidence/SHA256SUMS) retain passing and failing runs.
Pinned formatting checks 28 changed Dart files (zero changes); affected analysis
reports no issues; architecture checks all 12 packages and hygiene all six suites
with zero violations. Documentation paths/anchors, authored whitespace, Git
whitespace and preserved baseline hashes are checked separately.

No further architectural/public decision is required for this verified subset.
Any new content strategy, profile, focus/interaction API, ABI change or owner
requires its own approval and finite evidence. Stop after this experimental first
TextButton slice; no staging, commit, push or next variant is authorised.
