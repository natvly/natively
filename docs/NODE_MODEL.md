# Node Model

## Purpose

Natively intentionally separates configuration, identity, layout, native desired state, and actual platform objects.

These concepts MUST NOT collapse into one universal node class.

## The five important identities

```text
Widget
Element
LayoutNode
NativeNode
PlatformObject
```

They are related but not equivalent.

## Widget

A Widget is immutable application configuration.

It answers:

```text
What does the developer currently want?
```

A Widget:

- has no native handle
- does not own layout geometry
- does not own platform objects
- may be short-lived across rebuilds

## Element

An Element is persistent framework identity.

It answers:

```text
What conceptual position/entity in the declarative application tree is this?
```

An Element owns:

- current Widget configuration
- parent/child framework relationship
- lifecycle
- key-based identity
- optional State
- invalidation state
- attachments to layout/native concepts

An Element does not directly call FFI.

## LayoutNode

A LayoutNode participates in structural layout.

It owns:

- constraints received during layout
- resolved size
- parent data
- child layout relationships
- layout invalidation

It does not own:

- UIKit/Android objects
- FFI transport
- platform callbacks

A Widget may produce no LayoutNode, one LayoutNode, or in advanced cases coordinate multiple layout concepts.

## NativeNode

A NativeNode is platform-neutral desired native state.

It answers:

```text
Which real native entity should exist, and what should its observable native properties be?
```

It may contain:

- `NativeNodeId`
- native semantic type
- platform-neutral properties
- event identities
- accessibility metadata
- resolved frame
- logical parent/child native relationship

It does not contain `UIView*`, `jobject`, Swift objects, or Kotlin objects.

## PlatformObject

A PlatformObject is the actual native host object.

Examples:

```text
UILabel
UIButton
UIView
UITextField
TextView
Button
ViewGroup
RecyclerView
```

It exists only in the native host.

The host registry maps:

```text
NativeNodeId -> PlatformObject
```

## Relationships are not one-to-one

### Layout-only widget

```text
Padding Widget
   |
   v
Padding Element
   |
   v
Padding LayoutNode
   |
   +--> NO NativeNode
   +--> NO PlatformObject
```

### Native leaf

```text
Text Widget
   |
   v
Text Element
   |
   +--> Text LayoutNode
   |
   +--> Text NativeNode
           |
           v
      UILabel/TextView
```

[ADR-0037](adr/0037-button-content-projection-and-native-fitting.md) approves a
narrow exception for an immediate TextButton plain-Text child: the parent selects
a configuration-only Element role before inflation. That actual Text retains
logical identity and inherited dependencies, with no LayoutNode, native ID or
frame. Compatible identity is preserved within the role; crossing to an ordinary
standalone Text uses replacement. This verified experimental exception is recorded
in the [implementation evidence](tasks/stage_2_text_button_evidence/README.md);
ordinary Text remains the native leaf shown above. No arbitrary subtree projection
is authorised.

### Parent-data widget

```text
Expanded Widget
   |
   v
Element/parent-data behaviour
   |
   +--> no native control
   +--> contributes FlexParentData
```

### Native subsystem widget

A lazy list may map one declarative construct to:

- one native list container
- multiple recycled platform cells
- only a bounded set of mounted Dart/native child entities

The architecture must not assume one Widget equals one native view.

## Virtual versus native nodes

Natively should avoid creating native views that exist only to express Dart layout.

Examples that are normally virtual:

- `Padding`
- `SizedBox`
- `Align`
- `Center`
- `Expanded`
- `Flexible`
- `Positioned`

Examples that normally have native presence:

- `Text`
- `Button`
- `TextField`
- `Switch`
- `Image`

Conditional/composed widgets require explicit rules.

## Container rule

`Container` is primarily composition, not a guaranteed native view.

Conceptually it can compose:

```text
constraints
padding
alignment
decoration
child
```

If it only affects layout, no native platform object is required.

If it introduces platform-visible decoration, clipping, hit testing, transform, or semantics that require a native layer/view, the native-model adapter may materialise an appropriate NativeNode.

This decision must be deterministic and tested.

## Materialisation boundary

The act of turning declarative/layout concepts into NativeNodes is called native materialisation.

Native materialisation happens after framework semantics are known and before mutation diffing.

It must not be implemented independently inside each transport.

## Native hierarchy depth

Natively should minimise unnecessary platform views.

Reasons:

- lower native tree complexity
- lower memory overhead
- fewer frame/property mutations
- clearer hit testing
- easier platform debugging

But eliminating a view must never change semantics.

Correctness beats flattening.

## Native identity stability

If a compatible Element continues to represent the same conceptual native control, preserve its `NativeNodeId` and PlatformObject where possible.

Property changes should usually result in mutation, not recreation.

## Parent data

Parent-specific layout metadata belongs to the layout relationship.

Examples:

```text
FlexParentData
StackParentData
```

It does not belong in Widget-global maps or NativeNode state.

## Z-order

Z-order is determined by the materialised native hierarchy plus explicit stacking semantics.

Virtual layout nodes do not themselves create native stacking contexts.

Any feature that requires a new stacking/clipping/compositing boundary must document when a NativeNode is materialised.

## Hit testing

Native controls use native hit testing by default.

Layout-only virtual nodes have no native hit target.

If a virtual widget introduces gesture behaviour, semantics, clipping, or pointer interception, Natively must deliberately decide whether to:

- materialise a native interaction surface
- attach behaviour to an existing descendant/ancestor platform object
- declare the combination unsupported

Do not invent invisible views casually.

## Accessibility

