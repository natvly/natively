# Native list tiles and sections

Status: Section accepted. Direct grouped ownership and the existing ListView
entry point are accepted for integration.

## Projected ListTile icon color

UIKit ListTile capability 11 and Android capability 8 carry the same
optional semantic foreground resolved by a standalone decorative Icon.
Explicit Icon options continue through normal child composition. A
projected plain icon resolves the enclosing ColorScheme.onSurface;
without one UIKit or Material supplies its native tint. The row's fit and
mount use the same descriptor. Earlier hosts receive the original icon
records and keep their original projected tint.

A trailing IconButton with an effective component style uses the existing
live trailing child where live slots are supported. This preserves the
button's style, native interaction, accessibility and independent action
when component styling is applied or cleared. The canonical button uses its
tooltip or, when omitted, the projected glyph's accessibility label.
Unstyled default buttons keep the native accessory. Hosts without live
slots keep the pre-existing mapping for an otherwise projectable button.
Plain icons never
read IconButtonTheme. A general inherited IconTheme remains separate.

## Grouped list background ownership

The grouped viewport resolves `ThemeData.groupedListTheme.backgroundColor`
first, then the nearest explicitly supplied enclosing Scaffold background,
then `ThemeData.backgroundColor` or `ColorScheme.surface`. If these are absent,
the platform supplies its adaptive grouped background. A local Theme that
omits the component inherits it. An explicitly empty GroupedListThemeData
clears that inherited component and resumes normal surface resolution.
The grouped appearance is a Natively extension.

If the enclosing Scaffold has already painted the inherited translucent
surface, the list exposes that paint through its transparent canvas.

UIKit ListTile capability 10 extends the existing grouped canvas property
to accept an ARGB value. With horizontal list padding, the existing
viewport wrapper paints the entire canvas and the native table is
transparent while the override is active, so translucent fills composite
once. Without that wrapper the table paints directly. Clearing restores the
adaptive wrapper and the table's original adaptive color. UIKit owns
all card, separator, header, selection and inset behavior. Earlier UIKit
binaries retain their adaptive grouped surfaces.

Android projects the resolved background through the existing viewport
color property. Its existing Material canvas supplies the fallback.
Material continues to own cards, selection and native feedback.

## Standard AppBar top association

On iOS 26 and later, the optional UIKit grouped AppBar capability 1
admits a direct, active grouped table as the sole primary scroll of an
ordinary page with a standard controller-managed AppBar. This includes
the selected Scaffold in an application-owned IndexedStack. The existing
route and its navigation item own the top edge, using the existing
`contentScrollView` association. UIKit adjusts the resting top inset and
owns scroll-edge interaction and motion. The table retains its native
view, grouped content, identity, offset and indicator. Scaffold keeps
its existing measured footer supplement when the page also has a
standalone floating NavigationBar.

Grouped table use in paired panes, sheets, detached Search results,
AppBar Search, nonstandard titles or alongside competing scrolls keeps its
previous geometry. The existing v9 body and inset policy applies if the
grouped AppBar capability is absent or unrecognized. The table leaves
the route association when it stops being the active candidate.
UIKit ListTile version exports, row fields, indicator insets and tab
scroll nomination are unchanged by this admission.

## Standalone grouped scroll indicator

The independent grouped indicator capability 1 supports the existing
native vertical scroll indicator on iOS 26 and later. When an eligible
standalone grouped viewport extends beneath its floating footer, UIKit's
automatic adjustment covers the system edge. Its sibling footer is
outside that automatic contribution. Dart sends only the existing
measured footer supplement above the system bottom inset to
`verticalScrollIndicatorInsets.bottom`. Authored content padding only
changes content and keeps its existing semantics. Clearing the supplement
restores the native zero override. UIKit owns indicator layout, travel,
bounce, visibility and thumb interaction. Older hosts keep their
existing track and scroll content geometry.

## Ordinary lazy scroll indicator under a standalone footer

For an ordinary vertical lazy viewport with a native scrollbar, the
Scaffold already resolves the part of its floating footer outside the
scroll owner's automatic adjustment. The lazy viewport projects that
clearance to the bottom edge of the UIKit indicator. When the tab
controller physically hosts the scroll, the existing clearance is zero
and UIKit controls the whole track. Content padding, scroll range and
gesture ownership continue to follow the existing layout contract.

This uses an independent optional host capability. A host without it
continues to draw its existing indicator. A nested Scaffold that inherits
its footer must also invalidate the enclosing footer owner's geometry
when its primary scroll mounts or retires, including after asynchronous
content replaces a loading state.

## Ordinary standalone grouped viewport

UIKit ListTile capability 9 includes capability 8. On iOS 26 and later,
an eligible direct grouped ListView can use the same standalone floating
Scaffold body viewport as an ordinary primary scroll. The grouped table
stays in its canonical body hierarchy and outside the paired tab,
Search and hosted-pane scroll associations.

When the grouped table takes that full body viewport, UIKit applies its
system safe-area insets with `contentInsetAdjustmentBehavior = .always`.
The same table keeps authored list insets. The Scaffold contributes only
the remainder of the existing measured resting footer clearance above
the system bottom inset. Physical system edges are consumed for grouped
descendants without moving the grouped canvas into the safe rectangle.
The host enables the retained table's policy before expanding its viewport.
UIKit can then track the rest position while the outgoing AppBar's safe area
gives way to the selected branch's safe area.
When an inactive branch still shares that viewport and obstruction it
keeps its prior inset mode and supplement. Retirement restores the
existing bounded table and manual inset mode. UIKit owns physical offsets,
clamping, bounce and selection throughout. Older runtimes and hosts keep
the existing grouped geometry.

## Android grouped passive leading

Android ListTile capability 6 includes capability 5 and accepts the
existing composed-leading size record in segment positions 1 through 4.
Dart mounts the leading subtree under the existing keyed row and uses its
layout size in the fit and mount descriptor. The same Material card and
leading container own positioning, group chrome and row interaction.
Older binaries keep their existing ordinary and grouped mappings. Dart
checks the new feature before asking the host to fit a composed grouped
row. The iOS table descriptor is unchanged by this amendment.

