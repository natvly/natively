# Native list tiles and sections

Status: Section accepted. ListTile host representation and compatibility
remain under review. The public shape was requested on 3 December 2026.

## Accepted Section boundary — 3 December 2026

The Section portion may proceed independently of the ListTile row host.
The explicit `ListView(children: ...)` list compiles prefix ranges for
top-level entries and resolves only the requested index into a header,
row or footer. Section creates no element or native view of its own.
`Section.builder` requires a finite count and a nonnullable row builder.
An optional section-local `findChildIndexCallback` follows the existing
ListView.builder contract. Group keys namespace local row keys. Existing
lazy viewport ownership covers scrolling, state, native identity and
measurement corrections across shifted indices.

A Section returned from ListView.builder would need to expand one item
index into a range before the viewport can find its offset. Calling its
builder to discover counts would defeat direct far seeks and bounded
materialization. A future API could expose counts and keys in a separate
random-access section descriptor. That is outside the index-to-one-slot
contract here. Nested sections could similarly be flattened when all
counts are known, but need a specified hierarchical key and group
appearance model before admission. This slice rejects both when requested.

### Accepted native heading projection

The optional `natively_<platform>_list_section_heading_version()` export
advertises version 1. When negotiated, an internal Boolean
`sectionHeading` property can reach only an existing `NativeParagraph`
root. An unset property or explicit false clears the heading trait. UIKit
updates its existing accessible paragraph's header trait. Android updates
the heading flag through AndroidX. Text, accessible name, other traits
and the existing native paragraph fitting are unchanged. The inner
native glyph view remains inaccessible as before. A custom header and
all footer content retain their own semantics.

Older or unknown native host capabilities omit the flag, leaving the
same section, row geometry and accessible plain text. The property uses
existing mutation records and has no measurement shape or view-type
change. UIKit and Android own accessibility. Dart supplies only the
direct header's intent.

### Section verification

The public fixture is `examples/counter/lib/section_acceptance_main.dart`.
Use `natively run -d <existing-device> --target lib/section_acceptance_main.dart`
in `examples/counter`. Activate **Alpha taps 0**, then **Grow and reorder**.
Alpha keeps its count and moves below Beta. The first heading is replaced with
a custom header retaining its own label. **Jump to distant rows** brings local
row 794 into the viewport. The `SECTION_BUILD` logs record requested indices.

| Check | iOS 26.4 on iPhone 17 Pro Max Simulator | Android 16 on Pixel 9 Pro emulator |
| --- | --- | --- |
| Mounted paragraphs | One accessible owner for the direct heading. Replacement and existing custom headers retain their own labels without a header trait. | Same. Compressed accessibility tree exposes one node per heading. |
| Reorder after activation | Both native UIButtons retained their object identity and Alpha kept its count. | Both native buttons retained their IDs and object identity. Beta moved from y=912 to y=600 physical pixels and Alpha moved from y=600 to y=1068. |
| Lazy range | 10 of 1,000 rows initially, then indices 794–809 on programmatic jump to 41,652 pt. | 9 of 1,000 rows initially, 13 after a swipe, then indices 794–809 on programmatic jump. |

The Dart suite `packages/natively/test/section_public_test.dart` also checks
older capability projection, a property-only clear, empty groups, group and
row keys, and placement errors. Host tests exercise Boolean and null property
mutations, rejected types and preservation of the label and accessibility
owner. Android host tests passed with API 27 and 34 via Robolectric. UIKit also
checks that the header trait is cleared when its physical paragraph is recycled.
The same Dart fixture also ran against the previous native host sources on
both platforms. The direct heading kept its single accessible label, the
heading trait was absent, and the viewport still built its first visible range.

## Public intent

`ListTile` describes an individual row with title, subtitle, leading and trailing content, enabled state and an optional tap callback. A tile can also appear outside a list. `Section` groups a header, footer and rows in the existing ListView. Its builder form has a finite item count. Section is a Natively extension.

## Existing owners inspected

- ListView and BoxScrollView already select the child delegate and physical scroll owner.
- SliverChildDelegate already supplies lazy indexed construction, child counts and keyed lookup.
- The lazy viewport already mounts, fits and retires visible rows. Section metadata belongs in its input delegate. A section must never require building all of its children to count them.
- The current Android Material Components 1.14.0 artifact contains ListItemLayout and ListItemCardView. Verify their public fitting, styling and activation on the existing host before selecting the concrete view.
- UIKit list content configurations supply native row content. Verify native highlight, activation and accessibility in the existing UIScrollView before admitting the host mapping. A content configuration by itself does not establish cell interaction.

## Proposed ownership

Keep one existing scroll viewport. Index headers, rows and footers individually. Supply group position to materialized rows and preserve logical section/row key identity when earlier sections change length. Structural layout provides constraints and positions. The native row measures and draws its contents and owns transient press state. Dart owns the action and enabled configuration. Add a negotiated native row representation only after the fitting and interaction probes pass. Do not create a nested native list per section.

### ListTile wire and compatibility proposal

The proposal uses one `NativeListTile` leaf with two possible native action
owners inside it. A content action is a native button when `onTap` is present,
a disabled button when the body is disabled, or static accessible content for a
row without an action. An actionable trailing control is a native sibling of
the iOS content button and a distinct child control of the Android card. Its
enabled state comes from its own `IconButton.onPressed`, including in a
non-tappable or disabled body. The card hierarchy must expose that child to
accessibility separately. Swift and Kotlin retain these physical controls
when the same row ID receives compatible updates. No selection state persists
after a tap. The existing scrolling view cancels native presses during a drag.

