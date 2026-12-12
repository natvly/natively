# Remaining contracts: bounded investigation and implementation decision

7 November 2026. **H/B/T/K and H-responsive implementation approved.**
After the investigation-only decision, the owner explicitly approved these concrete
contracts, including T's read-only native text view and the responsive header.
The evidence below predates implementation and does not establish Chat acceptance.
Integrated validation remains required; later changes beyond these contracts need
a separate decision.

## Fresh evidence and its limits

- UIKit comparison: `native/ContractsProbe.swift`, test driver
  `native/ContractsUITests.swift`. Existing approved iOS 27 simulator
  `394B2939-328F-412D-9199-74C45E9164E6`; independent bundle
  `dev.natively.chat.contractsprobe`. `/tmp/chat-native-contracts-final.xcresult`
  passes one 14.824-second UI test: native back/count plus passive contact, native
  back tap, larger type, 280 width, RTL and clearing. Five exported captures in
  `evidence/remaining/native-contracts/ios/final-captures/` were inspected.
- Android comparison: `native/ContractsActivity.java` and original nine-patch
  fixture generator `native/MakeStretchFixture.swift`. Existing approved
  emulator-5554, density 3; independent bundle with the same probe identifier.
  Native TextView supplies 24 paragraph results and compiled NinePatchDrawable
  supplies three sizes. Build passed; actual app JSON/PNGs are under
  `evidence/remaining/native-contracts/android/`. This is not a Chat feature test.
- Pinned Flutter oracle: **3.47.2, d3b14c876900e553bc736ca19295fc09e3853e8e**,
  existing `/Users/binemmanuel/Projects/flutter-3.47.2-oracle`. The unrelated newer
  development SDK was not used as the compatibility oracle. One stretch-boundary
  test passes; source is `native/stretch_oracle_test.dart.txt`, output is
  `evidence/remaining/native-contracts/flutter-stretch.log` and two PNGs.
- Runtime scheduling: `test/unit/chat_environment_scheduling_probe_test.dart`
  passes against the existing engine and RuntimeSession. Nested observations do
  not commit reentrantly; the existing frame service consumes the latest value,
  invalidates the stale deferred callback, and accepts reversing observations.
  This model regression does **not** establish end-to-end keyboard latency.

The first scene-less UIKit probe failed the iOS 27 scene-lifecycle requirement;
the disposable host was corrected. A subsequent UI run failed a broad RTL back
selector; the final driver uses the named native back control before RTL.
Neither failed attempt is counted as a completed pass. Early header captures with
a shared background are superseded by final captures, which reuse Natively's
existing disabled passive item and `hidesSharedBackground` behavior.

## H: supplementary contact and native back title

**Exact proposed API:** optional `IOSAppBarStyle.leadingSupplementsBackButton`
and `IOSAppBarStyle.backButtonTitle`, as illustrated in REMAINING_DECISIONS.md.
Both are Natively's iOS-specific style extensions. No change to centerTitle,
ordinary bar sizing, native back/menu actions or gesture ownership.

**Representation:** nullable `iosLeadingSupplementsBackButton` bool on the current
AppBar and nullable `iosBackButtonTitle` string on the predecessor AppBar, through
existing native node properties/validation. Gate the additional properties with
the existing AppBar-content capability, incremented from 1 to 2; old hosts reject
the opt-in clearly. Null removes the property and restores native defaults.
Android deliberately ignores these iOS-only members; this is documented/tested.
No new mutation opcode, native view kind, route coordinator or structural host.

**Ownership/mapping:** existing AppBar/subtree owners configure the current and
predecessor UINavigationItem. UIKit owns back navigation, placement, overflow and
bar geometry. Reuse `leftItemsSupplementBackButton`, `backButtonTitle`, existing
NativelySubtreeSlot and its actual-bounds callback. Amend ADR-0041/0045 and their
capability/property tables before implementation, after approval.

**Observed:** at 440 logical width, native back/count and passive contact coexist.
The contact is x=113.33, y=64, 180×40; the native bar is y=62, 440×54. Back tapping
returns to the predecessor. Clearing removes the contact and predecessor count.
The final capture has no glass background around the passive contact.