## Accepted direct grouped entry point — 3 December 2026

Use the existing `ListView(children: [Section(children: [ListTile(...)])])`
constructor. The presence of a direct ListTile requests grouped
presentation. Every top-level entry must then be a direct Section, each
declared row a ListTile, and headers/footers unstyled plain Text. Builder
sections and mixed rows remain supported in their existing generic lists.
Mixing a ListTile with arbitrary widgets or builder sections rejects the
declaration before replacing the mounted viewport. Keys remain scoped to
sections, and unkeyed entries use their position.

On iOS, the initial empty generic viewport can become a grouped table
when direct rows arrive. Once grouped, an empty direct declaration keeps
that table mounted. An intentional change to ordinary children then
replaces the physical viewport. Native content offsets are scoped to
the current viewport. There is no Dart replay across physical owners.
Retained grouped rows keep their IDs across updates and the platform
owns the numeric offset and its clamping. Android keeps the same lazy
scroll view and toggles grouped presentation only while direct grouped
rows are present.

The grouped iOS viewport owns its scrollbar. Standard AppBar top association
is separately negotiated as described above. A header or footer title
change uses UIKit's section refresh. A compatible row-only content
change keeps the row's native cell when UIKit reconfigures it.

The iOS grouped path requires a bounded, forward vertical viewport and
admits an explicit ScrollController. Custom cache extent, content padding,
shrink-wrap, fixed extent, reverse mode, primary opt-in, end following
or explicit non-manual keyboard dismissal rejects a grouped declaration
before replacement. Android keeps its controller and existing lazy scroll
options with grouped rows, subject to forward vertical ordering and native
row fitting. Generic lists preserve all existing options.

The iOS controller attaches to the mounted table position. UIKit supplies
the offset and maximum extent from its content size, bounds and adjusted
content inset. The table reports those two logical doubles with the
`groupedListScroll` event after an accepted layout or a native scroll, up to
display cadence. The initial offset waits for native metrics. Insets and
self-sizing estimates remain UIKit's responsibility. Programmatic movement
uses the existing acknowledged `SCROLL_TO` record, five curves, duration
and `scrollAnimationEnd` completion. The existing Swift display-link
animator writes the target scroll view through callbacks. A real touch
cancels it without replacing the recognizers that own selection or drag.
Table data never enters the generic lazy-destination or offset-correction
paths. Detach settles the current future. A replacement owner attaches a
new position and applies the controller's initial offset per its existing
contract.

The platform hosts own grouped presentation and native press cancellation.
The iOS mapping (capability class C) is one real
`UITableView(style: .insetGrouped)` per mounted list, including its canvas,
headers, footers, fitting, cell reuse, selection and scrolling. On Android
(class B), use the existing lazy viewport and the Material list row and
card owners, with the grouped presentation scoped to this entry point.
Android retains the existing Dart layout engine for row positions and native
fitting for the Material leaf. The capability does not activate grouped
appearance or detached iOS rows in arbitrary `ListView` declarations.

The widgets module validates viewport and slot intent. On iOS the
application's descriptor snapshot comprises one bounded UTF-8
`groupedList` string property on `NativeGroupedList`, through the existing
ordinary acknowledged mutation. Its JSON envelope is
`[1, rtl, [[sectionID, header, footer, [[rowID, fields], …]], …]]`.
IDs are positive transport-local integers, with row IDs unique across
the table and section IDs unique among sections. Each row carries the
existing version-1 ListTile descriptor fields with the ungrouped position
sentinel. Header and footer carry only plain title text. UIKit installs the
descriptors locally; its data source never calls Dart for cells or sizes.
UIKit supplies its own row selection, accessory placement and native
button actions. An actionable trailing icon uses a dedicated stock UIKit
button installed through `UITableViewCell.accessoryView` so its individual
icon, accessible name and enabled state are retained. Decorative trailing
icons use a passive native accessory view.

There is no new opcode or iOS measurement request. The encoding limit is
the existing native string limit of 65,535 UTF-8 bytes. The iOS host
validates version, field types, identity uniqueness and complete descriptor
shape before mutation effects. The existing event registration
`groupedListAction` carries one byte for action (0 row, 1 accessory)
and a four-byte little-endian row ID. UIKit emits on its UI thread only
after an actual action; the ordinary event bridge copies the payload and
contains Dart callback errors. Swift resolves the stable ID from its
installed data source. Dart resolves callbacks for the mounted ID and
checks the action is still enabled. Neither host replays Dart scroll
offset or transient selection into UIKit.

The existing optional `natively_<platform>_list_tile_version()` symbol
uses value 3 for the iOS table mapping and 2 for the Android Material
mapping (including NATM/NATR 30). The adapter checks the platform as well
as the version, so earlier iOS prototypes advertising 1 or 2 never
receive the new view. `ListTile.isSupported(context)` exposes
this negotiated boundary. Earlier hosts preserve the ordinary list and
Section path. A caller may choose a fallback up front. The framework
does not silently drop row actions or substitute the detached prototype.

Before public admission, verify descriptor validation and stable callback
routing, an unchanged regular ListView, and the complete Dart grouped
example against independently constructed native references on iOS and
Android. Verify actual interaction, empty/reordered groups, viewport
identity and current system traits. Also verify older-host negotiation.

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

## Existing owners inspected

- ListView and BoxScrollView already select the child delegate and physical scroll owner.
- SliverChildDelegate already supplies lazy indexed construction, child counts and keyed lookup.
- The lazy viewport already mounts, fits and retires visible rows. Section metadata belongs in its input delegate. A section must never require building all of its children to count them.
- The current Android Material Components 1.14.0 artifact contains ListItemLayout and ListItemCardView. Verify their public fitting, styling and activation on the existing host before selecting the concrete view.
- UIKit list content configurations supply native row content. Verify native highlight, activation and accessibility in the existing UIScrollView before admitting the host mapping. A content configuration by itself does not establish cell interaction.

### Pinned Flutter ListTile audit

