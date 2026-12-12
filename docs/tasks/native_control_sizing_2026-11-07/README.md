# Native control sizing: visible dimensions and accessible touch areas

Owner approved the bounded native control sizing correction on 7 November 2026.
Separate visible control dimensions from accessible native touch areas while
preserving constraints, native intrinsic measurement and interaction. The chat
composer is the reproduction and acceptance example, not the feature name.
Defaults and unrelated controls must remain unchanged. A further public API or
architecture change beyond this bounded correction requires a concrete proposal.

Both supplied captures are 1290 × 2796. At the reference's 3× display scale the
viewport is 430 × 932 points. Crops in `../chat_example_2026-11-07/evidence/composer-sizing/` preserve that
scale: 430 raster pixels represent 430 logical points, without stretching.
Approximate painted-edge measurements (antialiasing gives ±1 point):

| Region | Desired reference | Supplied implementation | Pre-correction app configuration |
| --- | --- | --- | --- |
| Rounded input | 27 points high | 48 points high | At least 48 |
| Filled microphone | 32 × 32 points | 48 × 48 points | 48 × 48 native frame |
| Plus stroke extent | Approximately 20 points | Approximately 14 points | 18-point symbol cell, not its ink bounds |
| Touch frames | Not inferable from a screenshot | Not inferable from a screenshot | 48 × 48 for all buttons; actual edge taps verified |

A glyph's configured size and its painted outline are different measurements.
The plus in the supplied screen is already smaller than the target's plus; making
all glyphs smaller would not reproduce the reference.

The historical investigation below records the pre-correction behavior. Its
unsupported/pending statements describe that earlier boundary; the approved
contract and separately approved suffix composition supersede them. Fresh
implementation and acceptance results are recorded in [VALIDATION.md](VALIDATION.md).
Current Chat uses approximately 29-point Android / 30-point iOS initial input
paint, 32-point circular
mic/send paint and separate 48-point native interaction allocations. The approved
shared suffix composition keeps the sticker inside that input. Remaining screen
differences are not represented as completed sizing work.

After the owner's clarification that the input was too small in **height**, the
example's vertical content padding increased from 4 to 5 points on each side.
This adds 2 points to native fitted paint; it does not fix the editor height or
change its interaction allocation. The reference's approximate 27 points remains
comparison evidence, rather than a universal control constant.

## Original investigation — before the approved correction

The example uses native `IconButton` / `IconButton.filled`, explicit
`IOSButtonStyle(appearance: plain/filled, controlSize: mini, symbolSize: 18,
contentInsets: EdgeInsets.all(6), cornerStyle: capsule)`, and a 48-point `SizedBox`.
Android uses zero padding and `MaterialTapTargetSize.padded`. Plain appearance is
supported and already applied. Native pressed feedback and accessibility remain.

`packages/natively_widgets/lib/src/text_button.dart`, `_styleConstraints`, maps
`tapTargetSize.padded` to minimum layout constraints of 48, rather than retaining a
separately fitted painted native control inside that touch region. The configured
layout node publishes that whole size as the native control's frame. On iOS the
explicit IOSButtonStyle intentionally isolates shared ButtonStyle geometry; the
48-point enclosing constraint still determines the frame. `mini`, `symbolSize`
and `contentInsets` do not request a smaller background within that frame.

`IOSButtonStyle` in `icon_button.dart` has no background-inset or independent
hit-region property. The existing audit
`docs/tasks/ios_icon_button_style_audit.md` explicitly defers
`UIBackgroundConfiguration.backgroundInsets` pending fitting/outset/clipping
assessment. UIKit has a public background-inset mapping; this is a Natively
admission/mapping limitation, not an inability of UIKit.

Android's `NativelyMeasurementHost.kt` configured-button setup resets Material
managed vertical insets to zero when explicit content padding is supplied. Content
padding is not a symmetric independent background-inset contract. Android
`ButtonStyle.shape` is rejected by `_ButtonConfiguration.resolve`, preserving the
native Expressive shape. Removing padding alone is not evidence of a 32-point
circular paint area within a retained 48-point target. The smallest symmetric
Android native mapping still requires a bounded assessment. Material 1.14.0,
used by the chat build, exposes `setInsetLeft/Right/Top/Bottom`; the earlier
uncertainty was about Natively's mapping and fitting, not public API availability.