**Important unaccepted fitting boundary:** this fixed-width probe is not a
responsive Chat implementation. At 1.6× its two label line heights total 53.4625,
but UIKit allocates 44 high. The probe does not clip its own view, so some text
paints outside that allocation; NativelySubtreeSlot does clip. At 280 width UIKit
detaches the fixed 180-wide item into overflow (`attached:false`). The narrow RTL
capture therefore cannot establish retained visible RTL contact placement.
Neither forced height nor accepting hidden status/overflow is approved as a fix.

The follow-up repeats this with the **verbatim existing NativelySubtreeSlot class**
in an independent UIKit host, not an invented substitute. The extracted source is
`native/ExistingSubtreeSlot.swift.txt`; only the native-value type is stubbed for
its double-valued property lookup. `--existing-slot` reuses its real clipping,
intrinsic sizing, sizeThatFits and bounds callbacks. The UI run passes its driver
in `/tmp/chat-native-contracts-existing-slot.xcresult`; JSON/captures/log are in
`ios/existing-slot/`. That is evidence of the undesirable result, not acceptance.
The slot allocates 180×44 for the 53.4625-high contact and detaches at 280 width.

A final bounded native constraint probe (`testNativeHeaderFitting`,
`/tmp/chat-native-header-bounded.xcresult`) reduces preferred width to 120,
uses low horizontal compression resistance and requests the measured 53.4625
height on the native slot. It leaves the navigation bar's height unchanged.
The item remains attached at 280 width; **the slot remains 120×44 and clips the
status**. Both resulting captures were inspected. These disposable constraints
are not proposed production code. Thus width can be corrected in example fitting;
the observed two-line height is a separate boundary. This does not establish that
every possible UIKit header design has the same limit.

**Acceptance:** working native back/count/menu/gesture; retained updates/clearing;
contact genuinely beside back in both directions; no hidden/clipped status or
reduced accessibility scale at accepted widths/text sizes. The simple mapping is
established. Responsive allocation is still an implementation gate: first test
the existing bounded subtree's actual fitting callbacks, rather than import this
fixed-width probe. If ordinary native allocation cannot meet it, present a bounded
native-header presentation proposal; do not silently force bar height or change
the reference layout. Approval of H's two members alone is not acceptance of the
large/narrow result.

**Additional concrete presentation decision, H-responsive:** keep the reference's
supplementary contact beside back at ordinary sizes. When its complete native
content cannot fit the bar allocation, move the full avatar/name/status together
to an expanding leading row immediately below the native bar, using the existing
Scaffold body/Column/contact widgets. Back and call/menu remain native bar controls;
the expanded row participates in ordinary layout and reserves viewport space.
Do not reduce text scale, clip the status, enlarge the native bar or change
keyboard/scroll owners. This is an explicit example presentation choice requiring
the owner's decision, not a new framework API or a claim of reference parity at
accessibility extremes. Before admission the layout must select based on measured
available fitting, not a guessed font width or a hard-coded keyboard dimension.
If that fitting information cannot be delivered through the existing subtree
owner, present that exact additional boundary before implementing it. H's two
native properties can be approved independently of this responsive choice.