Source is Flutter 3.47.2 at framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, `material/list_tile.dart`.
The rows are direct declarations in an eligible grouped ListView.

| Disposition | Pinned arguments and members |
| --- | --- |
| Direct grouped rows | `key`, `title`, `subtitle`, `leading`, `trailing`, `onTap`, `enabled`. |
| Native style capability | `minVerticalPadding`, `minTileHeight`. Explicit glyph fields from a title or subtitle `Text.style` also project into the native factory. |
| Deferred to native row style and theme | `isThreeLine`, `dense`, `visualDensity`, `shape`, `style`, `iconColor`, `textColor`, `titleTextStyle`, `subtitleTextStyle`, `leadingAndTrailingTextStyle`, `contentPadding`, `tileColor`, `horizontalTitleGap`, `minLeadingWidth`, `titleAlignment`, `divideTiles`. These require explicit row or theme mappings. |
| Deferred to native row selection | `selected`, `selectedColor`, `selectedTileColor`. Native press and activation remain transient in this slice. |
| Deferred to native row action, focus and feedback | `onLongPress`, `onFocusChange`, `focusNode`, `autofocus`, `enableFeedback`, `statesController`. |
| Not admitted | `internalAddSemanticForOnTap` because the native actionable role is part of the accessibility contract. `mouseCursor`, `focusColor`, `hoverColor` and `splashColor` have no approved common mapping to comparable native feedback. |

Title and subtitle accept plain `Text` with optional
`semanticsLabel`. The platform owns default type, direction, color, wrapping
and scaling. On compatible hosts, the author can override glyph fields in
`Text.style`. Explicit line, scaler, direction, overflow or alignment
overrides remain outside this projection. Passive leading and trailing content uses a
default-style adaptive `Icon` used decoratively. An action would be a
standard `IconButton` with a default-style adaptive icon with a nonempty
accessible name. Its independent `onPressed` is retained. Styles, tooltip,
focus/long-press/hover, selected variants and other explicit customization on
that projected button must fail before projection. Projected slot widgets are
descriptors with no independent elements. Slot keys, arbitrary widgets and
rich text are not admitted. The tile's own key controls row identity.

### Pinned ListView compatibility

The Flutter 3.47.2 `widgets/scroll_view.dart` comparison used the same
revision. Flutter has no Section-list classification. None of ListView's
public constructors changed here. Ordinary lists retain the existing
semantics for key, axis, reverse, controller, primary, shrinkWrap,
padding, itemExtent, cacheExtent, keyboard dismissal, children,
childrenDelegate, itemBuilder, separatorBuilder and the child/item key
lookup callbacks. Natively continues to require a finite builder
`itemCount` and finite custom delegate. Its `keepsEndVisible` is a
Natively extension.

Flutter's physics, prototypeItem, itemExtentBuilder, addAutomaticKeepAlives,
addRepaintBoundaries, addSemanticIndexes, scrollCacheExtent,
semanticChildCount, dragStartBehavior, restorationId, clipBehavior and
hitTestBehavior remain outside Natively's admitted ListView surface. The
Flutter sliver `buildChildLayout` and diagnostic extension points do not
define Natively's layout or native interaction contract. Grouped-view
admission further restricts the iOS arguments specified above.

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

## Why UIKit owns the grouped table

The detached iOS row could match content fitting. It could only approximate
table-owned drawing, grouping and interactions. In a stock iOS 26.4
`UITableView(.insetGrouped)`, the cells' default background configurations
reported zero corner radius while the table drew a rounded outer contour
across each section. The table adds separator geometry to its cells and owns
the placement of the first and subsequent section headers and footers.
The reference held press sampled RGB 209/209/214 in light appearance.
Separately composed row controls sampled RGB 229/229/234 at the same point
before attempting an explicit color override. Standalone configuration is
insufficient for the required platform-owned UIKit rendering.