The optional `natively_<platform>_list_tile_version()` capability would
advertise version 1. One typed string property, `listTile`, on
`NativeListTile` would carry a strictly validated, versioned UTF-8 descriptor.
The existing native event registry would carry independent `onTap` and
`onTrailingTap` handlers for the tile ID. Each host would use the same native
factory to fit and mount the row. A proposed NATM version 30 batch would carry
the unchanged native context serial, a request ID, bounded logical width,
height limit and that same descriptor per record. The corresponding response
would report status, serial, width and height per ID. This follows existing
serial-checked, versioned measurements. The Dart layout node constrains and
positions the result. There is no batch of per-child frames, event in the
measurement response, new mutation opcode, or change to other NATM versions.

Descriptor fields would be version, direction, group position
(`standalone/single/first/middle/last`), nullable title and subtitle strings
with optional accessible names, nullable leading and trailing icon resources,
nullable trailing action label, row-action presence, row enabled state and
trailing-action enabled state. The icon resource is the existing resolved
platform glyph or SF Symbol. Tint and size follow the native profile. The
enclosing host uses its existing native environment and theme traits.

Proposed older-binary behavior is explicit capability detection with
`ListTile.isSupported(context)` and rejection before fit or mount if capability
is missing or unknown. Existing text/buttons can compose a caller-provided
fallback, but cannot provide this native row's grouped backgrounds, independent
activation and fitting on their own. Silent action loss and mixed per-property
fallbacks are unsuitable. On a current host, the proposed UIKit content and
control APIs are present from the supported iOS 16 floor, while Android
Material Components supplies the row classes on supported Android versions.
Current runtimes have been probed. Oldest supported runtime behavior and
grouped appearance still require verification before admission.

### Pinned Flutter ListTile audit

Source is Flutter 3.47.2 at framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, `material/list_tile.dart`.
This is a proposed admission list. No ListTile API is currently exported.

| Disposition | Pinned arguments and members |
| --- | --- |
| Proposed, bounded | `key`, `title`, `subtitle`, `leading`, `trailing`, `onTap`, `enabled`. |
| Deferred to native row style and theme | `isThreeLine`, `dense`, `visualDensity`, `shape`, `style`, `iconColor`, `textColor`, `titleTextStyle`, `subtitleTextStyle`, `leadingAndTrailingTextStyle`, `contentPadding`, `tileColor`, `horizontalTitleGap`, `minVerticalPadding`, `minLeadingWidth`, `minTileHeight`, `titleAlignment`, `divideTiles`. These require an explicit row-profile and fitting contract. |
| Deferred to native row selection | `selected`, `selectedColor`, `selectedTileColor`. Native press and activation remain transient in this slice. |
| Deferred to native row action, focus and feedback | `onLongPress`, `onFocusChange`, `focusNode`, `autofocus`, `enableFeedback`, `statesController`. |
| Not admitted | `internalAddSemanticForOnTap` because the native actionable role is part of the accessibility contract. `mouseCursor`, `focusColor`, `hoverColor` and `splashColor` have no approved common mapping to comparable native feedback. |

Title and subtitle would accept unstyled plain `Text` with optional
`semanticsLabel`. The platform owns default type, direction, color, wrapping
and scaling. An explicit `Text` style, line, scaler, direction or alignment
override must fail before projection. Passive leading/trailing content would be a
default-style adaptive `Icon` used decoratively. An action would be a
standard `IconButton` with a default-style adaptive icon with a nonempty
accessible name. Its independent `onPressed` is retained. Styles, tooltip,
focus/long-press/hover, selected variants and other explicit customization on
that projected button must fail before projection. Projected slot widgets are
descriptors with no independent elements. Slot keys, arbitrary widgets and
rich text are not admitted. The tile's own key controls row identity.

### Native comparisons to date

The iOS comparison used an inset-grouped `UITableViewCell` and a
`UIButton` with `UIListContentView` in an ordinary `UIScrollView`. In the
same 400 pt width, the reference and candidate both fit to 68.33 pt with the
table separator disabled and used 17 pt standard title type. Enabling the
table separator adds exactly 1 pt to the reference. At accessibility extra
large text both fit to 121 pt. The candidate had one body and one independent
trailing accessibility target. A separate actionable trailing button on a
static body activated independently. Drag cancelled the candidate's native
press and scrolled about 156 pt. Candidate trailing geometry mirrored with
forced RTL. Final group geometry and pressed drawing comparisons remain open.
[Apple UIListContentConfiguration](https://developer.apple.com/documentation/uikit/uilistcontentconfiguration-swift.struct)

The Android comparison used Android Material Components 1.14.0
`ListItemLayout` and a segmented `ListItemCardView` with an independent
button. At 3× density it fit to 44 dp for one line, 68 dp for two lines with
an accessory, and 60.7 dp for a disabled two-line row without an accessory.
Real input delivered one body activation, one trailing activation, zero
disabled activation, and a native cancel event on scroll without another tap.
[Material Components list documentation](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/List.md)

## Release checks

Audit the pinned Flutter ListTile surface and explicitly record supported slot content and older-host behavior before export. Test standalone rows, rows in sections, disabled taps, RTL, platform text sizing, both appearances and rows with a separate trailing action. Compare visible and pressed states with independent native references. Preserve geometry and callback identity on reuse. ListTile is not released by this proposal.
