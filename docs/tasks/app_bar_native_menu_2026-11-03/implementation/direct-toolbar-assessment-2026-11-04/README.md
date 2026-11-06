# Direct UIKit toolbar menus: bounded assessment

4 November 2026. **Independent UIKit probe, not implemented Natively support.**
Assessment/proposal only. F1 is rejected and closed; F2 remains unapproved.
No framework, Counter, sample application, signing or production Xcode changes.
Phase 15 remains open.

## Verdict

The user's mapping works: an ordinary native `UIBarButtonItem` with an image,
nil primary action/target/action and `menu` opens the application UIMenu directly.
Neither an SF Symbol nor an original-color static avatar requires configured
UIButton hosting. Matched ordinary/menu items have matching idle geometry and
painted foreground bounds in the executed cases. They retain the ordinary shared
toolbar surface. This is a materially different mapping from F1/F2.

It does **not** satisfy the full approved callback-controlled MenuAnchor contract.
Native activation does not first call a Dart callback which can decline opening.
The reviewed public toolbar-item mapping does not expose imperative presentation
or a presentation interaction/delegate supporting accurate open/close observation.
These are specific missing contracts, not a claim that every possible UIKit menu
API is impossible. A synthesized tap, private toolbar-view lookup, hidden UIButton,
deferred-provider lifecycle inference or edit-menu wrapper is not proposed.

Recommendation: approve an explicitly native-primary declaration for this mapping,
with no fake controller/lifecycle facade. Keep the existing callback-controlled
MenuAnchor API for genuinely configured controls. Do not convert ordinary buttons
or silently change MenuAnchor semantics. The exact proposed surface, examples,
complete affected API classification and T1–T4 decisions are in
[proposed-contract.md](proposed-contract.md). **No decision is approved here.**

## Behavior comparison

| Requirement | Existing controller mapping | Direct UIBarButtonItem.menu |
| --- | --- | --- |
| Ordinary trigger callback before opening | Yes; enabled button callback explicitly calls open | No callback in native-primary mode |
| Callback may decline | Yes | No. Adding primaryAction makes short tap run that action instead; long press still opens the menu without another primary invocation in both probes. This is not a veto contract. |
| Direct application menu, one visible activation | Configured visible UIButton on UIKit17.4+; Android Compose. Existing simple/older/overflow edit-wrapper path has the rejected F1 tradeoff. | Yes, symbols and static images, both executed runtimes. No intermediate menu for visible items. |
| open()/close() | Existing owned UIButton interaction / native Compose presenter | Not admitted through this public toolbar-item mapping. No public performPrimaryAction on UIBarButtonItem; dismissMenu belongs to an owned UIContextMenuInteraction, which this item does not expose. |
| isOpen/onOpen/onClose | Existing native configuration/presentation/dismissal observations; asynchronous | No verified balanced lifecycle source. Deferred menu providers produce content, not lifecycle; selection cannot observe cancellation. Old UIMenuController notifications remained zero. |
| Disabled trigger | Ordinary null callback stays disabled; native activation gated | UIBarButtonItem.isEnabled=false blocks direct input; proposed facade uses explicit enabled, not an ordinary button extension. |
| Checked / disabled rows | Existing native descriptors, UIKit/Compose affordances | UIAction.state / attributes.disabled. Selected and Disabled present in XCUI accessibility tree. |
| Current callback | Existing owner/token/membership validation, current Dart callback lookup | Same machinery can be reused; native closures must dispatch tokens, not captured obsolete application actions. Probe generation replacement before reopening invokes generation2 once. |
| Updates while open | Native snapshot plus current-authority validation | A retained snapshot can remain after menu replacement or disabling owner. Removed/disabled actions must be rejected by current authority, regardless of old visible row state. |
| Owner removal | Existing presenter disposal and validation | Removing toolbar items dismissed this probe's menu. No universal dismissal-completion callback or programmable close is inferred; teardown must invalidate callbacks immediately. |
| Automatic overflow | Current callback routing to real bar + edit wrapper remains unresolved under rejected F1 | iOS16+ menuRepresentation=UIMenu projects a real submenu into native More; More → item → action is ordinary overflow traversal, not a visible-trigger wrapper. Executed selection through submenu. |
| Rendering, placement, sizing, animation, dismissal, accessibility | Native owners | UIKit owners throughout. No forced visual equality across platforms. |

## Content cases and image ownership

