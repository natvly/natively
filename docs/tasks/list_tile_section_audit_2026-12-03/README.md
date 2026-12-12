# ListTile and Section surface audit

Flutter 3.47.2, Dart 3.13.2, framework revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. The reference is
`packages/flutter/lib/src/material/list_tile.dart`. Section is a Natively
API. The current status and older-host behavior are described in the
[public surface](../../SUPPORTED_SURFACE.md) and [ADR-0069](../../adr/0069-native-list-tiles-and-sections.md).

## Admitted row semantics

| Flutter constructor fields | Current mapping |
| --- | --- |
| `key` | A retained ordinary row uses regular element identity. A direct UIKit grouped row uses section-scoped IDs. |
| `leading`, `trailing` | Negotiated live child subtrees on current hosts. A projected default icon or default labeled IconButton can use the equivalent stock cell configuration. See ADR-0069 for older binaries. |
| `title`, `subtitle` | Nullable plain projected Text with native fitting, labels and the admitted style fields. Rich or composed titles and subtitles remain implementation gaps. |
| `enabled`, `onTap` | Native row action and enabled state. Each live accessory keeps its own state and action. |
| `minVerticalPadding`, `minTileHeight` | Native row padding and height floor with the enclosing layout constraining the final allocation. |

Natively's explicit `IOSListTileStyle` and `IOSListViewStyle` are
platform extensions. UIKit and Material choose their native row and
interaction defaults.

## Remaining implementation gaps

- `title` and `subtitle` currently reject arbitrary Widgets, keyed
  projected labels, rich spans and explicit paragraph wrapping fields.
  The accessory host proves real subtree retention. The two primary
  label slots also need a native fitting, baseline, semantics and
  selection contract that preserves stock Typography when omitted.
- `isThreeLine`, `dense`, `visualDensity`, `style`,
  `titleTextStyle`, `subtitleTextStyle`, `leadingAndTrailingTextStyle`,
  `contentPadding`, `horizontalTitleGap`, `minLeadingWidth` and
  `titleAlignment` need mapped platform fitting and geometry. The
  existing explicit Text.style fields cover only glyph styling.
- `shape`, `selected`, `tileColor`, `selectedTileColor`, `selectedColor`,
  `iconColor`, `textColor`, `focusColor`, `hoverColor` and `splashColor`
  need a native row configuration and state ownership review.
  UIKit cell background configuration and Material list-card colors
  and shapes are candidate native paths.
- `onLongPress`, `onFocusChange`, `mouseCursor`, `focusNode`,
  `autofocus` and `enableFeedback` need independent validation alongside
  row selection, scroll cancellation and child focus, including input
  differences across iOS and Android.
- `statesController` and `internalAddSemanticForOnTap` have no
  admitted mapping. Their Flutter state publication and accessibility
  intent need separate assessment against native-owned interactions
  and accessibility traits.
- Direct sections with custom rows or section labels and lists with
  alternate viewport options use ordinary row presentation. The actual
  UIKit grouped table currently consumes direct, finite, declared
  rows. `Section.builder` provides lazy indexed rows with ordinary
  live ListTile slots. Native grouping for builder rows requires
  supplying a section index/count model and asynchronously preparing
  native cell content. The framework's current model imposes these
  gaps. The audit established no UIKit or Android prohibition.
- A Section returned from ListView.builder, ListView.separated, or
  ListView.custom has no flattened multi-entry index mapping in the
  current delegate contract. Supporting it or nested Sections requires a
  section-aware index map with tested lazy identity and scroll metrics.