For the input, `text_field.dart::_minimumFieldHeight` enforces 48 unless the
admitted `InputDecoration.isCollapsed` is true (or decoration absent). Collapsing
can remove that minimum. However, the current pill contains a native 48-point
sticker control in the same Row; its intrinsic height still sets the pill to 48.
Shrinking the sticker to 27 would shrink its native touch region. The framework
rejects `InputDecoration.suffixIcon` in `_validateDecorationCapabilities`, citing
an incomplete native accessory mapping across UITextField, UITextView and
Android EditText. No independent native accessory hit-region mapping is admitted.
Simply adding `isCollapsed: true` cannot fix this composition's painted height.

No transforms, negative offsets, clipped buttons, painted imitation button
backgrounds, synthetic gesture forwarding or touch-target reductions are proposed.
The source remains native; this visible sizing mismatch is not marked fixed.

## Minimal reproductions

Native filled-button fitting, independent of chat/controller/list state:

```dart
SizedBox(
  width: 48,
  height: 48,

  child: IconButton.filled(
    tooltip: 'Voice message',
    onPressed: () {},
    style: IconButton.styleFrom(
      minimumSize: const Size(32, 32),
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.padded,
    ),
    ios: const IOSButtonStyle(
      appearance: .filled,
      controlSize: .mini,
      symbolSize: 18,
      contentInsets: .all(6),
      cornerStyle: .capsule,
    ),

    icon: const Icon.adaptive(
      material: Icons.mic,
      sfSymbol: SFSymbols.micFill,
      size: 18,
    ),
  ),
)
```

Expected: a roughly 32-point painted native control with a 48-point native touch
region. Current mapping: the background occupies the constrained native control
frame. The existing chat is an actual-device reproduction; a separate production
probe or new normal-screen debugging control was not introduced.

Input reproduction: a rounded DecoratedBox around a Row containing Expanded
TextField(minLines: 1, maxLines: 5, decoration: InputDecoration(isCollapsed: true,
border: InputBorder.none, contentPadding: EdgeInsets.symmetric(vertical: 5))) and
a native 48-point plain IconButton. The row/rounded pill remains at least 48 points.
Putting that IconButton in suffixIcon instead throws the documented unsupported
accessory exception. The editor and button fitting are separate capabilities.

## Approved bounded framework slice

1. Establish and test independent painted-control versus native accessible touch
   geometry using the existing IconButton/ButtonStyle/IOSButtonStyle owners.
   Prefer a correction of existing `tapTargetSize` mapping where its admitted
   contract allows it; expose a new property only if necessary after API audit.
2. Establish separate visible editor decoration and native interaction bounds
   using the existing editor owner. Preserve UITextField/UITextView/EditText
   identity, marked text, selection, focus and native event ownership. This does
   not admit `suffixIcon` or a new accessory-hosting subsystem.
3. Record any architecture/public-contract extension in an ADR for owner approval
   before implementing that extension. This approval does not authorize unrelated hosting/default changes or
   Counter changes.
4. Apply the admitted capability only to the standalone example, then repeat
   light/dark, hidden/shown keyboard, draft, multiline, text-scale and edge-tap
   evidence on the existing approved targets.

## Revised contract — approved 7 November 2026

Revised after the owner's request for clarification. The initial proposal made
`tapTargetSize` an activation switch for other button size fields. That coupling
was unnecessary and is withdrawn. Its only motivation was preserving ADR-0038
C1's existing shared-geometry isolation when IOSButtonStyle is present. That
precedence boundary needs an explicit amendment; a tap-target switch is not a
sound replacement for a clear precedence rule.

### 1. Button dimensions resolve independently