Public mappings: [supplementary items](https://developer.apple.com/documentation/uikit/uinavigationitem/leftitemssupplementbackbutton),
[predecessor back title](https://developer.apple.com/documentation/uikit/uinavigationitem/backbuttontitle).

## B: native stretch decoration, not an Image-widget change

**Exact proposed API:** add pinned Flutter `DecorationImage.centerSlice: Rect?`,
default null. Existing null behavior stays unchanged. Initial admission is bounded
to an asset image, positive interior source rect, `fit:null` or `BoxFit.fill`, and
`repeat:noRepeat`. Null fit with centerSlice means fill, as in pinned Flutter.
Other combinations fail explicitly rather than silently stretching incorrectly.
The existing provider's scale maps pixels to logical image dimensions.

**Representation:** optional four-double source rectangle in the existing
decoration-image payload, with native validation/capability admission. It is in
source-image logical coordinates, not destination coordinates. No extra native
view, path drawing, dependency or measurement algorithm. Clearing restores the
ordinary decoration image. Native source size/scale determine cap insets once.
Amend the existing decoration admission in ADR-0015 and the relevant property
tables; do not alter the concurrent Image work.

**Observed independent mappings:** UIKit resizable UIImage with capInsets 10
preserves source caps for a 26×26 logical image rendered at 96×40 and 240×90,
at native source scales 1/2/3. Android's compiled NinePatchDrawable renders the
same fixture at density 3; independent sampled pixels retain red top-left, blue
bottom-left and green center. These diagnostic colors are not Chat artwork.

**Tight destination boundary:** pinned Flutter asserts at 16×16 because the fixed
caps total 20 on each axis; native APIs still render. Therefore do not blindly
delegate that invalid combination and claim Flutter equivalence. Proposed bounded
contract rejects a centerSlice destination smaller than the fixed cap sums, in all
build modes, with a clear unsupported-combination error. Parent constraints are
never overridden and no minimum magic size is substituted. This restriction is an
explicit admission limit; independent native compression is not Flutter parity.
Acceptance must include this failure, valid tight constraints, fractional scale,
loading/update/clearing and both platforms at several densities.

**Complete pinned DecorationImage constructor audit (13 parameters):**

| Parameter | Classification for this proposal |
| --- | --- |
| image | Admitted existing managed asset path; provider limitations remain documented. |
| onError | Deferred to image-loading/error callback surface; not silently accepted. |
| colorFilter | Deferred to native image color-filter admission. |
| fit | Existing admission retained; with centerSlice initially only null/fill admitted. |
| alignment | Existing concrete Alignment admission retained; directional AlignmentGeometry deferred. |
| centerSlice | Proposed admission above; currently absent. |
| repeat | Existing admission retained; centerSlice requires noRepeat. |
| matchTextDirection | Existing explicit rejection retained; native mirroring admission deferred. |
| scale | Deferred decoration-level scale; existing ImageProvider scale remains usable. |
| opacity | Existing admission retained. |
| filterQuality | Deferred native sampling-quality mapping. |
| invertColors | Deferred native color inversion mapping. |
| isAntiAlias | Deferred native image-edge mapping. |

Readonly properties follow the same classifications; equality/hash must include the
new rect. The reference uses no unsupported filter/repetition. Use original local
light/dark incoming/outgoing artwork with explicit left/right variants for RTL
(eight assets), selected in the example. This avoids quietly admitting image
mirroring or making a Flutter-looking no-op. Content padding reserves the actual
tail region. No wallpaper asset is regenerated or altered.

## T: native paragraph metrics and trailing composition

**Exact proposed public API:** the Natively extension `TextWithTrailing` in
REMAINING_DECISIONS.md: required existing `Text text`, required passive
`Widget trailing`, optional nonnegative finite `double gap` default **0** (Chat
explicitly supplies 6), plus key. No Flutter WidgetSpan compatibility claim.
The existing Text API/defaults remain unchanged. The extension initially admits
untruncated plain Text; rich spans/truncation need explicit later native fixtures.

**Ownership and internal contract:** existing intrinsic measurement owns shaping;
Dart owns only constrained allocation/positions. Add optional native final-line
metrics to the existing cached measurement result: paragraph size, first baseline,
last-line occupied interval/top/bottom/baseline and resolved direction. Include the
request's typography, scale, width, alignment, direction and native metric identity
in its existing cache key. Never key by string/length alone. The new layout owner
can use that native occupied interval to place metadata at ambient trailing edge,
or on the next line if it cannot fit. Last-line direction and bubble placement are
separate. A trailing newline is a real empty final line, not the preceding glyph line.

The composed body reuses the existing SelectableText native owner with
enableInteractiveSelection:false: passive, read-only UITextView on iOS and
TextView on Android. It carries the supplied plain Text's data/style/alignment,
direction and semantics label. A private dedicated body widget adds the optional
paragraph query to that existing owner; it does not change SelectableText's public
API or ordinary measurement. No new native view kind, text editor, mutation or
selection event is needed. The body remains that same native type throughout
updates, even when the footer wraps. Ordinary Text remains UILabel on iOS.
This opt-in display mapping is an explicit part of T's requested contract.

The current generic LayoutNode does not expose a baseline, and Flex explicitly
rejects baseline alignment. A generic trailing widget therefore needs a **bounded
internal baseline query**, not a guessed TextStyle ascent: Text returns its retained
native MeasurementResult.baseline, transparent proxies translate it by child offset,
and Row reports the first baseline-bearing child with its actual cross offset.
No-baseline trailing content bottom-aligns to the native final-line box. This query
does not admit CrossAxisAlignment.baseline or the complete Flutter RenderBox API.
This is part of T's requested layout-contract amendment, not already-approved work.

**Exact candidate wire representation for decision:** retain the existing measure
function/16-byte NATM/NATR envelope. Allocate next free measurement version **24**
(current inventory ends at 23), record kind **5**, flags 0. Request: u32 record
length, u16 kind, u16 flags, u32 embedded existing v2 text-record byte length,
the unchanged canonical v2 text-record bytes (without its batch envelope), i32
text alignment (−1 natural, 0 left, 1 right, 2 center), i32 direction (0 RTL, 1 LTR,
matching existing native node encoding).
Response: u32 length, u16 kind, u16 flags, i32 status; success then f64 width,
height, firstBaseline, finalLeft, finalRight, finalTop, finalBottom, finalBaseline,
i32 resolvedDirection (−1/+1), u32 reserved zero. Success length 84, error length
12. All numbers finite, dimensions/intervals valid; UTF-8/span/length validation
continues through the v2 decoder. Optional capability
`natively_{ios,android}_paragraph_metrics_version()` returns 1; absent/0 rejects
only TextWithTrailing before request. Ordinary v1/v2 text remains unchanged.
Recheck the unallocated number before implementation because concurrent work must
not be overwritten. Amend ADR-0012, layout/native-model and FFI specifications
before code, after explicit approval. No additional transport path or renderer.

**Focused findings:** standalone TextKit line fragments exist, but are not a safe
drop-in for current UILabel geometry. At 1.6× Arabic, boundingRect height=30.55
and UILabel fit=30.667, while a bare NSLayoutManager reports 31.8. Mixed text at
120 width similarly reports 61.1 versus 62.35. Copying those metrics silently
would change fitting/baselines. The refined probe's native display-only UITextView
configured with zero container inset/padding reports used heights matching current
UILabel/boundingRect across these 24 cases; its **own** layout manager is the
candidate native metric owner. Bare CoreText also differs in rounding/line breaks
and is not admitted as a replacement. Merely setting usesFontLeading does not
remove the fallback-font difference.

The subsequent paint comparison rejects measurement-only substitution: in 11 of
24 cases the top-aligned label and native text view differ at more than 8/255 in
at least one RGB component. For example 1.6× Arabic differs at 1,752 pixels of a
42,120-pixel canvas. The paired 120-wide/1.6× PNGs in `ios/paint/` were inspected;
the canvases use the current NativelyLabel top-alignment override, white background
and 3× native rendering. `text-paint.json` retains every result and actual native
text-view line/baseline geometry. Pixel differences are not a claim of broken
UIKit rendering; they reject borrowing one control's metrics for another.

Consequently the revised bounded T proposal uses the existing read-only native
text-view display owner above, and configures its measurement twin identically.
Its own layout manager supplies the geometry of the control that actually paints.
This avoids a new native display type and avoids adjusting metrics in Dart.
Before admission, compare the measurement twin's line fragments/baselines with
the retained display text view after actual allocation, including explicit and
trailing newlines, bidi, emoji and accessibility scale. The earlier candidate that
kept UILabel while borrowing UITextView metrics is withdrawn.

Android TextView.getLayout supplies final line geometry, baseline and direction
directly, including a blank trailing-newline line; use the existing TextView /
StaticLayout measurement policy and font-padding/fallback spacing. Fresh 24-case
native results are evidence of availability, not completed trailing composition.
Acceptance also requires final-line fit/wrap, natural short/quoted widths, both
directions, large/narrow constraints, retained body/footer native IDs and ABI
malformed/old-host tests. No spaces, glyph estimates or always-own-line substitute.

## K: observed native occlusion using existing scheduling

**Public API change: none.** Amend the meaning of existing environment/viewInsets
updates during native motion to carry actual local occlusion, not a future target.
The existing NATE v3 environment bytes, MediaQuery and Scaffold APIs stay unchanged.

**iOS representation/owner:** one private noninteractive observation view constrained
to the host's UIKeyboardLayoutGuide observes guide changes in native layout; it is
not a Dart structural node. Convert/intersect actual guide geometry with the
appropriate root/route coordinate space, publish through the existing deduplicated
environment snapshot, then request the existing runtime frame scheduler. Dispose
the observer with its host. Native guide ownership ends at observation; no native
Auto Layout on Dart structural descendants. Do not add a display-link sampler:
the reused probe already has 75 distinct guide positions in native layout callbacks
(609…922), equal to all 75 marker positions. Its separate display-link trace is
evidence only, not a proposed production mechanism.

**Android representation/owner:** existing WindowInsets listener retains initial
and endpoint handling. API30+ WindowInsetsAnimation.Callback.onProgress publishes
actual IME insets through the same environment owner and schedules the same normal
frame path. Respect native child dispatch and current resize/navigation-bar policy;
do not replace an unrelated listener or replay focus/text. Earlier API levels retain
documented endpoint behavior. UIKit guide is available since iOS15; current iOS
deployment is 17.4, so no untested pre-guide iOS fallback is claimed.

**Scheduling finding:** the new model regression stages 200 then 140 during native
commit, refuses reentrant service, consumes only 140 at the next existing frame,
then commits reversing observations 90→180→240→0. The stale scheduled callback
does not double commit. Existing RuntimeSession/engine ownership is sufficient for
that ordering; no new queue, epoch, recursion, timer or state machine is justified.
It does not prove that integrated UIKit/Android frame ingress meets visual latency.

**ADR amendment for decision:** replace ADR-0036's blocked idle synchronous
endpoint candidate with observed intermediate geometry + ordinary deferred frame
service; amend ADR-0016's environment semantics. Keep idle-only flush protection.
The first approved production slice must immediately record actual keyboard,
composer and viewport edges through show, slow dismiss, reversal/cancel and hide
at newest end and older history. If normal scheduling leaves a strip or frame
lag, stop at that exact boundary and request a specific decision. No second
animator, synthetic keyboard gestures, guessed height, duration or offset replay.

## Existing abstractions and ownership

Existing abstractions inspected:
- AppBar/IOSAppBarStyle, native UINavigationItem, NativelySubtreeSlot and its fitting.
- DecorationImage, provider scale, native image decoration/drawable owners.
- Text/SelectableText/MeasurementResult, intrinsic LRU, v1/v2 and configured measurement envelopes,
  UILabel/NativelyLabel, native TextKit/text views, Android TextView/StaticLayout.
- Existing RuntimeSession, engine canonical commit, native runtime frame scheduler,
  bootstrap environment ingress, UIKeyboardLayoutGuide and native insets listeners.

Reason a new abstraction is necessary:
- H/B/K extend existing owners. No new service or synchronization abstraction.
- T needs reusable final-line composition because TextSpan cannot contain an
  arbitrary native delivery accessory; a private final-line layout slice and
  bounded baseline query expose native information rather than estimate it.

Ownership analysis:
- Dart owns immutable configuration, conversation/draft state, cached rows and
  structural constraints/positions.
- Natively owns native adaptation, measured intrinsic information, retained
  identities, environment publication and canonical commits.
- Native platform owns bar/back behavior, text shaping/painting, active editing,
  keyboard motion and native scroll interaction.

Platform requirement being satisfied: use the platform's actual geometry and
interaction rather than replaying a Dart endpoint. Existing ownership is sufficient;
the missing admissions are native properties/information and their bounded mapping.

Flutter API verified: complete DecorationImage constructor above; original
AppBar/Text audits remain applicable and must be refreshed if touched in production.
Flutter baseline: 3.47.2 pinned commit above.
Intentional deviations: iOS-style properties/TextWithTrailing are Natively
extensions; bounded centerSlice combinations and unchanged deferred properties are
explicit. No full Flutter image, WidgetSpan or baseline-alignment parity claim.