A locally available descriptor snapshot was verified before integration.
The data source uses stable IDs and lets UIKit create, measure and reuse
cells. The generic Natively lazy-range preparation can prepare only a
Dart-owned layout range. It cannot predict a UITableView's immediate
self-sizing cell requests, and UIKit may need a cell before it calls the
prefetch delegate. A separate data-only indexed contract could supply
descriptors without running an arbitrary Widget builder ahead of time.
[UIKit prefetch contract](https://developer.apple.com/documentation/uikit/uitableviewdatasourceprefetching/tableview%28_%3Aprefetchrowsat%3A%29?changes=_1)

### Disposable UIKit visual comparison

On the iPhone 17 Pro Max simulator with iOS 26.4, the independent table data
source and the local-descriptor table used the same content and viewport.
Each comparison covered 3,468,960 RGB pixels in the scroll area, including
the space below the footer. Light appearance, a live change to dark,
accessibility-extra-large text, RTL, and a real held press each had zero
different pixels. Both held-press samples at the first row's center were
RGB 209/209/214. This establishes the native ownership candidate's result
within the measured fixtures.

### Disposable UIKit interaction and reuse

Native input selected and then deselected the enabled row. The accessory
activated independently on tappable, passive and disabled bodies. A drag
changed the first visible row without activating either action. XCTest
found the accessory as a separate accessible control. Spoken VoiceOver
behavior and earlier iOS versions remain unverified.

The long fixture held 1,003 local row descriptors. A normal launch
requested 11 distinct cells at the first measured frame and 32 in total
after a native jump to row 800. The jump made row 800 hittable and left
part of row 799 visible above it. Rows were requested immediately without
prefetch. Full XCTest accessibility traversal exercised all 1,003
descriptors, so the native table cannot promise a fixed number of cell
requests for all consumers. Reconfiguring row 800 kept its physical cell
and changed the visible title. Inserting above the viewport kept the
normal-run offset within 0.001 pt and changed the first visible identity
from row 799 to row 798. This is UIKit's observed behavior. Preserving a
particular visible key across insertion would be an additional public
scroll contract.

## Ordinary row and leading composition work — 3 December 2026

The ordinary `ListTile` is an independently mounted native row. It can
appear alone, in explicit or builder lists, and below normal widget wrappers.
Its outer geometry and keys stay in the existing Dart tree. A directly
grouped declaration made of projected rows retains its existing UIKit
table or segmented Material owner.

On ordinary rows the first composition slice admits a live passive
`leading` subtree. Normal Element reconciliation, inherited dependencies,
image loading and child layout remain in their existing modules. The row
provides finite width constraints, fits the child once for its preferred
size and sends that size with the existing native intrinsic request. The
platform places the slot and owns the native row's typography, enabled
state, press and accessory actions. The child is mounted once under the
native slot container and gets only local Dart frames. An explicitly sized
60-point avatar retains its preferred size where it fits. Flutter's pinned
Material render object caps the standard leading slot at 56 logical pixels.

Optional `natively_<platform>_list_tile_version()` value 4 admits ordinary
rows. iOS value 3 and Android value 2 retain the existing grouped behavior.
The same NATM/NATR 30 envelope carries version-1 position-zero ordinary
descriptors or version-3 descriptors with a finite leading size. The latter
has one ordinary child edge. The old version-2 Android section label stands.
An older host never receives ordinary placement records or a composed slot.
`ListTile.isSupported(context)` keeps its grouped meaning. The ordinary
capability can be queried with `ListTile.isStandaloneSupported(context)`.

UIKit uses the public fixed-size `UICellAccessory.customView` on a
`UICollectionViewListCell`. An image-layout-guide probe shrank a
60-point image to 22 points at accessibility-extra-large. The public
fixed-view accessory kept the 60-point geometry. The table-specific
grouped presentation stays with its real table.

### UIKit attached-row candidate under evaluation

At a matched 400-point width, the detached cell placed the leading
accessory at x=20 in LTR and x=332 in RTL. A stock cell in a plain
collection placed it at x=16 and x=324 respectively. Matching the
published cell margins, safe-area flags and content configuration did
not change the detached positions. An independently scrolled stock
collection and a single-item collection retained under an outer scroll
view produced identical row, leading and text frames in LTR, RTL, and
accessibility-extra-large. UIKit delivered independent selection and
trailing actions, and a drag beginning on the row scrolled the ancestor
without selecting the cell.

The approved candidate gives each mounted ordinary UIKit tile a
non-scrolling, one-item plain collection. Its local data source reads
only the descriptor already committed by Dart. UIKit supplies cell
appearance, fitting, accessible cell semantics and input. The existing
outer viewport retains the scroll offset, pan, indicator, controller and
lazy identity. The local collection declines accessibility-scroll
actions so they reach the outer viewport. The live leading association,
the native grouped table and the approved wire format are unchanged.

A shared plain collection would reuse cells across all rows. Adopting it
in the generic lazy viewport would require a new native delegate and
ownership contract for counts, estimates, wrapped children and layout
publication. The local collection instead allocates one native
collection per mounted tile. Its allocation lifetime is bounded by the
existing prepared window, and the row retains one cell during retained
updates. Review of this candidate requires native frame and layout cost
measurements during rapid scrolling, image reuse evidence, stock row
appearance and input, accessibility-scroll ownership and real Chat
validation. The evaluation does not admit the public SDK by itself.

Paired simulator runs used six drags on each of two runs per variant,
with the same viewport, 100 rows and avatar bytes. Reusing one detached
UIKit collection for fitting cut inclusive fitting time from 196.8 to
104.6 ms over 101 calls. In the follow-up run the prototype recorded
40 of 1,827 moving display-link intervals above 25 ms, versus 2 of
1,863 for the shared stock list. These are callback intervals. Peak
mounts were 25 prototype tiles and 26 stock cells. The prototype released
every detached tile. It created 80 and 82 image objects on the two warm
runs, while the stock list reused one image each time. The ordinary
UIKit candidate remains under review with these costs. This evaluation
did not change the grouped table or ship a capability update.

Removing image work did not eliminate the scroll gap. A paired solid
60-point leading view produced 33 of 1,839 intervals above 25 ms in
Natively and 1 of 1,858 in stock UIKit. A paired predecoded fixture
shared one image per process and produced 34 of 1,808 versus 0 of
1,852. The platform's bundled asset cache already shares immutable
resources. The remote loader can reuse HTTP response bytes, then creates
a UIImage for each native decoration state. Sharing remote images can
reduce that work. The remaining gap calls for isolating native fitting,
row mounting and lazy publication costs within the same framework
viewport before attributing the difference to collection ownership.

The same-viewport check used comparable ordinary Dart rows and an identical
predecoded image in both arms. It recorded 9 of 1,813 slow moving callback
intervals in the ordinary arm and 33 of 1,814 in the tile arm. Native insertion
took 29.6 and 273.7 ms respectively across similar operation counts. Reusing
the already measured cell height preserved appearance but left 266.6 ms of
forced pre-insert child layout in the tile arm. Laying out immediately after
attachment had a similar cost.

When ordinary windowed cells used UIKit's scheduled layout, repeat totals
for native insertion fell from 315.5 to 62.3 ms, and wire application fell
from 668.3 to 354.5 ms. The same run still recorded 35 of 1,809 slow intervals,
against 7 of 1,821 for the ordinary Dart rows and 0 of 1,845 for the shared
stock collection. The platform's window traversal still had to lay out each
local collection. The scheduling experiment remains outside production.
It preserved the sampled stock rendering and row interactions.
Synchronous visible-range readiness remains a separate verification
requirement.

Android uses the standard Material list card and an actual native child
slot. The passive host and an independent native leading ImageView had
identical row, leading and title frames in LTR and RTL. The standard and
segmented styles share the same native fitting and pressed policies,
with different published MDC background selectors.

Interactive leading, arbitrary title/subtitle/trailing widgets, and
live composed slots inside the existing grouped UIKit table remain
implementation work. This amendment makes no claim that UIKit or Android
intrinsically disallow those cases. Verified admission will identify the
actual constraints and measurements for this slice.

## Accepted shared plain UIKit owner — 3 December 2026

Select a single plain `UICollectionView` internally when a finite ordinary
`ListView` mounts in a forward, bounded vertical viewport with compatible
scroll properties. The decision uses the viewport declaration and host
capability before invoking any row builder. Empty, mixed, and wrapped
rows can therefore update the same owner. No widget, constructor, Section
or app opt-in is added. An eligible direct grouped declaration still uses
the accepted inset-grouped table. Standalone tiles and ordinary viewports
outside the shared mapping keep the real platform row evaluated above.
Android keeps its existing Material and lazy-scroll owners. Ordinary
placement will require its own verified capability on each platform.

The initial shared mapping covers ordinary direct and builder viewports,
including an explicit ScrollController, ordinary safe-area or explicit
padding and variable extents. Fixed item extent and nondefault cache
extent keep the generic owner until their native estimate and demand
mappings are verified. In particular assess
horizontal and reverse geometry, shrink-wrap, primary scroll under AppBar,
end-following, cache settings and keyboard dismissal. Existing ordinary
ListView input stays valid through the generic owner with an actual native
tile. For a mounted list, changes within the shared mapping retain its
position, viewport identity and eligible keyed rows, including count zero.
If the declaration explicitly changes the physical owner, use the existing
controller detach, completion and initial-offset-on-attach contract.

### Extents, count and demand

- **UIKit owns** the collection layout, native offset and inset mapping,
  content extent and estimates, pan, deceleration, indicator, accessibility
  scrolling, cell reuse, selection and cancellation. The authoritative
  logical metrics come from this collection's offset, adjusted insets,
  bounds and current content size, as on the grouped table. Expose those
  metrics as they change. Expect an estimated maximum until measurements
  settle. A visible row is located by index and actual collection layout
  attributes. Do not translate its native offset into a Dart-estimated
  position or replay Dart offsets during an interaction.
- **Dart owns** the delegate, logical row indices, the finite count, widget
  and State identity, and existing structural layout and native intrinsic
  fitting of each built row under its current width. A fixed item extent
  supplies the established tight constraint. Variable extents use measured
  row allocations for committed entries, with estimated slots for unknown
  sizes. UIKit applies those inputs to its layout. Verify that changes to
  earlier rows, rotation, and Dynamic Type preserve or clamp the visible
  anchor under the platform contract without a second offset owner.
- **Natively owns** translating UIKit visible and prefetch index demand into
  the existing lazy delegate's bounded mount and retention work, validating
  the row snapshot and applying the ordinary acknowledged mutations. A
  collection data-source call reads the accepted local records only. UIKit
  prefetch is advisory and can miss an item. Include actual visible demand,
  and fill the Dart cache according to the admitted viewport configuration.
  Keep mounted State and focus using existing lazy retention rules. See
  [UIKit collection prefetching](https://developer.apple.com/documentation/uikit/uicollectionviewdatasourceprefetching)
  and [collection layout attributes](https://developer.apple.com/documentation/uikit/uicollectionviewlayout/layoutattributesforelements(in:)).

The current `ListView.builder` requires an `itemCount`, and `ListView.custom`
rejects an unknown count. Preserve that existing boundary in this slice.
A finite delegate can return null for an individual index. Natively skips
that row today, so represent an explicitly built empty slot distinctly
from an index whose builder has never run. Preserve later indices and the
existing allocation for an empty slot. The current strategy can still
allocate an estimated or fixed extent to an index without an Element.
Compare that case and zero-extent authored rows before admission. For a
later unknown-count slice, Dart would own a bounded contiguous discovery
frontier and the end-of-data decision. UIKit would own offsets and
demand within the published frontier. Near-tail demand would extend it through ordinary
commits until Dart observes the end. That work must establish how a
provisional maximum, out-of-frontier jumps and animate-to-end behave
before accepting unknown counts. The finite slice sends no fictional count
or extent for that case.

### Row ownership and reuse

A tile that is the sole native root and occupies the full admitted row
allocation can present its descriptor and live leading subtree through
the enclosing stock collection cell. Transparent Dart wrappers and
State remain the row's elements. An inset or painted wrapper, a native
interaction owner, or multiple native roots requires a generic host cell
containing the intact committed native subtree and its original local
geometry. A tile inside such a wrapper uses its actual local UIKit row.
Only the outer view scrolls. The probe demonstrated this distinction for
both a transparent wrapper with a live leading view and a painted wrapper
whose child needed the existing local row. Retain the Flutter-style
wrapper and its hit-testing, clipping and semantics, including where a
wrapper has no standalone native view.

The existing lazy Element and key reconciliation owns logical membership.
Reuse changes a physical cell binding, not a logical State or callback
registration. The host clears prior content, actions, accessibility,
highlight and leading associations before rebinding. A retained row's
native roots and its child slot keep their canonical identities, even when
UIKit supplies a different cell. A deleted row loses its native and action
association with the normal removal. For keyed reorders at a retained
count, UIKit moves the actual collection cells in a native batch. This
keeps a retained first responder in its window while the row changes
index, including when the row heights change. Dispatch body and trailing actions
through the live tile's existing registrations and ensure an old binder
cannot activate a replacement row. Test repeat selection, drag-cancel,
keyboard and VoiceOver activation, and mixed ordinary control input.

### Programmatic movement and first displayed content

Reuse the existing ScrollPosition and native controller contracts. A
`jumpTo` validates and clamps against the last published native metrics,
cancels an outstanding animation, and updates the Dart offset and
listeners in the same turn. Retain the established one-position lifetime.
The pending target is controller intent until physical placement. The
shared host uses existing `SCROLL_TO` and `scrollAnimationEnd` records,
initial-offset semantics, the native duration and five curves, and the
grouped table's animator target/finish hooks. Generic estimated-offset
correction and range inference do not drive this owner.

The existing ENSURE_VISIBLE wire record also accepts a live acknowledged
row anchor directly owned by a capability-5 NativePlainList. Only in
this case the descendant rectangle is anchor-local. Dart resolves the
structural rectangle and measured ancestor insets. UIKit resolves the
target anchor through the current committed index binding and uses its
actual layout attributes when executing the request. Removed anchors
cannot reveal an unrelated row. Keyed reorders retain the anchor and its
current binding. The retained row anchor is never reused for a different
logical row. Other viewport targets keep their existing wire semantics.
This narrow alternate target was approved with the shared owner.

For a ready jump, UIKit may move in the accepting batch. For a cold jump,
use the current collection layout to query the requested clamped pixel
rectangle while leaving the physical viewport at its current position.
Compute demand from the index paths intersecting the destination and
include the full physical viewport, including a translucent edge where
applicable. Dart keeps current drawable rows and prepares the destination
in the existing scheduled, acknowledged publication path. After each
successful publication the host rechecks the same pixel destination
against the refined native layout and current extent. If sizes change the
destination index coverage, request the newly needed indices. Honor the
same pixel target, reclamped to current bounds, once the destination is
drawable. The definitive physical move follows the successful destination
publication. A data-source callback never calls a Dart builder or opens a
synchronous preparation scope.

The proposed distinction is between acceptance of an existing
`SCROLL_TO` command and executing the native jump. It is scoped to an
programmatic target whose destination rows are not yet mounted.
Keep at most its latest unapplied target on the current native scroll
owner and keep the existing command supersession and completion semantics.
Failure keeps the committed viewport drawable and follows existing
build/native failure reporting. Verify no old intent applies after
replacement, detachment, failure or native interaction that supersedes it.
The proposal needs review because current generic `jumpTo` usually
publishes its prepared children in the first command batch. It still owes
same-turn controller observation and drawable first content at the new
physical offset. Measure wall time from command to movement separately
from time spent displaying an empty destination.

For a native animation, prepare the opening movement and prefetch by its
native direction, then use the existing duration/curve animator while
continuing to publish demand. Touch cancels at the live offset. A finger
drag or coast does not hold its physical offset for Dart. Native indicator,
status-bar and accessibility relocation are separate interactions and
need their own first-visible checks. The existing ADR-0043 synchronous
pixel-range scope is approved for the specific existing owner and admitted
interaction. This proposal does not widen it or rely on synchronous Dart
from a UIKit data source. A target without a committed record has no stale
content or actions. A visible empty cell in ordinary motion is still a
release failure to investigate, as is an empty first frame after an
explicit physical jump.

### Accepted transport

1. The iOS `NativePlainList` registry type requires optional ListTile
   capability 5. It includes ordinary and grouped tile support. Value 4
   continues
   the ordinary row without the shared owner. Existing grouped host
   versions and Android negotiation remain as documented above.
2. Add two typed integer properties to the ordinary mutation stream,
   `plainListCount` on the viewport and `plainListIndex` on a direct
   row anchor using the existing `UIView` registry type. An anchor frame
   uses a zero main-axis origin and carries the Dart allocation and
   cross-axis inset. UIKit supplies its physical main-axis position.
   The canonical child frames remain local to the row anchor. An anchor
   groups zero, one or multiple roots using existing child links and
   has its own canonical lifetime.
   A prepared empty row is explicit; an omitted index is unprepared.
   This keeps all mounted associations in the ordinary acknowledged graph
   without a per-viewport string-length limit. The host validates the
   complete staged graph before effects, including the integer types and
   uint32 bounds, unique indices below count, anchor/view types, finite
   frames and actual parent associations. A single eligible tile can
   project its committed content into a stock cell through the anchor.
   Mixed rows use the actual anchor as their intact native row host.
   Evaluate the anchor's allocation and lifetime cost in the paired run.
3. One copied native-to-Dart event, `plainListDemand`, carries a
   version 1 payload has a version byte, reason byte (viewport or pending
   programmatic destination), little-endian uint16 range count, and
   sorted nonoverlapping half-open uint32 index pairs. Coalesce demand
   outside UIKit's data-source call. Use the existing viewport event
   lifetime and callback dispatch. Ignore detached owners; the Swift
   owner always checks its current command and snapshot before moving.
   Stale demand can warm rows only. Reuse the grouped two-double metrics
   event `groupedListScroll` on this internal view type,
   and retain the ordinary tile and scroll action notification formats.

No new mutation opcode, native measurement envelope, application callback,
generation protocol or per-cell native identity is needed for the proposed
slice. The shared owner reuses LazyScrollViewElement, ListViewportStrategy,
NativeControlRootElement, NativeDiffer, the grouped scroll metrics and
native animator, with the same ADR-0026 publication boundary. The indexed
mapping is necessary because dense native child order omits unbuilt rows
and a native offset alone cannot identify the logical item.

### Evidence and admission checks

The disposable trial used a 100-row keyed Dart builder with transparent
wrappers, ordinary controls, a painted wrapper and a live leading view.
One real plain collection's data source read committed native rows and
reused its own cells. Across two paired passes the shared arm had
0 of 1,847 moving display-link intervals above 25 ms, per-tile had
33 of 1,836, and a separate stock collection had 1 of 1,849. There was
no unprepared demand visible during those normal drags. At an explicit
cold item-80 jump the fixture's Dart estimate was 5,786.7 logical points
and UIKit reached the item at 4,668.3 points. Only 21 distinct Dart rows
had been built. The destination needed 56.3 ms from UIKit's will-display
callback to bind its committed record. The callback timings alone do not
establish presented frames.

In three additional cold starts, a recording of the actual simulator
screen captured three empty destination samples in each run. The first
captured frame showing the row-80 label and avatar followed the first
captured empty destination by 63.3, 60.0 and 60.0 ms. The closest prior
empty samples were 35.0, 31.7 and 30.0 ms earlier. A small probe-only
window marker kept the recording sampling through the transition.
Native binding in these runs took 57.5, 57.3 and 52.8 ms from
will-display. These are sampled simulator display results, with the
actual onset between the last empty and first populated samples.

Production paired drags used the same 100-row Dart builder and bundled
leading artwork, an independent plain UIKit reference, and two
alternating passes of six actual drags per arm. The shared owner
recorded 4 of 1,843 moving display-link intervals above 25 ms, the
generic list with local cells 21 of 1,852, and stock UIKit 0 of 1,885.
The shared list's first drag starts inside its top safe padding, which
accounts for the difference in first measured absolute offset. These
are callback intervals. The check does not establish hardware frame
presentation rate.

In production cold runs, the first captured rows at the requested
destination followed the command-marked old sample by 96.7, 78.3 and
83.3 ms. Each sampled frame contained either the old or final viewport,
including a run in which two commands were issued in order from the
same button. The transition was bracketed only to 68–87 ms by the
recording. Content and native action tests used the actual public
ListView builder. Android kept its own viewport and passed the row
action, retained-state and controller jump checks.

A simulator focus fixture moved a nested editor above the software
keyboard from a row initially at y=772 with the keyboard at y=655.
A variable-height keyed reorder retained that same editor and active
keyboard, and accepted further typing before keyboard dismissal.
Native touch interrupted a 3-second ease-in-out animation at 46.0
logical points of a 3,683.2-point target and settled the controller's
future. The same runtime fixture retained drawable rows through a
portrait-to-landscape rotation and return.
The unchanged shared public path also opened a 100,000-item finite
builder without constructing rows outside its demand window.

Additional verification targets include resized geometry,
finite count edits and empty transitions, painted or inset and mixed
rows, retained keys and independent actions, same-turn controller
observation and settled native metrics, cold initial offset and jump,
duration/curves/cancellation, native relocations and fast drags through
first-displayed content. Compare with independent stock UIKit including
Dynamic Type, RTL and accessibility. Exercise older host negotiation,
malformed records, large prepared windows and actual failure recovery, then
verify the public entry and unchanged authored Chat on each platform.
The fixed-extent trial does not constitute those checks or release approval.

## Direct ListView verification

The public example is [grouped_list_main.dart](../../examples/counter/lib/grouped_list_main.dart).
It declares three direct sections with native rows, independent trailing
accessory, disabled and passive rows, and plain labels. Viewport snapshots
were compared with separately constructed platform references at the same
safe-area bounds. Counts include the blank canvas below the final footer.

| Platform | Comparison |
| --- | --- |
| UIKit, iOS 26.4, iPhone 17 Pro Max simulator | Zero of 3,405,600 pixels differed in light, live dark, accessibility-extra-large, RTL and a held press. |
| Material Components, Android 16, Pixel 9 Pro emulator | Zero of 3,358,720 pixels differed in light, live dark and a held press. |

On both platforms, tapping the body and accessory updated separate Dart
state, disabled rows stayed inactive, and landscape scrolling reached the
final footer. The iOS XCUI case also confirmed a drag cancels row activation.
The two native held captures differ from their idle images and match
their corresponding reference presses.

On the mounted UIKit table, a controller applied the initial 140 pt
after native metrics and jumped to 300 pt. After delivering completion
from the terminal tick, animations from 120 to 700 pt with the five
supported curves finished in 605–623 ms for a 600 ms request. Native
offsets near the quarter and midpoint followed the configured curves.
A no-distance animation completed on the next turn in 1 ms. A real
touch completed a separate four-second animation at 752 pt after 802 ms.
Clearing and refilling preserved
the same position at offset zero. Switching to ordinary rows settled a
running animation and attached a new position at the configured 140 pt.
Tests in `grouped_list_view_test.dart` also cover rollback and retry,
old events after owner retirement, and the same Android controller
position and offset across grouping changes.

## Accepted native prefix and suffix in a padded mixed list

The authored ProfileTab combines ordinary controls and spacers with a
direct group in one ListView. UIKit can keep the controls in its
existing inset-grouped table's `tableHeaderView` or `tableFooterView`.
A standalone inset-grouped child measured a 35-point additional
native leading gap at the same bounds and content on iOS 26.4.

Dart keeps ordinary prefix and suffix children in one reconciled
Column. Committed UIView anchors have row-local Dart geometry.
A capability-6 host admits those anchors as direct children of
`NativeGroupedList`. Their integer `groupedListContentSlot` identifies the
table header (0) or footer (1). The host validates each run and its
frames before effects, then associates the existing views with the
actual UIKit table header or footer. UIKit alone owns its vertical
position, layout beside grouped rows, selection, scroll and cell reuse.
Compatible retained anchors are updated in place. There is no nested
scroll view or projection of ordinary controls into group descriptors.
The current row descriptor, event payload and controller contract stay
the same.

Dart resolves directional padding and ordinary safe-area allocation
through the existing scroll semantics. Horizontal content width is
reduced by the resolved left and right insets before UIKit lays out its
sections. An existing UIView viewport uses the bool
`groupedListCanvas` to supply the same system grouped background to
the horizontal gutters. The table applies the resolved top and
bottom using existing `contentPaddingTop` and `contentPaddingBottom`
properties as native content inset. UIKit retains its own section insets
and spacing. The viewport wrapper owns no motion or user interactions.
Older UIKit host binaries omit the new properties and anchors. Their
existing pure grouped table behavior remains available.

Android selects the existing section-aware Material delegate for mixed
direct declarations. The segmented rows, native labels, lazy ownership
and normal content padding all use their existing contracts.

### Accepted interleaving ordinary content between groups

One real inset-grouped UITableView also owns content interleaved between
direct native groups. An ordinary run between groups contributes one
zero-row section with a custom public UITableViewHeaderFooterView. UIKit
owns that supplementary view's actual full-width bounds and its vertical
position. The ordinary band mounts into the subclass's own full-width
container. Its inherited label content view remains unused. Stock UIKit
gave that label view a 20-point additional inset on each side in the
matched fixture. Hosting at the header's own bounds preserves the
ordinary width and leaves adjacent grouped cells, headings and footers
at the stock native positions.

All ordinary children share one Dart sibling order under the table. Each
child keeps one canonical UIView anchor and row-local Dart layout.
Canonical anchor frames give the band height and the positions of its
children. UIKit supplies the band's position, gestures, scrolling and
accessibility traversal. A key can retain the anchor and child State
when the child moves among prefix, middle and suffix.

The existing grouped descriptor reserves section IDs with the top uint32
bit set for synthetic ordinary runs on capability 6. Such a section
carries no grouped rows or labels. A direct child's
`groupedListContentSlot` is 0 for the global header, 1 for the global
footer, or 1 plus the reserved native section ID for a middle band.
Existing authored sections continue to use ordinary section identities,
including authored empty sections. The validated descriptor and
canonical anchors publish together. The host rejects a middle role whose
section is missing, outside the reserved IDs, or contains native rows or
labels. Several ordinary children can share one band if they are
contiguous in canonical order. There is no app-facing selection flag.

## Plain UIKit separators and typography

The plain UIKit list configuration enables separators by default.
Standalone ListTile lets the local list use that configuration. The
shared collection keeps the native separator configuration for committed
ListTile rows. It hides separators owned by generic rows and unprepared
indices, which supply their own decoration. UIKit chooses the line
geometry, insets and adaptive paint.

Ordinary cells reveal the enclosing surface at rest. The shared and
embedded plain collection paths let the Scaffold or other enclosing view
paint that surface. UIKit's plain-cell configuration still supplies the
highlighted, selected and focused backgrounds. The inset-grouped table
continues to own its grouped canvas and cells.

On iOS 26.4 the shared and managed AppBar paths match stock UIKit's
inter-row separator positions and colors with the same 60-point leading
view at Large and Accessibility Medium, in light and dark. The managed
AppBar path omits the first top boundary. UIKit does the same when an
enclosing UIScrollView owns that edge around a non-scrolling collection.
A plain collection that owns the edge draws the top separator itself.

The offscreen collection used by NATM 30 is reused within the current
native metric context. A new context gets a fresh collection because
UIKit can keep cached self-sizing results after a category change.
Trait overrides must propagate before fitting a row. The authored Chat
screen refits its mounted rows from 72⅓ to 97⅔ points and back when
the content size moves from Large to Accessibility Medium and back.

Plain ListTile uses adaptive stock text roles. Its public API has no
native title role, internal margin override or per-tile separator
configuration. `ListView.separated` can insert an authored divider.
Flutter 3.47.2 exposes explicit title styles and minimum tile geometry.
Those row-style fields retain the dispositions in the pinned audit.

## Accepted row typography, fitting floors and UIKit separator policy

The existing ListTile leaf and NATM 30 fit request carry explicit row
styling along with content. The same native factory applies it for
fitting and mounting. The known iOS capability 7 and Android capability 5
admit these requests. Defaults omit style records. Older native binaries
continue to render declarations that use their original surface.

Plain Text titles and subtitles can use explicit color, font size, weight,
style and family through the native text resolver. Fields that the author
omits keep the role supplied by the platform. The optional UIKit title
role is a native preferred headline. Explicit Text.style fields take
precedence over that role. Its omitted weight follows the actual
legibility trait. This matters because UIKit headline changes from
semibold to heavy with Bold Text. An explicit semibold stays semibold.
Android has no projection for this explicitly iOS-only option.
UIKit also accepts an explicit subtitleSpacing through the native
textToSecondaryTextVerticalPadding value. A null request retains the
cell's native gap. The current plain cell default is 4 points and
UIKit's explicit subtitle configuration uses zero.

ListTile introduces the pinned minVerticalPadding and minTileHeight.
Native content layout places and measures its text and accessories.
minVerticalPadding changes the vertical text margins on UIKit and the
vertical row content inset on Android. minTileHeight is a floor subject
to the parent's sizing offer. Unspecified values leave platform fitting
alone. Full contentPadding and arbitrary title alignment retain their
existing deferred dispositions.

ListView can explicitly hide native UIKit separators in its UIKit options.
The default lets UIKit select separator visibility and painting.
Standalone or shared plain row hosts consume the policy scoped by the
nearest list. The grouped table uses the equivalent native overall
separator style. An ordinary list still accepts authored divider
widgets. There is no default separator decision taken by Dart layout.

UIKit root content size and Bold Text legibility drive fitting through
the existing metric context. Native owners remain authoritative for
interaction, selection, accessory actions, scrolling and paint.

## Live leading and trailing subtrees

Accepted for implementation. Admission is conditional on both runtime
and independent native verification.

Dart keeps slot identity by row and side, lays out each live child under
the constraints of the row and publishes its measured dimensions. The
pre-existing decorated glyph and default accessible IconButton projection
continues where it preserves all supplied fields and identity. Natively
validates each canonical anchor against the current row in the same
mutation batch. UIKit or Android owns placement within the native cell
and the actual hit testing, accessibility, highlighting and selection.
The child control and the body have independent activation and
enablement. Use existing layout views, row descriptor, intrinsic fitting
service and native reuse. No separate gesture synthesis is needed.

Android capability 7 and UIKit capability 8 add the role-tagged ordinary
row record. Older binaries retain the earlier admitted mappings and
reject newly requested composition before native measurement or publication.
On a current host, older supported OS releases use their existing Material
card or UIKit list-cell presentation (with availability from the
existing deployment targets).

On UIKit, a real ordinary collection cell uses custom UIKit accessories.
A real inset-grouped UITableView remains the owner for direct groups.
The grouped cell uses the native trailing accessory and retains UIKit
label configuration and group chrome while fitting a live leading view
inside the cell. An anchored child is only installed when its stable
row ID is bound to that cell. The table requests bounded sets of stable row
IDs, coalesced outside its data-source/prepare calls. Dart materializes those
slots inside the ordinary mutation transaction. No UIKit data-source call
enters Dart. Cold programmatic movement waits for an acknowledged
destination, and native touch, drag and coast remain authoritative.
Section.builder continues its lazy path with the ordinary row slots.

Demand-driven removal of canonical slot anchors uses an ordinary
acknowledged list commit, as for lazy row retirement. A table can retire
several anchors in one viewport update. These anchors do not open a
separate held publication, because the table already owns their local
placement and validates the completed relationship. The rule applies
only to the immediate slot anchors and their structural wrapper.
Descendants and ordinary supplementary content keep their normal
publication behavior.
