Build a card with a static image, a styled title, and a reference number people can select and copy using the native menu.

## Load a bundled image

In a generated app, save the [sample PNG](/assets/favicon.png) as `assets/sample.png`. Keep the existing `natively.assets` section if it already includes `assets/`. If it does not, add the file to the section in `pubspec.yaml`.

```yaml
natively:
  assets:
    - assets/sample.png
```

Replace `lib/main.dart` with the sample and rerun with `natively run -d DEVICE_ID` so the CLI can bundle the asset. Try changing the key to a missing file to see the error content.

{{example:media_card.dart}}

## Keep the layout steady during loading

Give the image and its fallback the same outer constraints. In the example, `SizedBox` reserves a 96-unit square, `ClipRRect` clips it to rounded corners, and `BoxFit.contain` keeps the whole logo visible. Use `BoxFit.cover` for an edge-to-edge crop when losing parts of the image is acceptable.

A static image can arrive asynchronously even from an asset. `frameBuilder` gets a null frame while it is pending, then frame `0` for the decoded image. `errorBuilder` replaces a failure. Use `Image.network` with an absolute HTTPS URL for a remote source. Change the source or the `Image` key to retry a failed request. Provide a `semanticLabel` when the image conveys information or `excludeFromSemantics` when nearby text already conveys it.

## Choose display text or selectable text

Use `Text` for ordinary labels and `Text.rich` with `TextSpan` for styling part of a paragraph. Choose `SelectableText` when users should be able to copy what they see. Long-press the reference number to open the platform selection controls. For a dedicated copy action, use `Clipboard.setData(ClipboardData(text: value))` in a `TextButton` callback and show confirmation after the synchronous write returns.

## Check image and text limits

The standalone `Image` widget accepts managed asset keys and absolute network URLs. It needs an image-capable native host from a matching SDK. `Image.file`, `Image.memory`, and a byte-progress `Image.loadingBuilder` are outside this widget's current contract, along with automatic density variants, package assets and animation. Decoration-image providers have a separate contract. The [feature availability table](/contracts/supported-surface/#text-and-images) links the relevant options.

Next, [display loading and action states](/actions/) or [apply a shared palette](/theming/).

## Copy a value with Clipboard

Tap **Copy reference**, then **Paste reference** in the card example. The expected result is **Pasted AT-1024**. `Clipboard.setData` writes a `ClipboardData` value synchronously. `Clipboard.getData(Clipboard.kTextPlain)` returns the plain-text value or null. `Clipboard.hasStrings()` checks availability. Use a user-initiated action for a read, because iOS or Android can apply its own clipboard policy. `ClipboardPlatformService` is the replaceable backend for integration and test contexts. Use the `Clipboard` facade for normal app actions.

## Choose type and overflow

Use `DefaultTextStyle` to share a `TextStyle` with descendant `Text` widgets. Set `FontStyle.italic` for emphasis and use directional `TextAlign.start` when the starting edge should follow the locale. A scoped `maxLines` caps text. Use an explicit `TextOverflow.ellipsis` for a label that has a finite width and whose complete text is available elsewhere. `SelectableText.rich` takes a `TextSpan` for styled text that the native control can select. It has a separate sizing and selection contract from passive text.

Use the platform text scale unless a particular `Text` needs an explicit `textScaler`. `TextScaler.linear` multiplies each font size. Use `TextScaler.noScaling` only when the content must keep its own size, such as a compact graphical label with an accessible alternative. Check larger text sizes and allow important content to wrap. Android's platform scale is linear, and iOS can follow the reference-font scalar. Explicit strategies apply to individual text runs.

## Put a raster image inside a native IconButton

Use the same [sample asset](#load-a-bundled-image) and run the pin example. The picture occupies a 24 × 24 slot inside the native action. Tap it to change the title to **Project pinned**. To check the fallback, temporarily give `Image.asset` a missing key. The adaptive pin icon should replace the pixels and the action still works.

Give an `IconButton` that hosts a passive `Image` finite maximum width and height. Label the outer button with its tooltip and set `Image.excludeFromSemantics` when the image is decorative. Use `Image.errorBuilder` for missing data. For an AppBar-hosted composition, keep the image passive and verify toolbar fitting separately. This experimental composition requires compatible image and hosted button support on iOS and Android.

{{example:hosted_image.dart}}
