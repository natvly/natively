# Image API fidelity audit — implemented initial slice

Status: **owner-approved I1–I4 implemented as experimental**. 7 November 2026.
The final Dart constructors, stored properties and typedefs were checked against
every row below. `admitted now` describes this bounded implementation; deferred
and not-admitted parameters are absent from the public constructors.

Flutter API verified: all five Image constructors and all stored public
configuration properties, plus inherited key, against actual pinned source
`packages/flutter/lib/src/widgets/image.dart` (constructors at 359, 445, 515,
675, 740; properties at 777–1083) and `rendering/image.dart` sizing at 349–363.
Flutter baseline: 3.47.2 / Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, engine
`a804b261645ef8c13eb3d5c44a5c2fb0340c5539`.

The table lists every baseline constructor input, including positional inputs.
`base` means Image's unnamed constructor. A dash means Flutter does not expose
that parameter on that constructor. In particular asset/file/memory have no
loadingBuilder input; they initialize the public loadingBuilder property to null.

| Input | base | network | asset | file | memory | Classification and concrete mapping/reason |
| --- | --- | --- | --- | --- | --- | --- |
| key | yes | yes | yes | yes | yes | **admitted now** on base/network/asset: existing reconciliation identity. Whole file/memory constructors deferred as below. |
| image | required | — | — | — | — | **admitted now**, restricted to existing AssetImage (package=null)/NetworkImage. File/Memory provider use deferred with file/memory constructor slice. Custom providers **not admitted**: no approved Flutter ImageStream/resolve contract. |
| src | — | required | — | — | — | **admitted now**, existing http/https native loader. |
| name | — | — | required | — | — | **admitted now**, exact managed asset key; null-scale variant selection deferred to managed asset variants subsystem. |
| file | — | — | — | required | — | **deferred**, named later file/memory image-source slice: existing native file decoder needs scoped file/URI and lifecycle validation; no .file constructor now. |
| bytes | — | — | — | — | required | **deferred**, same later file/memory image-source slice: existing base64/decoder path needs byte ownership/size/identity tests; no .memory constructor now. |
| scale | — | 1.0 | null | 1.0 | 1.0 | **admitted now** network/asset: native pixel extent divided by finite positive provider scale; null asset scale resolves 1.0, explicit deviation. File/memory deferred with those constructors. |
| frameBuilder | null | null | null | null | null | **admitted now** base/network/asset: exact pinned typedef; ordinary child/wrapper/replacement composition. Frame null pending, 0 first static image; always false synchronous flag because native completions reach Dart after commit. Retained source container continues loading when child is omitted. Animated frame numbering deferred to later animated-image slice. |
| loadingBuilder | null | null | — | — | — | **deferred**, later download-progress slice: URLSession delegate/HttpURLConnection read progress can feed chunk events through existing event path, but totals may be unknown and require identity/cancellation validation. No protocol or parameter now. Pinned null means both before first bytes and after completion; do not equate it to ready. frameBuilder supplies placeholders without byte progress. |
| errorBuilder | null | null | null | null | null | **admitted now** base/network/asset: exact pinned typedef; directly returns ordinary replacement, taking precedence over frameBuilder. Native failure maps to sanitized ordinary Dart Exception/category and null StackTrace. No Flutter concrete exception-type parity; handled failure is not also reported unhandled. |
| semanticLabel | null | null | null | null | null | **admitted now** base/network/asset: native image label, null→empty, existing enclosing suppression precedence. |
| excludeFromSemantics | false | false | false | false | false | **admitted now** base/network/asset: native image accessibility suppression, label ignored when true. |
| width | null | null | null | null | null | **admitted now** base/network/asset: requested width folded into parent constraints; finite nonnegative only. Infinity **not admitted** in this slice; use bounded parent constraints. |
| height | null | null | null | null | null | **admitted now** base/network/asset: same height mapping and finite restriction. |
| color | null | null | null | null | null | **deferred**, later image color/filter subsystem: native tint/color filter possible for bounded modes, needs complete colorBlendMode audit and rendered parity. No parameter now. |
| opacity | null | null | null | null | null | **deferred**, later image animation subsystem: native alpha possible, but Flutter Animation<double> listener/lifecycle depends on animation APIs outside this slice. No parameter now. |
| colorBlendMode | null | null | null | null | null | **deferred** for native-mappable modes in later image color/filter subsystem; full arbitrary Flutter blend parity **not admitted** without an approved native mapping. No parameter now. |
| fit | null | null | null | null | null | **admitted now** base/network/asset: null effective contain; fill, contain, cover, fitWidth, fitHeight, none, scaleDown via existing fit rectangles and native image presentation. |
| alignment | center | center | center | center | center | **admitted now** base/network/asset: full existing AlignmentGeometry resolved using current Directionality, native placement. |
| repeat | noRepeat | noRepeat | noRepeat | noRepeat | noRepeat | **deferred**, later image tiling/nine-slice subsystem: existing decoration tiling/native resizable-image paths are candidates, must validate their Image fit/crop mapping. Current leaf always noRepeat; no parameter now. |
| centerSlice | null | null | null | null | null | **deferred**, same later image tiling/nine-slice subsystem: UIImage cap insets and Android NinePatch/Drawable native alternatives need geometry/conformance evidence. No parameter now. |
| matchTextDirection | false | false | false | false | false | **admitted now** base/network/asset: mirror native image pixels in RTL, independent of outer structural allocation/clip. |
| gaplessPlayback | false | false | false | false | false | **deferred**, later image-observation/replacement slice: native retention can preserve previous content but must define intrinsic dimensions and failure precedence. This slice fixes false behavior; no parameter now. |
| isAntiAlias | false | false | false | false | false | **not admitted** as a caller-controlled promise: native UIImageView/ImageView sampling has no established equivalent switch. Existing outer clip compatibility remains independent. No ignored parameter. |
| filterQuality | medium | medium | medium | medium | medium | **not admitted** as Flutter's enum contract: native sampler defaults are retained; exact four-level cross-platform parity is unestablished. No parameter now; default pixels intentionally native. |
| headers | — | null | — | — | — | **deferred**, later image request-options slice: URLRequest/HttpURLConnection support headers but provider/request/cache identity and credential-safe diagnostics require separate validation. |
| cacheWidth | — | null | null | null | null | **deferred**, later native decode-sizing slice: ImageIO downsampling/BitmapFactory sampling are native candidates; no current decode memory-size guarantee. |
| cacheHeight | — | null | null | null | null | **deferred**, same native decode-sizing slice, paired/one-axis/orientation/scale validation needed. |
| webHtmlElementStrategy | — | never | — | — | — | **not admitted**, native-only framework; no web platform view owner. |
| bundle | — | — | null | — | — | **deferred**, later managed asset variants/bundle subsystem; no Dart AssetBundle byte transport/resolution contract now. |
| package | — | — | null | — | — | **deferred**, same managed asset subsystem; existing provider prefix is not evidence of Flutter package discovery or packaging. Exact app-managed keys only now. |

