# ADR-0068: Dividers and their component theme

**Status:** Accepted for the experimental surface, 2026-11-29

## Context

A divider's layout extent and its painted thickness serve independent
purposes. It also needs one physical pixel of paint when the logical
thickness is explicitly zero. The ordinary native box border currently
treats zero width as an empty border.

## Decision

- Compose the existing SizedBox, Center and Container in Dart. Use
  directional horizontal margins and physical top and bottom margins
  for the vertical orientation. The Container's background describes
  one passive native filled line and optional physical corner radii.
- Resolve zero thickness against the active MediaQuery device pixel
  ratio. Keep existing UIKit view placement and Android frame
  conversion. Both placed the fixture's hairlines in a single fully
  painted physical row or column, including the offset horizontal case.
- Use the pinned Material 3 defaults when no component value supplies
  one. DividerThemeData participates in the existing inherited ThemeData
  value and update rules. The nearest DividerTheme replaces the global
  component data and widget arguments override either source.
- The public border helper supplies values according to the pinned API.
  Passing its zero-width result to a generic border retains that
  painter's contract. Natively's current BorderRadius supplies
  physical corner geometry.

## Consequences and alternatives

The implementation uses ordinary layout constraints, reconciliation,
native identity and decoration properties. It adds no native control,
wire field or alternate paint path. A dedicated platform separator
would require a new mapping for sizing, themed colors and rounded
paint. The existing hosts already accept this geometry.

Revisit directional radii when the general decoration geometry can
represent and resolve them. Revisit physical hairline placement if a
supported host fails to maintain the coverage contract under ordinary
untransformed layout. A bridge extension would require its own
compatibility and ownership review.

[API and verification](../tasks/divider_2026-11-29.md)
