# Delivery icon

Google Material Icons, `done_all` (U+E1F7), from the repository's unmodified
`packages/natively_widgets/assets/MaterialIcons-Regular.otf`, distributed with
Flutter 3.47.2. Upstream: https://github.com/google/material-design-icons.
Licensed under Creative Commons Attribution 4.0 International:
https://creativecommons.org/licenses/by/4.0/.
The complete supplied license is included as `MaterialIcons_LICENSE.txt`.

Changes: the glyph was rasterized with CoreText at 3× resolution into transparent
42 × 42 PNGs, centered and colored for this example's four theme/status colors.
No glyph outline was changed. `RenderDeliveryIcon.swift` in the chat task folder
reproduces those files using the already bundled font. These images supply the
compact double-check on iOS; Android keeps its native `Icons.done_all` rendering.

## Sticker

Phosphor Icons, regular `sticker`, MIT License, copyright 2023 Phosphor Icons.
Source: https://github.com/phosphor-icons/core/blob/2b75f3ad12b420c9504ef05df8d2564a28f8500e/assets/regular/sticker.svg

The unmodified SVG and full PHOSPHOR-LICENSE.txt are included here.
RenderComposerIcon.swift rasterizes its rounded square and peeled corner at 3×,
with example light/dark foreground colors. Both platforms use these passive
images inside their retained native icon buttons. No new runtime dependency.
This replaces the earlier Material note icon, whose shape differed from the reference.