All 19 stored configuration properties are covered above: image, frameBuilder,
loadingBuilder, errorBuilder, width, height, color, opacity, filterQuality,
colorBlendMode, fit, alignment, repeat, centerSlice, matchTextDirection,
gaplessPlayback, semanticLabel, excludeFromSemantics, isAntiAlias. Constructor-only scale,
headers, cache dimensions, bundle, package, source and web strategy are covered
separately. Inherited key/reconciliation behavior remains existing.

Flutter Image.createState and diagnostics methods are implementation/framework
hooks, not an admitted Flutter State extension point in Natively. Image uses
existing StatefulWidget/State and private NativeControl/Element composition for
the retained source container and optional pixels leaf. No public ImageState,
ImageStream, ImageInfo, ImageCache or ImageChunkEvent is added. The two admitted
public typedefs ImageFrameBuilder and ImageErrorWidgetBuilder have the exact pinned
signatures in the consolidated proposal; ImageLoadingBuilder is deferred.

## Builder fidelity and ordering

Pinned source: typedefs at image.dart:189–236; source/frame reset and first-frame
handling in _ImageState; build ordering at 1375–1460. The supplied child already
contains default image sizing/semantics. frameBuilder may omit it entirely, wrap
it, or return it. Neither Image.width/height nor its image semantic label wraps
arbitrary replacement output. errorBuilder precedes frameBuilder, and owns its
replacement's semantics. Builders are called during rebuild, not once per request.
Current widget callbacks are read on each build, not captured by native requests.

The smallest coherent subset is frameBuilder + errorBuilder. A single loading
boolean would be a new Flutter-looking API; loadingBuilder with permanently null
progress would misrepresent its contract. The selected subset supports pending,
ready and failure compositions without either addition. A private retained native
source container is required because returning initials removes the pixels child;
attaching acquisition to that child would never load this example. It is ordinary
proxy composition, not a second invisible image, pixel renderer or host.

## Reused composition APIs

No ClipOval/ClipRRect/Container/Text/BoxDecoration/SizedBox/IconButton/AppBar
constructor or property is changed by the proposal. Their existing API audits
and compatibility classifications remain authoritative; source inspection is
not a new claim of full Flutter support. Only Image is added to existing passive
host leaf admission. All target compositions use actual existing arguments.
`Colors.deepPurple` is replaced with `const Color(0xff673ab7)` in exact examples.

## Intentional deviations and acceptance limits

- Exact managed assets instead of density-aware AssetImage/DefaultAssetBundle.
- Native transport/decode/cache and filtering instead of Flutter ImageStream,
  ImageCache and sampler guarantees. Static still images only.
- All first frames delivered asynchronously to Dart, including native cache hits;
  frameBuilder's synchronous flag is false rather than a guessed cache indicator.
- errorBuilder receives sanitized ordinary Exception and null Dart stack, not a
  Flutter-specific network exception type. No Flutter debug error widget on
  unhandled failure; emit a diagnostic and preserve the default blank child.
- Finite explicit width/height; all valid parent constraints remain authoritative.
- Native image role/label and existing button suppression, not identical spoken
  announcements or Flutter semantics tree internals.
- File/memory constructors and other rows marked deferred are not exposed now.
  Absence is not classified as impossibility.

Final audit: the three implemented constructors and two typedefs match the
admitted rows; no deferred parameter is silently accepted. Pinned Flutter oracle,
Dart sizing/widget tests, native host tests and example builds provide separate
evidence, recorded in the implementation report. Native accessibility properties
do not establish spoken VoiceOver/TalkBack acceptance. The implementation remains
experimental, with device/runtime coverage limits recorded separately.

Acceptance recheck, 7 November 2026: the complete five-constructor, 19-property
and three-builder inventory above was reviewed again against the pinned baseline.
Application acceptance did not change any public signature, admission or deferred
classification. Actual Android API24/API37 and iOS26.4 evidence now supplements
the original oracle/native evidence. Meaningful reload/restart and structural
accessibility passed on the recorded targets; older iOS and spoken traversal
remain unverified, as detailed in the report. I1–I4 remain unchanged.
