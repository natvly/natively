# Garden doodles

`garden-doodles.png` is original artwork generated for this example on 2026-11-07
with the built-in image generation tool. It was generated from a text description
without sending either reference screenshot, a private photograph, or a commercial
wallpaper as input. No third-party asset or attribution requirement was supplied.
This records origin, not a legal opinion about exclusivity or copyright.

Prompt: an original seamless square dark charcoal tile, dense small subtle outline
leaves, watering cans, flowers, stars, planets, mugs, rain clouds, blank seed packets,
butterflies, garden tools and loops; flat fine lines, no people, writing, logos,
interface or chat bubbles; not a copy of commercial messaging wallpaper.

The generated raster is used unchanged, with AssetImage(scale: 2.4), repeating
DecorationImage and opacity 0.28 over the conversation's dark background. It is
background decoration, not a separately accessible Image widget.

## Light version and paired rendering

`garden-doodles-light.png` was supplied by the owner on 2026-11-07; its derivation
and licensing were not independently established here. Neither supplied raster
was regenerated, recolored or overwritten for light/dark integration. Both are
1254 × 1254 pixels. The app uses the same scale (2.4, a 522.5 logical-pixel tile),
BoxFit.none, top-left alignment and repeat mode for both, selected by
Theme.brightnessOf. Light opacity is 0.18; dark opacity is 0.28. This adjusts
presentation contrast without altering either raster.
The managed `natively.assets: [assets/]` directory declaration includes both.

Preserved SHA-256 values:

- dark: `e2b8fb545b6e1012073e276104ca42c247f0711813eed1b0c452c3e6cfe41dc4`
- light: `4bf22fa231ca97cc78392bed5ecb5e8ce161a368e3f1d683eef37adb2e29c941`

## Local sample avatar

`robin-sunflower.jpg` is a reduced 256 × 203 copy of
[Sunflower Public Domain.jpg](https://commons.wikimedia.org/wiki/File:Sunflower_Public_Domain.jpg),
by Don McCulley (Macdon), dated 2018-06-14. The source page dedicates it under
[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
[Original file](https://upload.wikimedia.org/wikipedia/commons/2/29/Sunflower_Public_Domain.jpg).
The reduction used macOS image tooling; the app applies a native circular cover
crop inside a decorative ring. It represents a fictional contact and does not
reproduce the reference person's photograph.

SHA-256: `6ce2fc0a6b8c7f60edb8b7ab6ae601c2ea6dc64a36167d735d5469d4f83a6d77`.

## Compact delivery indicator

The iOS double-check uses four transparent 42 × 42 PNGs under `icons/`, shown at
14 × 14 logical pixels. They rasterize Google's existing Material `done_all` glyph
from the repository's licensed font; Android retains native `Icons.done_all`.
See [attribution, license and reproduction](icons/ATTRIBUTION.md). These are icon
assets, not wallpaper edits. The existing managed assets directory includes them.

The two `icons/sticker-*.png` files now rasterize the MIT-licensed Phosphor regular
`sticker`: the rounded square and peeled corner match the supplied reference
treatment. Both platforms use the same passive image inside a retained native
button. The pinned, unmodified SVG, full license and attribution are managed
assets; `RenderComposerIcon.swift` reproduces the rasterization. No wallpaper
pixels were changed.