| Content | Conclusion |
| --- | --- |
| SF Symbol | Existing Icon resource resolution → UIBarButtonItem.image. No new UIButton or composition host required. Omitted tint remains native; clearing restores the existing native tint contract. |
| Static image avatar | User-selected content extent → public native image aspect-fit → alwaysOriginal → same retained toolbar item. Probe uses application's 28×28 choice, **not a framework default**. It is a rectangular photo source, not proof of ClipOval or circular avatar clipping. |
| Live initials, badge, multiple descendants | A UIImage is not a live subtree. Existing ADR-0045 native subtree allocation, State, identity and accessibility require continued hosting. Do not rasterize or silently substitute this static path. Existing configured-avatar fitting remains a separate unresolved acceptance issue. |
| Overflow | A native menu needs a real native submenu representation; the current ordinary action-only group projection is insufficient. Proposed Android AppCompat submenu mapping is an approval item, not freshly executed evidence. |

Existing `ImageProvider` / AssetImage / MemoryImage / FileImage / NetworkImage
vocabulary is reusable, but its current native target is decoration image state on
a UIView. `bundledAssetImage` and `loadImage` in NativelyIosHost own source lookup,
async work, cancellation and current-URI validation. A frameless toolbar item is
not currently that target. Extract resource completion beneath that **existing**
owner; retain source and item identity independently, cancel on replacement/removal,
and assign only to the current item/source. Do not add a second loader/cache or
flatten widget composition. A public static-image projection contract therefore
requires separate approval from the controller tradeoff.

Retained image replacement to a green original-color symbol and clearing to nil
remove old photo pixels on both runtimes/themes. Clearing leaves a blank native
item/capsule. An async image facade must not silently make essential actions
invisible. T2 proposes native visible text fallback while unavailable, subject to
approval and native fitting tests. That fallback was **not** implemented or probed.
Flutter's Image widget remains unadmitted; the proposed ImageProvider parameter
does not imply otherwise.

## Matched appearance and input evidence

User's supplied UIKit source and screenshot are the primary reference. The probe
uses the same direct-menu mechanism and aspect-fit/original-color image recipe;
the unavailable MenuIcon asset is replaced by an existing repository photo copied
read-only. Both comparison items receive the identical image object, plain style,
label tint and toolbar context. Large title Chats; portrait440pt; scale3; default
text; LTR. Four pairs per theme/runtime: symbol leading/action, image leading/action.
Ordinary is left of direct menu in each pair. No customView or hidden anchors.

| Measurements, points | Ordinary | Menu | Executed cases |
| --- | --- | --- | --- |
| Symbol accessibility frame size / centerY | 38×36 /84 | 38×36 /84 | Both themes, positions and runtimes |
| Image accessibility frame size / centerY | 42×36 /84 | 42×36 /84 | Same |
| Thresholded symbol foreground bbox, relative to item | x9,y16⅓,19⅔×4 | Same | Same |
| Thresholded photo color bbox, relative to item | x11,y7⅓,20×24 | Same | Same |

Frame measurements are XCUI's native accessibility frames, not private UIKit
subview frames. Painted measurements use an independently decoded screenshot:
symbol dark/light threshold and photo chroma threshold inside a fixed native-item
ROI. They measure visible foreground masks, **not the complete photo alpha extent
or glass/shadow boundary**. Soft glass has no unique binary edge. Matched captures
were also visually inspected for capsule contour, content alignment, neighbor
grouping, duplicate backgrounds and post-dismissal restoration. Equal frames alone
were not used to accept appearance.

- [26.4 all pairs](matched-26.4.png), [27.0 all pairs](matched-27.0.png): light/dark,
  leading/actions, symbol/photo. Ordinary and menu contents match; ordinary shared
  capsule is legitimate, with no extra menu-specific surface.
- [Native direct-opening clip](direct-opening-27.0.mp4): actual iOS27 recording,
  cropped in time and downscaled only. Shows native contact feedback, direct menu,
  selection, dismissal/reopening and subsequent disable. No invented frames.
- [Transition contact sheet](direct-opening-frames.png) and retained
  [open](menu-open.png), [post-dismissal](menu-dismissed.png),
  [retained disabled-owner snapshot](disabled-owner-snapshot.png),
  [native overflow submenu](overflow-submenu.png) captures were inspected.
- [Retained image replacement and clearing](image-updates.png): both runtimes,
  both themes. Old image pixels disappear; empty image leaves a blank native item.

Native contact feedback changes the active item's appearance during presentation;
the idle pair returns after dismissal. This is not evidence to suppress ordinary
native feedback. Matched ordinary held-press pixel bounds, VoiceOver speech/rotor,
hardware keyboard/D-pad, RTL, larger text and compact-width variants were **not**
executed in this bounded probe. They remain implementation acceptance checks.
No production Natively appearance/input acceptance is claimed by these references.

## Snapshot and authority experiment