For standalone configured buttons, resolve each explicit local
`ButtonStyle.minimumSize`, `fixedSize`, `maximumSize`, `visualDensity` and
`tapTargetSize` independently, including when `IOSButtonStyle` is supplied.
No field enables another field. No new button parameter is proposed.

- `minimumSize`, `fixedSize` and `maximumSize` constrain the **visible control
  allocation**, measured with the existing native button fitter. Minimum and
  maximum bounds apply first; a finite fixed dimension is clamped within them.
  An infinite fixed dimension leaves that axis fitted, following the existing
  admitted size semantics. Invalid or inverted bounds still fail clearly.
- `tapTargetSize` changes only the **interaction allocation** around that fitted
  control. `padded` requests the existing Material target floor; `shrinkWrap`
  adds no floor. Neither changes the resolved visible minimum/fixed/maximum.
  In particular, `maximumSize: Size(32, 32)` must not cap a padded target at 32.
- Preserve the existing `visualDensity` semantics. At standard density the padded
  floor is 48 × 48 logical units. The existing density adjustment is applied to
  the target floor, as in the pinned Flutter implementation; negative density
  can deliberately request a smaller floor. The examples explicitly select
  standard density, so their touch floor is 48. Density does not enable sizes.
- Parent constraints constrain the final interaction allocation. Its visible
  control must fit inside it. A tight 40-unit parent cannot contain a 48-unit
  target; no off-frame hit expansion or overlap is introduced to pretend it can.
  Parent minimum constraints can enlarge the interaction allocation without
  enlarging an explicitly fixed 32-unit visible allocation. A parent maximum
  smaller than that visible allocation also constrains the visible allocation.

At standard density and with sufficient parent space:

| Local request | Visible allocation | Interaction allocation |
| --- | --- | --- |
| `fixedSize: Size(32, 32)`, `tapTargetSize: padded` | 32 × 32 | 48 × 48 |
| Same size, `tapTargetSize: shrinkWrap` | 32 × 32 | 32 × 32 unless enlarged by the parent |
| `fixedSize: Size(32, 32)`, tap target omitted with IOSButtonStyle | 32 × 32 | 32 × 32 unless enlarged by the parent; no new automatic 48-unit policy |
| `tapTargetSize: padded`, sizes omitted | Native fitted size, e.g. 30 × 30 | At least 48 × 48 |
| All geometry omitted | Existing native fitted size | Existing allocation |

The 32-unit allocation describes the requested native background/control bounds,
not a promise that every native factory's shadows or antialiased ink occupy
exactly 32 raster pixels. The mapping must be checked against actual paint.

More precisely, after native visible fitting, apply the resolved target floor to
each axis, then constrain that interaction size to the parent. With IOSButtonStyle
and an omitted local tapTargetSize, there is no additional shared target floor:
an unconstrained fixed-32 control occupies 32; a tight-48 parent reserves 48 around
its 32-unit paint. With all geometry omitted, native fitting and parent constraints
therefore produce the existing size. This is not a new implicit accessible-target
guarantee for callers that omit the target request.

### 2. Defaults, iOS precedence and clearing

This is the approved, bounded amendment to ADR-0038 C1, not a claim that the earlier
contract already admits it.

| Context | Proposed resolution |
| --- | --- |
| Standalone button without IOSButtonStyle | Keep local → component theme → existing native defaults. Correct the existing padded-target/visible-frame conflation. No new default size or target policy. |
| Standalone button with IOSButtonStyle | Only the five explicit local geometry fields above become independent shared inputs. Shared component-theme geometry remains isolated, as today. An absent local field does not admit its theme counterpart. |
| `IOSButtonStyle.controlSize`, `contentInsets`, `symbolSize` | Continue to determine native content/factory fitting. They do not override explicit outer visible size bounds or the independent target request. Native appearance, corner treatment, colors and state feedback retain current precedence. |
| Local `WidgetStateProperty` size resolving to null | No local override for that field in that state; use the existing allowed fallback. A null size does not disable another size or tap-target field. |
| Explicit local size with omitted tap target | Size still applies. With IOSButtonStyle, interaction size is parent-constrained visible size with no shared target floor; without it, existing theme resolution still applies. |
| Clearing a size or target | Rebuild with an immutable style omitting that field; recompute its allowed fallback. Keep unrelated overrides and native identity. `copyWith(field: null)` is not a clearing API: existing copyWith semantics retain the old field. |
| Native AppBar/toolbar items and hosted controls | Preserve the entire current mapping and C1 precedence. This amendment is for standalone controls only. |

