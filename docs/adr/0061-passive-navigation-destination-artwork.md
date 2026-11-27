# ADR-0061 — Passive navigation destination artwork

Status: Accepted for implementation under coordinating review, 2026-11-27.

## Decision

The existing `NavigationDestination.icon` and `selectedIcon` accept a
passive visual composition on a capable native bar. Default adaptive
icons keep their existing glyph mapping. An artwork composition is
mounted as normal Dart widgets and projected from committed native leaf
paint into the platform's own item image. The item remains the sole
action, focus, and accessibility target. Its label, badge, enabled
state, ordering, customization and route ownership keep their existing
contracts. Authored artwork colors also apply when the item is disabled.

Select one variant per destination. Reconcile it by the existing Dart
type and key rules, and retain the native tab identity. Paired mode,
Material standalone, and persistent iOS Search use the app's committed
index. Ordinary standalone UIKit can commit a tap immediately. Its
existing ordinary tab intent identifies that selection for artwork even
if the app leaves its declaration unchanged. An authored index change
takes precedence under the existing selection contract. Detached Search
does not move the underlying ordinary artwork selection.

An independently actionable, focusable, editable, scrollable or
presented native descendant fails before publication, even when inserted
by a later rebuild. Validate the effective native leaf/event roles
inside a scoped subtree using the precedent from ADR-0045. A disabled
editor still has an editor role. Passive image lifecycle events are
permitted. The artwork scope does not start a route publication for
ordinary internal child replacements.

## Native association

Hosts advertise an independent `natively_{ios,android}_navigation_artwork_version`
export returning 1. A missing or unknown version leaves adaptive icon
encoding and behavior intact. The public capability lets the author
choose a functional adaptive icon before building for such a host.
Submitting an ordinary composition without support fails with a clear
diagnostic. The system `UISearchTab` still supplies its native image.
The same Search declaration uses the authored visual on ordinary
supporting backings. Existing iPad sidebar group sections keep their
separately declared system symbols.

A version 1 host accepts an optional string property `navigationArtwork`
on the existing NavigationBar or NavigationShell node. Its JSON is
`[1, [[authoredIndex, sourceRootId], ...]]`. The property is absent or
null when no source is associated. Pairs are in ascending authored
order, unique across indices and source IDs. Only the current bar may
own its source root. The root is an existing detached UIView-layout
node with no parent or native interaction role. The same property has
boolean true on a source root to reserve its detached paint-only role.
References are resolved
against the complete prospective batch before writes and retained only
while that bar/root pair is current. Sources cannot be pane, accessory,
search, or mounted application roots. Source descendants must be
passive. No artwork roots enter the tab child or pane lists.

The base tab configuration still carries a valid built-in measurement
glyph for any composed variant. It preserves existing measurement
protocols. A committed artwork association projects the source into the
item in the same host commit, and the glyph is never an authored
compatibility fallback. Before positive source paint the artwork slot
may be empty. Clearing a source restores the current authored glyph
where applicable. Native item objects are retained.

Dart measures with an exact finite logical square. UIKit's natural image
offer is 24 pt, rendered at the current window display scale. Material's
offer is the effective standard 24 dp or the declared icon size, rounded
the same way as stock MDC. Material keeps the native allocation for
large custom icons and caps the raster at 1,024 pixels on its longest
edge. Reallocation follows the environment and
appearance inputs. UIKit applies its native fitting/placement to the
natural image. The artwork contract does not fix the tab row dimensions.
All structural layout stays in the canonical Dart pass. Existing
environment and theme inheritance apply to the source.

Native hosts update the projection after the normal committed source
batch, or after a current native-only decoration image paint. Built-in
Image decode uses its existing provider/leaf publication, which is the
first point at which decoded pixels are present. Retired association
work cannot update another tab or bar. No app build, layout flush, clock
polling, or animation replay from native drawing. UIKit uses the stock
item/UITab image APIs in original rendering mode. MDC uses a retained
per-item Drawable that carries committed pixels without the bar tint;
other items retain the bar's native tint. The off-window software image
projection covers committed visual paint. It does not offer platform
render-tree animations or hardware-only surfaces.

## Evidence and admission

Disposable 505f4e52 tests verified public-argument composition on a
Natively standalone UITabBarItem on iOS 27.1 and stock MDC 1.14.0 on
Android API 37. Earlier stock UITab tests established image replacement
feasibility. The production suite must independently exercise both
compositions, backing transitions, Search and sidebar roles, theme/RTL,
allocation, disposal/replacement, and fallback; platform acceptance is
recorded separately.

The [iPadOS 27 production acceptance](../tasks/phase_15_navigation_destination_artwork_ipad.md)
verified regular sidebar paint and real window resizing in both directions
for standalone and paired bars, including native selection and retained
Dart artwork state.

Flutter 3.47.2 at d3b14c876900e553bc736ca19295fc09e3853e8e provides the
constructor baseline and widget identity oracle. Native artwork
deliberately leaves child interactions and separate semantics outside
the admitted surface. The additional tooltip, badge, enabled and Search
contracts stay on the existing Natively paths.
