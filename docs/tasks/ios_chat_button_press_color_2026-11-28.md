# iOS Chat sign-in button press color

The recorded Continue with Apple title went from black to green while its
Apple glyph stayed black. The title changed before the sheet moved. A disposable
copy of the actual Chat sign-in route reproduced the same rendered frames using
the then-default `OutlinedButton.icon`. The checkout's explicit black `.filled`
version rendered white title and glyph and faded them together on press.

An independent UIKit `.plain()` button in the same sheet reproduced the old
outlined title transition with Chat's green tint. Inspecting `UIImageView.tintColor`
alone missed the black glyph in the rendered frame. The outlined profile was
selecting the plain factory. It now selects the stock `.bordered()` factory for
both label constructors. The new configured control and an independent bordered
UIButton kept the title and glyph black during the press, faded them together,
and recovered on release. Three actual sign-in presses closed the sheet.

The existing `ButtonConfiguration.effectiveIOSAppearance`, the configured UIButton
factory, the native state-color handler and the theme tint projection are the
relevant owners. Dart supplies the requested profile and declared overrides.
UIKit continues to resolve drawing and press feedback. The correction changes
the outlined profile's default factory and uses its native stroke and shadow.
Explicit appearance selection and developer state colors use the existing path.

## Shared-path verification on iOS 27.0

The actual Chat sheet hosted eleven public configurations for both inherited
tint and an explicit `IOSButtonStyle` state palette. Each received a held press
that left the sheet open and a short tap that dismissed it. All 44 activations
completed. Mounted stock references used the same UIKit factories and tint.

| Public controls | Inherited rendered press result |
| --- | --- |
| FilledButton and FilledButton.icon | White title and icon, with native press fade. |
| FilledButton.tonal and FilledButton.tonalIcon | Chat green title and icon, with native press fade. |
| OutlinedButton and OutlinedButton.icon | Stock bordered black title and icon, with native press fade. |
| ElevatedButton and ElevatedButton.icon | Stock bordered black title and icon, with native press fade. |
| TextButton and TextButton.icon | Chat green title and icon with system-button feedback. |
| Standalone IconButton | Black Apple glyph with UIKit glass feedback. |

The explicit palette used a purple resting foreground and a red highlighted
foreground. The plain configuration requested by that style retained the caller
colors during press and release, including the separately rendered symbol. The
retained FilledButton also picked up the palette after its style changed while
mounted. The short matrix observation initially missed the highlighted sample
for this retained control. Paired real 200 ms and 350 ms presses on Chat and
the retained stock control both produced red while held and purple after release.

Four focused iOS Runner tests cover mounted stock configuration, green-tint
press comparison, explicit appearance and state-color precedence, and a palette
change on a retained button. The press regression failed for both outlined
constructors with the old host and passed with the bordered mapping. The targeted
Dart and architecture run passed 199 tests. The developer site and local
link/search checks passed. The borrowed simulator was an iPhone Air with iOS
27.0. The Chat probe used temporary copies of the app sources.

[UIKit button configuration](https://developer.apple.com/documentation/uikit/uibutton/configuration-swift.struct)
and the [button mapping ADR](../adr/0037-button-content-projection-and-native-fitting.md#filled-tonal-outlined-and-elevated-label-controls)
describe the native boundary.