Previously ignored explicit local sizes alongside IOSButtonStyle would now take
effect. That is the deliberate public-contract change needing approval. Calls
with no such geometry requests keep their existing defaults. Geometry clearing
must also remove the computed native paint insets rather than leave stale values.

### 3. TextField API verification and approved extension

Verified the exact local Flutter Git objects at **Flutter 3.47.2 / Dart 3.13.2**,
revision `d3b14c876900e553bc736ca19295fc09e3853e8e`, rather than the currently
installed SDK's different HEAD. All 72 TextField constructor parameters and
source hashes are retained in [pinned-api.json](evidence/pinned-api.json).

**`TextField.tapTargetSize` would be a Natively-specific extension.** Neither
`tapTargetSize` nor `constraints` is a parameter/property of the pinned Flutter
TextField. Flutter does have `InputDecoration.constraints`; it constrains the
decorator's size, not an independent native editor hit region. Natively currently
does not admit that decorator property. The existing complete constructor and
decoration classifications in [API_FIDELITY](../../API_FIDELITY.md#textfield-constructor)
remain in force; this proposal changes no other parameter's classification.

Existing sizing can request a compact editor but cannot retain a separate native
touch region:

- `InputDecoration.isCollapsed` removes the 48-unit decorated-field minimum;
  `contentPadding` and native line measurement can then produce a slim editor.
  They do not establish a different interaction rectangle.
- Constraining that native editor to 27 makes its native hit bounds 27 too.
  Constraining it to 48 currently makes its decoration occupy the same 48.
- A 48-unit Padding/Align parent around a 27-unit editor is not itself an editor.
  The surrounding empty area does not automatically accept native editing taps.
  A parent tap callback that forwards focus/taps would add interaction ownership
  and still would not preserve native selection/drag semantics.
- Even admitting Flutter's decorator constraints alone would not express these
  two native rectangles. It must not be reinterpreted as a hit-area property.

Proposed signature addition: `MaterialTapTargetSize? tapTargetSize`, default null.
Reuse the existing enum; no new sizing service or public layout widget.

| Value | Proposed behavior |
| --- | --- |
| `null` | Preserve current TextField fitting, decoration and native interaction exactly, including the ordinary 48/56-unit decorated minimum and collapsed-field behavior. |
| `shrinkWrap` | Explicitly opt into separate visible/interaction geometry, with no additional interaction floor. Native visible fitting still uses the existing decoration/content/line rules. Parent constraints can enlarge the interaction allocation. |
| `padded` | Same visible fitting as shrinkWrap; add a 48 × 48 logical interaction floor, constrained by the parent. TextField has no visualDensity parameter; do not import ambient button density. |

For both non-null values, native measurement determines the visible control
within the parent's maximum bounds. Parent minima constrain the enclosing
interaction allocation. Thus switching between padded and shrinkWrap does not
alter native visible fitting or text padding. Null is the compatibility path;
restoring null restores the old geometry without replacing the editor. With
decoration null there is no visible fill/border, but native text fitting and the
requested interaction allocation still apply. No new default fill is introduced.

The visible height is **not** fixed at 27. For a collapsed 16-unit editor with
4-unit top/bottom padding, it is native measured line height + 8, approximately
27–30 units at default scale, subject to actual platform metrics. Larger text or
additional lines increases it naturally, up to the existing line limit and
parent maximum; beyond that the native editor scrolls as today. A tight external
height remains authoritative and cannot simultaneously promise unrestricted
growth. No forced font reduction, clipping workaround or fixed keyboard size.

### 4. Complete approved Dart examples

These examples now use the approved experimental APIs implemented by this task.
TextField.tapTargetSize remains explicitly Natively-specific. The examples receive long-lived dependencies; their build
methods create neither a controller nor a FocusNode.

`compact_editor.dart`:

```dart
import 'package:natively/natively.dart';

class CompactEditor extends StatelessWidget {
  const CompactEditor({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.fillColor,
    required this.textColor,
    required this.borderColor,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  final Color fillColor;
  final Color textColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: borderColor, width: 0.5),
    );

    return TextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      minLines: 1,
      maxLines: 5,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
      style: TextStyle(fontSize: 16, color: textColor),
      tapTargetSize: MaterialTapTargetSize.padded,

      decoration: InputDecoration(
        isCollapsed: true,
        filled: true,
        fillColor: fillColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        border: border,
        enabledBorder: border,
        focusedBorder: border,
      ),
    );
  }
}
```

Visible height: native line height + 8, growing for scaled/multiline text.
Interaction height: `max(48, visibleHeight)` when allowed by the parent. The
available width belongs to the field; the 48-unit floor does not extend outside
its allotted column.

`compact_voice_button.dart`:

```dart
import 'package:natively/natively.dart';

class CompactVoiceButton extends StatelessWidget {
  const CompactVoiceButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.filled(
      onPressed: onPressed,
      tooltip: 'Voice message',
      style: IconButton.styleFrom(
        minimumSize: const Size(32, 32),
        fixedSize: const Size(32, 32),
        maximumSize: const Size(32, 32),
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.padded,
        padding: EdgeInsets.zero,
        foregroundColor: const Color(0xFFFFFFFF),
        backgroundColor: const Color(0xFF1AAA61),
      ),
      ios: const IOSButtonStyle(
        appearance: .filled,
        controlSize: .mini,
        symbolSize: 18,
        contentInsets: .all(6),
        cornerStyle: .capsule,
        foregroundColor: Color(0xFFFFFFFF),
        backgroundColor: Color(0xFF1AAA61),
      ),

      icon: const Icon.adaptive(
        material: Icons.mic,
        sfSymbol: SFSymbols.micFill,
        size: 18,
        applyTextScaling: false,
      ),
    );
  }
}
```

Visible allocation: 32 × 32. Native interaction/accessibility frame: 48 × 48.
The explicit icon size stays 18; larger-text users retain the native button label
and 48-unit touch region. A text-bearing button should omit fixed/maximum height
when it needs native typography-driven growth; fixedSize does not override font
measurement by reducing the font or promise that arbitrarily large content fits.

Place these widgets as separate Row children, with the editor Expanded and the
button occupying its full 48-unit interaction column. Center their visible
geometry vertically. Do not wrap the complete row in a 27- or 32-unit height.
The same retained trailing button may change its symbol/label/callback to Send;
that does not require changing either size or replacing the editor.

### 5. Android/iOS mappings and interaction ownership

Approved owners: `natively_widgets` configured-button layout and TextField
intrinsic fitting; `natively_layout`'s existing native-measurement boundary;
existing iOS/Android control and decoration adapters. Public constructors remain
in the widget module. No measurement algorithm moves into a native structural
layout, and no native text measurement is approximated in Dart.

| Surface | iOS candidate mapping | Android candidate mapping |
| --- | --- | --- |
| Button | Retain UIButton at the interaction frame. Fit the requested native configuration at visible bounds; set its existing background configuration's backgroundInsets for that rectangle and center native content within it. Preserve configuration updates/pressed colors. | Retain MaterialButton at the interaction frame. Fit at visible bounds; use Material 1.14.0's symmetric managed background insets and content padding without replacing its background/ripple/shape. |
| Single-line input | Retain NativelyTextField/UITextField. Its existing native decoration plane uses visible bounds; textRect/editingRect/placeholderRect use original content padding plus the space between visible and interaction bounds. | Retain NativelyEditText. Its existing decoration drawable uses visible bounds; content padding includes the same outer/inner difference. |
| Multiline input | Retain NativelyTextView/UITextView. Use the existing textContainerInset/placeholder/viewport-decoration owners, without double-counting minimumHeightSurplus. Native selection and internal scrolling remain authoritative. | Retain the same EditText with its existing line fitting, selection, composition and internal scrolling. Update geometry/padding only. |

Public mapping sources: Apple's installed UIKit SDK
`UIBackgroundConfiguration.h:59–60` declares backgroundInsets relative to the
containing view; [MaterialButton's public API](https://developer.android.com/reference/com/google/android/material/button/MaterialButton)
provides the four inset setters and preserves the managed native background.
These establish available APIs, **not completed native fitting evidence**.
The editor already has a Natively-owned native decoration plane; changing its
paint rectangle would extend that existing owner, not introduce an imitation
editor or replace the platform's text/selection rendering.

The native view itself occupies the full interaction allocation and supplies its
existing accessibility label, role and enabled state. No invisible competing tap
view, TouchDelegate, expanded pointInside, synthetic input, focus forwarding or
extra accessibility element is proposed. The native editor receives touches
directly and keeps selection/composition gesture ownership. Parent hit testing
therefore needs no special exception for children outside bounds; see
[UIView hitTest](https://developer.apple.com/documentation/uikit/uiview/hittest(_:with:)).

Structural Row/Column layout reserves **interaction** allocations. Neighboring
allocations must be disjoint, including at narrow widths. Only visible paint is
smaller. A native drag starting in the editor stays under the existing native
gesture/scrolling ownership; no new gesture recognizer or interception policy is
introduced. Real edge taps, selection-handle drags and scroll/keyboard gestures
must verify this on both platforms before acceptance.

The previous suggestion to overlay a 48-unit sticker button on the native
editor's trailing area is **withdrawn**. Reserving text padding alone does not
make overlapping interactive native frames disjoint. The two isolated examples
above do not solve the full composer accessory design. `suffixIcon` remains
unsupported at this historical sizing-only decision. That restriction was
superseded by the separately approved suffix composition below. Before that
additional approval, integrating the sticker inside the slim pill required an
existing composition with disjoint editor/button interaction allocations and a
shared native decoration treatment. If that requires accessory hosting or a
different public/native ownership contract, report that exact additional change
for separate approval. Do not move the sticker elsewhere or hide the mismatch.

### 6. Approval and validation boundary

The owner explicitly approved this revised independent sizing contract in the
current chat on 7 November 2026. This supersedes the earlier coupled proposal.
A native probe must first
verify the candidate paint/native-fit mappings, state updates and clearing; an
ADR amendment and the exact internal property/measurement representation must be
recorded before production implementation. A new transport shape, wrapper,
accessory subsystem or interaction-ownership change is not implicitly approved.

Required regressions include size fields without tapTargetSize, tapTargetSize
without size fields, independent clearing/state resolution, iOS-style precedence,
unchanged defaults/AppBar, parent minima/maxima, standard/compact density,
native paint versus full interaction/accessibility bounds, scaled/native text,
multiline growth, retained input/button identity and real edge/selection gestures.
API/source inspection and state tests alone do not establish native visual fit.

Historical evidence before compact implementation: Android
composer QA passed draft transitions, three rapid sends, theme/selection retention
and edge taps in the existing 48-unit frames. Current iOS selected UI tests passed
3/3 (draft transitions, multiline publication and theme retention, 82.943 seconds).
These exercise the **existing 48-unit visible controls**, not proposed compact
paint. The large-text/narrow screenshots still show clipping; that visual result
is not excused by passing state assertions. See the
[validation record](../chat_example_2026-11-07/evidence/composer-sizing/VALIDATION.md)
for inspected captures, fresh versus reused checks and limitations.

Existing abstractions inspected:
- ComposerControl and MessageComposer.
- IconButton variants, ButtonStyle, IOSButtonStyle and ADR-0038 C1 resolution.
- Configured native button measurement and layout, VisualDensity and existing
  MaterialTapTargetSize.
- InputDecoration.isCollapsed/contentPadding/constraints classification,
  TextField intrinsic measurement/minimumHeightSurplus and accessory validation.
- Native UIButton/MaterialButton configuration and retained native editor
  decoration/content-inset owners.

Reason a new abstraction is necessary:
- The approved nullable TextField configuration field exists because the prior
  sizing expressed one rectangle, not a native visible
  rectangle plus an independently allocated native interaction rectangle.

Ownership analysis:
- Dart owns: immutable intent, structural constraints, allocations and positions.
- Natively owns: measurement requests, mapping, retained native identity and the
  existing native decoration plane.
- Native platform owns: intrinsic control/text information, pressed feedback,
  hit handling, accessibility, selection/composition, scrolling and keyboard.

Platform requirement being satisfied: keep direct native interaction across a
usable full touch region while native control paint fits a compact request.
Why existing ownership is insufficient: ownership is appropriate; the current
single geometry mapping conflates visible and interaction dimensions. Correct
that existing owner rather than add a competing interaction mechanism.

Flutter API verified: pinned TextField constructor; relevant InputDecoration
constraints/collapsed/padding and ButtonStyleButton visible/input allocation.
Complete existing ButtonStyle/IconButton/IOSButtonStyle inventories are reused
from their current audits, with the stated precedence amendment approved.
Flutter baseline: 3.47.2 / Dart 3.13.2, revision above.
Intentional deviations: approved TextField.tapTargetSize and IOSButtonStyle
precedence are Natively extensions. Native fitting/paint/feedback is not a claim
of Flutter-rendered geometry or gesture emulation. No behavior oracle was run for
this source-only API check.

## Additional decision: trailing accessory composition (approved 7 November 2026)

The approved independent editor/button sizing does not by itself fix the shared
pill. The current example's DecoratedBox surrounds a Row with a 48-unit editor
and a 48-unit sticker. Its decoration correctly fills that Row. A compact native
editor decoration does not extend into the adjacent button's allocation.

Inspected owners: TextField State retains controller/focus, _NativeTextEditor
retains the native editor, _TextFieldElement owns native measurement and content
padding; InputDecoration already declares suffixIcon but explicitly rejects it;
Row/Flex owns structural layout; DecoratedBox and both native decoration adapters
already own shared fill/borders. NativeSubtreeHost is AppBar-specific and is not
an appropriate editor accessory owner. UIKit rightView covers UITextField only,
not UITextView; Android compound drawables are not independently accessible
buttons. Neither provides the existing native multiline widget requirement.

Smallest concrete extension approved:
- Admit the existing Flutter InputDecoration.suffixIcon slot for ordinary widget
  composition, with a native button as Chat's supplied child. Reuse its existing
  declared type, not a new public accessory parameter or an iOS-only API.
- A dedicated private TextField decoration component lays out the retained native
  editor and suffix widget in disjoint Row allocations. The editor remains the
  same native UITextField/UITextView/EditText with the same controller/focus.
- The existing decoration container paints the shared input fill/border at the
  native editor's measured visible height, centered inside the row's touch frame.
  Reuse the approved fitted-height representation and native decoration owner;
  do not overlay interactive frames or forward events. The suffix has its own
  48-unit native target. RTL puts it at the logical trailing end.
- Keep this decoration/editor structural path stable when the suffix is updated
  or cleared, so removal does not replace the native editor. Default fields keep
  their existing sizing, appearance and events, with a passive decoration parent.
- Do not admit suffix/suffixText/prefix/accessory animation or native input-view
  hosting. No AppBar host, native view type, transport record or event is added.
- Add the exact slot admission/ownership amendment to ADR-0022 and its API audit
  before implementation. Independent tests must cover slot removal, retained
  editing state/identity, disjoint geometry, multiline, RTL, narrow width and
  native boundary taps. Native editor/control frames, rather than reserved text
  padding, establish disjoint interaction.

The owner separately approved this exact composition in the current chat before
implementation. ADR-0022 records the accepted ownership and representation. The
implementation keeps the sticker inside the compact pill without overlapping
native interaction frames. No further accessory/transport approval is inferred.