Native leaf controls retain platform-native accessibility where possible.

Virtual layout nodes do not automatically create accessibility nodes.

Semantic wrappers may affect native accessibility materialisation and require dedicated specification.

## Invariants

- Widget configuration is never used as persistent native identity.
- Element identity is not a platform pointer.
- LayoutNode never imports transport/platform code.
- NativeNode never stores platform objects.
- PlatformObject never owns Dart Element lifecycle.
- A missing NativeNode for a layout-only widget is valid.
- Native hierarchy flattening may not change observable semantics.

## Native presentation roots

ADR-0023's presentation boundary uses the existing `NativeTreeSnapshot` registry.
`rootId` still identifies the single application root. `presentationRootIds`
explicitly declares content roots whose parent edge belongs to a native navigation
presentation rather than an ordinary native view. These nodes have null `parentId`
and cannot appear in an ordinary parent's children. Every other node must remain
reachable through ordinary children from either the application root or a declared
presentation root. Missing roots, cycles and undeclared detached nodes remain errors.

Declaration is snapshot metadata, not a prepare command or proof of native release.
Navigation retains outgoing content until native release; only then may normal
snapshot removal produce deletion mutations. The existing differ creates and
updates each subtree normally without inventing application-to-route child edges.
The materializer must populate these declarations from its presentation boundaries;
there is still one element tree, registry, materializer and mutation pipeline.

## Hosted native slot roots — ADR-0045

An AppBar composed subtree is an ordinary native presentation root, independently
registered exactly once. It is associated by ID with a frameless leading/action
item or compact title slot, rather than inserted as a structural AppBar child.
The slot wrapper is private native implementation. Application Elements mount
through ordinary reconciliation even before a native offer; native descendants
are published after the first positive allocation. No zero-size substitute
layout is performed for the initial reservation. The same Element/LayoutNode
tree provides preferred and final geometry. Only final local frames materialize.

Compatible keys/types preserve State, root and native control identity. Hidden
search/overflow representation retains the tree and last valid allocation;
explicit removal unmounts/unregisters/releases normally. Root attachment changes
reset native bounds deduplication. No additional navigation or lifecycle owner is
introduced. Native graph validation rejects duplicate roots, ordinary-parent
attachment, incompatible role and interactive descendants before effects.
See [ADR-0045](adr/0045-native-subtree-hosting-for-appbar-composition.md).

### Image presence (ADR-0048)

Image is a stateful composition with an ordinary retained private UIView source
proxy and an optional passive UIImageView pixels leaf. A builder can replace the
leaf with an ordinary subtree while the source remains mounted. Immutable source
and owner descriptors belong to native nodes; platform loader identity and decoded
objects remain native host state. Tokens use the existing non-reusing root ID
allocator. The pixels leaf is structurally childless and cannot register input.
No new mutation opcode, transport, host or reconciliation identity rule is added.

### Supplementary AppBar properties (approved 7 November 2026)

Existing AppBar nodes admit optional `iosLeadingSupplementsBackButton: bool` and
`iosBackButtonTitle: String` with AppBar-content capability 2. Their absence clears
to the native default. They add no native node kind, mutation opcode or navigation
owner. See the [bounded contract](tasks/app_bar_supplementary_content_2026-11-07/README.md).

### Decorative native Back indicator (approved 7 November 2026)

Existing AppBar nodes admit optional iosBackIndicatorText: String with existing
AppBar-content capability 4, including capabilities 1–3. It belongs to the current
route's native appearance, independently of the predecessor's title/history.
Absence restores the owned native configuration; empty text requests arrow only.
There is no new node, transport, mutation or navigation owner. UIKit owns fitting,
interaction and accessibility; the text is decorative and is not announced.
See [ADR-0041](adr/0041-appbar-leading-and-native-up-navigation.md).

### Stretchable decoration image (approved bounded admission)

The existing decoration node optionally carries `imageCenterSlice`, a four-double
`left,top,right,bottom` string in source logical coordinates; absent/null retains
ordinary image painting. Existing native decoration state owns the retained value,
source dimensions, fixed-cap validation and nine-grid painting. It introduces no
native node or identity boundary. The final batch configuration is validated before
application. [Contract](tasks/stretchable_image_decoration_2026-11-07/README.md).

The approved TextWithTrailing extension composes a retained read-only native text
view body and passive trailing subtree. Its paragraph request composes the existing
text measurement key with alignment, direction and native metric identity; cached
results retain final-line geometry. No native node kind or mutation is added.
Native shaping remains in the existing measurement owner; structural positions
remain in layout. See [trailing-text contract](tasks/trailing_text_layout_2026-11-07/README.md).

### Passive native paragraphs (approved 8 November 2026)

Ordinary Text/Text.rich materialize one retained NativeParagraph leaf, not a
structural container. Its bounded allocation root contains one passive native
text child; that child is not a Dart node or an accessibility stop. The same
Element/root/child survives plain/rich, wrapping, line caps and overflow changes.
Resolved text/runs, alignment/direction, textSoftWrap, textOverflow (0/clip,
1/fade,2/ellipsis,3/visible) and maxLines use existing property mutations. Removing
an override publishes the resolved inherited/default value or the normal clear.
Native paragraph measurement reuses NATM/NATR v25 kind6; capability2 admits all
modes, while clip requests remain compatible with capability1. There is no new
mutation opcode, transport or editing/scroll owner. See ADR-0012 and the
[accepted contract](tasks/native_text_line_limits_2026-11-08/TEXT_CONTRACT_DECISION.md#c-accepted-bounded-overflow-production-amendment).