Probe-only keepsMenuPresented actions modify membership, isEnabled or toolbar
attachment **while the menu is open**. Persistent rows are not proposed API admission.
On27.0, replacing menu/membership leaves the old Current action visible; its current
membership check rejects selection. Disabling owner also leaves the old menu
visible; current enabled guard rejects selection. Removing both toolbar items
removes the visible menu. Each experiment leaves selection count0. Repeated ordinary
opens select once, check state toggles, disabled Export cannot activate, outside tap
dismisses, and reopening works. The same experiments are included in the26.4 rerun.

This is why stale-action validation must remain independent of presentation state.
It does not require replaying descriptors into an active UIKit menu. Native-primary
facade makes **no immediate close-on-disable promise**; removal invalidates callbacks
immediately even when platform dismissal completion cannot be observed.

## Public API and runtime availability

Flutter API verified: complete pinned MenuAnchor/MenuController/MenuItemButton/
CheckboxMenuButton and IconButton/PopupMenuButton audits reused, with decision-
specific declarations checked again against pinned source. Baseline: Flutter3.47.2,
Dart3.13.2, framework d3b14c876900e553bc736ca19295fc09e3853e8e. Installed SDK HEAD
differs and was not substituted. See [complete proposal classification](proposed-contract.md#complete-affected-api-classification).

Intentional deviations: proposed native-primary facade is a named Natively extension,
not Flutter MenuAnchor equivalence; no pre-open callback/veto/controller/lifecycle;
flat native row declarations only; native geometry/motion and snapshots; static
resources rather than a Flutter Image/live subtree. Ordinary buttons remain unchanged.

| Public UIKit API | Availability / mapping |
| --- | --- |
| UIBarButtonItem.menu, image/style/target/action with menu assigned | iOS14+. Direct native-primary path; Natively supported floor16 already includes it. |
| Swift convenience init(title:image:primaryAction:menu:) | iOS14+, confirmed in public UIKit Swift interface, including defaulted title. This is the user's image/primaryAction/menu spelling. Do not confuse it with newer Objective-C overloads. |
| init(title:image:target:action:menu:) | iOS16+. Not necessary for the user's direct-menu recipe; image/style initializer plus menu assignment also works throughout the framework floor. |
| UIAction image/state/disabled | iOS13+; available throughout floor. |
| menuRepresentation, navigation item groups | iOS16+; native overflow submenu path. |
| hidesSharedBackground | iOS26+; unchanged existing ownership policy, not required for plain system items. |
| UIButton imperative performPrimaryAction | iOS17.4+ in existing configured mapping; **not a UIBarButtonItem opener**. |

Execution is only iOS26.4 and27.0 on existing approved simulators. Public declaration
availability is not iOS16–25 runtime acceptance. No newer-API-only exception/no-op,
OS-floor increase or silent action drop is proposed. Require actual supported older
runtime execution before cross-floor admission. Direct toolbar menus remove the
edit-wrapper dependency for this new entry, not the separate unresolved older-
runtime/full-controller contract. Capability-aware applications need a visible
action alternative on old hosts; never send essential menu actions to an incapable
host as a discarded property.

## Existing owners inspected and bounded implementation plan

Existing abstractions inspected:
- `packages/natively_widgets/lib/src/native_menu.dart`: declarations, controller,
  scope association, current membership/callback authority.
- `text_button.dart`: ordinary/configured selection, events and AppBar integration;
  `_hostedControl` is the current menu-induced representation mismatch on iOS.
- `NativelyIosHost.swift`: retained AppBar items/grouping (around4551/4572),
  current selection validation(5962), resource owner(2300), configured menu
  association(6747), imperative presentation/dismissal(6785 onward).
- `NativelyNativeMenu`, native Android Compose menu presenter/AppBar owner,
  NativelySubtreeSlot, existing measurement, image and transport owners.
- ADR0037/0038/0041/0042/0045/0047, outer-background correction and subsequent
  filled/toolbar-context/background regression evidence.

Reason a new abstraction is necessary:
- An explicitly different activation contract must not masquerade as an ordinary
  null-callback IconButton or a fully controllable MenuAnchor. The small proposed
  public declaration adapts existing owners; no new renderer/presenter/coordinator.

Ownership analysis:
- Dart owns application menu intent, row content/check values and latest callbacks.
- Natively owns association, supported content/resource validation, retained item
  identity, membership tokens, resource lifetime and dispatch to current callbacks.
- Native platform owns activation, menu drawing/placement/focus, accessibility,
  animation, dismissal and any visible snapshot.
Platform requirement being satisfied: direct native toolbar activation preserves
the ordinary toolbar item's appearance; UIKit owns the actual presentation.
Why existing ownership is insufficient: current callback-controlled mapping selects
a configured UIButton to obtain imperative control. That changes representation;
it is not required by the symbol/static-image native-primary use case.

After approval only:
1. Amend ADR0047/public surface with T1–T4; keep F1 closed/F2 unapproved. Add
   declaration/validation/conformance tests before public admission.
2. Factor current row/scope authority for reuse by native-primary declaration.
   Preserve all ordinary-button constructors, disabled semantics and identity.
3. Reuse existing item registration/property transport and explicit capabilities;
   install UIMenu directly on retained plain item. Build menuRepresentation with
   current rows; no configured UIButton promotion. Use existing Android View and
   Compose presenter for visible native activation. Validate proposed overflow mapping.
4. Reuse native image source owner for static item target, current-resource
   completion/cancellation, native fitting and original-color projection; test text
   fallback, clearing and source failure. Keep live subtree hosting distinct.
5. Preserve glyph contrast, Android hosting and glass-background singleton policies.
   No global background suppression and no geometry offsets/forced outer frames.

| Focused acceptance after approval | Evidence required |
| --- | --- |
| Null ordinary callbacks / whole disabled / row disabled | Dart conformance + native input on both hosts; no nativeMenu button property |
| Same-key retained item, content/association/theme/direction changes | Native identity plus independent idle/painted/pressed/post-dismissal comparisons |
| Current callbacks, once, removal/disable while snapshot visible | Current token validation; stale captures cannot invoke removed actions |
| Image replace/clear/fail/loading, glyph/image variant update | Same compatible item; old completion cannot restore old pixels; essential actions visible |
| Visible icon/static avatar opening/selection/cancel/reopen | Real Dart→production host input, both platforms, independent native comparison |
| Live composition | Existing State/accessibility/native subtree retained; no implicit rasterization; fitting defects separately resolved |
| Overflow/search/coexistence, owner teardown/reset/reload | Existing owners; genuine submenu/action reachability, no wrapper or replay mechanism |
| Runtime/AX/layout diversity | iOS floor +26.4/27; Android supported floors; light/dark, RTL, large text, narrow bar; keyboard/TalkBack/VoiceOver |

## Reproduction, result provenance and limits

See [probe/reproduce.sh](probe/reproduce.sh). It copies task-owned native sources
to a disposable directory and uses a caller-supplied **existing** approved simulator
ID with parallel testing disabled. It never creates/clones a device or alters
production signing/configuration. Sources contain no Natively imports.

Original results remain under `/tmp/natively-direct-toolbar-20261104/`:
- direct27-r3: one test passed139.798s (initial full matrix).
- direct27-r5: two tests passed180.195s; generation2/overflow submenu selection and
  snapshot/removal assertions included.
- direct264-r4: one test failed only two exact floating-point size comparisons
  (`41.999999999999986` vs42); all input stages ran. Preserved, not a product defect.
- direct264-r6: corrected width/height/center assertions use0.01pt tolerance;
  two tests passed174.390s. [Result and protection checks](results.txt).
- Initial direct27 failed compile: fixture used wrong navigation grouping property.
  r2 launch failed: fixture lacked required scene lifecycle. Both corrected in
  disposable fixture only; failed logs/results retained in temporary probe root.
- snapshot27-r4 selected a nonexistent test and ran zero tests; excluded from
  passing evidence. No product fix inferred from any of these fixture failures.

Compact measurements/results and screenshots are retained here. Full xcresults
are intentionally not checked in. No production unit/ABI regression rerun was
needed for assessment-only files. Existing valid implementation tests/evidence
remain untouched; no new production acceptance or commit readiness claim.

## Primary references

- [UIBarButtonItem.menu](https://developer.apple.com/documentation/uikit/uibarbuttonitem/menu): native menu activation.
- [UIBarButtonItem.primaryAction](https://developer.apple.com/documentation/uikit/uibarbuttonitem/primaryaction): distinct primary action.
- [UIBarButtonItem.menuRepresentation](https://developer.apple.com/documentation/uikit/uibarbuttonitem/menurepresentation): overflow representation.
- [UIDeferredMenuElement](https://developer.apple.com/documentation/uikit/uideferredmenuelement): content evaluation, not balanced lifecycle.
- [UIContextMenuInteraction](https://developer.apple.com/documentation/uikit/uicontextmenuinteraction): owned interaction dismissal/delegate boundary.
- [UIMenuSystem](https://developer.apple.com/documentation/uikit/uimenusystem): rebuild/revalidate, not presentation control.
- [Apple menus design guidance](https://developer.apple.com/design/human-interface-guidelines/menus): platform-owned menu conventions, not evidence of imperative API availability.

Public Xcode27.1 SDK Swift interface and headers for UIBarButtonItem, UIContextMenuInteraction,
UIDeferredMenuElement, UIMenuSystem, UIContextMenuSystem and UINavigationItem were
read to check exact availability and exposed ownership. UIKit's private implementation
was not inspected. Existing Material/Compose research is reused, not re-surveyed.
