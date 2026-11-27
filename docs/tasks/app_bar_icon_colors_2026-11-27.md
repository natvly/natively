# Issue #26 · AppBar icon colors

Status: approved by the coordinating reviewer under the owner's delegated
authority on 27 November 2026. The mounted baseline and the independent
UIKit comparison have run. Production verification is tracked separately.

## Reproduction and native comparison

The exact [Add Note example](https://github.com/binemmanuel/natively/issues/26)
ran through `natively run` on the existing iOS 26.4 iPhone 17 Pro Max
simulator, using commit `6572fb83` as the baseline. The trailing checkmark
used the reported `Color(0xFF00AF5A)` background and black foreground.
The same green mask threshold, away from the status bar, measured the
following settled painted bounds at 3× device scale:

| Requested appearance | Light | Dark |
| --- | --- | --- |
| Natively Add Note, original `styleFrom` | 108 × 104 px | 108 × 104 px |
| Independent UIKit configured glass UIButton with the same colors | 108 × 104 px | |
| Native prominent system item, fill only | 132 × 132 px | 132 × 132 px |
| Native prominent system item, fill and black symbol | 132 × 132 px | 132 × 132 px |
| Native prominent system item in the same explicit group as a plain item | No green fill | No green fill |
| Native prominent system item in its own group beside a plain item | 132 × 132 px | 132 × 132 px |

Dart treats any non-null shared style as a request for a hosted configured
UIButton. For implicit tonal controls, the iOS fitter uses toolbar-only
content when there is no explicit background, overlay, or other incompatible
styling. The green background disqualifies this request. The host selects
`UIButton.Configuration.glass()` and suppresses the redundant bar background.
The ordinary button factory then owns the painted shape. The independent
configured UIButton reproduced the same footprint.

The system comparison used public UIKit APIs on a visible navigation bar.
On a plain item, `tintColor` colors the glyph and shared adjacency survives.
On a prominent item, `tintColor` colors the fill. A template checkmark kept
UIKit's contrast, while a checkmark made with
`image.withTintColor(.black, renderingMode: .alwaysOriginal)` retained
black ink without changing the fill footprint. Foreground-only prominence
kept the default fill. Combining the prominent item and a neighbor in a
single explicit group dropped the green fill. Two singleton groups preserved
it. This is consistent with Apple's
[navigation bar guidance](https://developer.apple.com/documentation/uikit/customizing-your-app-s-navigation-bar).
The independent run establishes settled color and painted geometry on iOS
26.4. It does not yet establish Natively activation, older iOS behavior, or
final Android and body regression coverage.

## Approved public rule

- `IOSBarItemStyle.shared(foregroundColor: …)` keeps native grouping and
  tints a symbol. `standalone(foregroundColor: …)` tints an isolated plain
  item. Those styles provide no per-item fill parameter.
- `IOSBarItemStyle.prominent(fill: …, foregroundColor: …)` isolates the
  item and allows independent native fill and explicit symbol ink. Omit
  foreground to preserve UIKit contrast. A prominent action in an explicit
  action group requires a singleton, including when a shared background
  color implies prominence.
- An image-only AppBar IconButton with only shared `styleFrom` colors
  stays a system item on iOS. Without an explicit iOS bar style, a local
  background requests native prominence. Foreground alone preserves the
  contextual style. Explicit bar style selects the variant and wins for
  fields it defines. Explicit bar glyph color wins over `Icon.color`, then
  resolved shared icon or foreground color provides fallback. A shared
  background is Android-only when the caller explicitly requests a plain
  iOS bar style. Derived interaction overlay from `styleFrom` preserves
  native UIKit feedback. Explicit control styling and interaction requests
  cannot be silently projected as ordinary system-item colors.
- Reject `IOSButtonStyle`, including the empty style, in either AppBar
  IconButton slot, directing callers to `IOSBarItemStyle`. Preserve the
  existing body and text-bearing style contracts. Controls with admitted
  composed content or secondary interactions keep their appropriate
  configured content representation.
- Before iOS 26 there is a glyph tint only. Use an explicit or resolved
  foreground if supplied. Otherwise keep the existing fallback that a
  prominent fill supplies glyph tint. The platform has no fill in this
  mode. Android keeps its existing Material style resolution and
  validates wrong-context iOS configurations.

This updates the accepted rule that admits `IOSButtonStyle` for hosted
IconButton and the accepted rule reserving prominent symbol contrast
entirely to UIKit. No Flutter parameter is added. The current pinned Flutter
3.47.2 constructor and `styleFrom` inventories are recorded in
[`API_FIDELITY.md`](../API_FIDELITY.md).

Existing abstractions inspected: `_ConfiguredButtonElement` selection,
`_ButtonConfiguration.resolve`, `IOSBarItemStyle`, native button fitting,
the retained `UIBarButtonItem` projection and the singleton group rule.
The proposal extends those owners. Independent foreground and fill need
two distinct inputs at the existing bar-item boundary, with versioned
compatibility so an older Natively host cannot interpret glyph tint as fill.
The implementation reuses the existing hosting capability query. The new
private styleFrom color value preserves the existing enabled/disabled
resolution and distinguishes it from arbitrary state resolvers, which
still use the configured control. The existing state-property wrappers
could not distinguish those two requests once both became callbacks.

Dart owns context validation and style precedence. Natively owns semantic
color projection and item identity. UIKit owns symbol sizing, native
glass, grouping, interaction and accessibility. Android retains its
existing Material fitting, style and feedback owners.

## Implementation verification

- The original Add Note source, launched through `natively run` after
  the change, painted the green trailing checkmark at 132 × 132 px in
  light and dark mode on iOS 26.4. This is 44 × 44 points at the
  simulator's scale. The glyph stayed black. These are measured native
  bounds rather than sizes set by Natively.
- The mounted UIKit regression compares symbol geometry with independently
  configured UIKit items in light and dark, moves the same retained
  prominent item between leading and trailing, verifies image rendering
  mode, fill, accessibility label and target/action routing, and verifies
  atomic rejection of malformed prominence/grouping requests. The
  neighboring configured-button and overflow regression also passed.
- The Dart tests verify colour-only selection, explicit variant and glyph
  precedence, both slots, clearing, retained IDs, group conflicts,
  rejection of even an empty `IOSButtonStyle`, the version 1 host
  diagnostic, the older iOS glyph fallback, configured transient
  styles, ordinary body styles and Android projection.
- On the existing Android API 36 Pixel 9 Pro emulator, both builds
  displayed Add Note with the same native toolbar and green action.
  All 184,320 pixels in the 1280 × 144 toolbar-content crop matched.
  An early scratch build failed AppBar fitting. With the managed asset
  set synchronized, both the unmodified baseline and candidate mounted.

Flutter API checked against the existing complete inventories for
`IconButton`, its four variants, `styleFrom` and `AppBar` at Flutter 3.47.2 /
Dart 3.13.2, framework `d3b14c876900e553bc736ca19295fc09e3853e8e`.
The intentional deviation is the Natively-specific iOS bar appearance
and the division between system-item colors and control styling. A
shared group cannot supply individual fills. The older runtime fallback
was exercised at the Dart projection boundary. Physical devices, spoken
VoiceOver, other runtime versions and physical press gestures were outside
this verification.
