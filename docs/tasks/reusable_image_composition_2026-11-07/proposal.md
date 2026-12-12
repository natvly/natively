# Reusable image composition — consolidated approval proposal

Status: **revised I1–I4 approved for implementation by the owner**, 7 November 2026.
The owner's explicit response was “Approve revised I1–I4”.
[ADR-0048](../../adr/0048-reusable-native-image-composition.md) records this
bounded decision. Approval does not establish runtime acceptance. Phase 15 remains open.

Owner-requested revision: I1/I4 now admit application placeholders and failure
replacement via frameBuilder/errorBuilder. I2/I3 contain the necessary bounded
source-owner clarification: loading must continue when a builder omits its pixels
child. Native rendering, existing acquisition, structural layout ownership and
stale-request protection remain unchanged. No progress protocol is proposed.

## Baseline at proposal time

`SizedBox`, `ClipOval`, `ClipRRect`, `Container`, `BoxDecoration`, alignment,
initials in `Text`, and asset/network `DecorationImage` exist. ADR-0045 live
subtrees already compose these in AppBar slots. ADR-0047 E2 extends the same
passive content host to body `IconButton.icon`/`selectedIcon`, with finite parent
maxima. At proposal time there was no `Image` widget and its supported-surface row was planned.
Decoration images paint an existing box and do not supply intrinsic image size.

The requested change belongs to `natively_widgets` (API, Element lifetime and
existing composition), `natively_layout` (pure image sizing from supplied
dimensions), native hosts (acquisition, decoding and presentation), and existing
model/FFI/composition-root capability plumbing. CLI asset synchronization remains
the owner of managed assets. No runtime adapter or navigation change is proposed.

Existing abstractions inspected:
- `decoration_image.dart`: `ImageProvider`, `AssetImage`, `NetworkImage`, URI and
  scale identity; existing `BoxFit` and `ImageRepeat` enums.
- `decorated_box.dart`, `container.dart`, `clip_widgets.dart`, existing layout
  constraints and leaf nodes, `NativeControl`/`NativeControlElement`.
- iOS `bundledAssetImage`, `loadImage`, `NodeDecorationState`, image fit rectangle
  calculation and decoration layers.
- Android `loadImage`, `decodeImageBytes`, `NodeDecorationState`, managed asset
  paths and `NativelyBoxDecorationDrawable` image fitting.
- `_HostedContentElement`/`_HostedRootElement`, preferred/final slot sizing,
  configured native button fitting, AppBar hosting and passive-leaf validation.
- CLI `asset_sync.dart`, measurement capability negotiation, existing native
  event payload copying and deferred post-commit event handling.

Reason a new abstraction is necessary:
- A public `Image` is the missing leaf. Extending `DecorationImage` to determine
  structural size would change the existing decoration contract.
- One pure image layout node is needed to size the pixels child from decoded dimensions without
  making layout call native APIs. Existing proxy layout has no intrinsic aspect
  ratio; generic native leaves have no source loading lifetime.
- Reuse the existing per-host image acquisition/resolution code, sharing its
  implementation between decoration and the image leaf where necessary. Do not
  add another fetcher, decoded-image cache, subtree host, renderer or coordinator.
- The retained source lifetime must outlive a builder's optional pixels child.
  Reuse one private UIView/NativelyViewGroup composition container around the
  actual builder result to own the existing loader. A loader owned only by the
  omitted child would never start while a placeholder is displayed. Do not keep
  a second hidden/offstage image or change placeholder layout to force loading.

## I1 — exact initial public API

The following is the proposed **entire admitted constructor surface**, not
pseudocode suggesting additional parameters. Types come from existing Natively
packages, except the two precisely pinned builder typedefs below. Nullable
dimensions default to null; effective fit is `BoxFit.contain`.

```dart
const Image({
  Key? key,
  required ImageProvider image,
  ImageFrameBuilder? frameBuilder,
  ImageErrorWidgetBuilder? errorBuilder,
  String? semanticLabel,
  bool excludeFromSemantics = false,
  double? width,
  double? height,
  BoxFit? fit,
  AlignmentGeometry alignment = Alignment.center,
  bool matchTextDirection = false,
});

Image.asset(
  String name, {
  Key? key,
  double? scale,
  ImageFrameBuilder? frameBuilder,
  ImageErrorWidgetBuilder? errorBuilder,
  String? semanticLabel,
  bool excludeFromSemantics = false,
  double? width,
  double? height,
  BoxFit? fit,
  AlignmentGeometry alignment = Alignment.center,
  bool matchTextDirection = false,
});

Image.network(
  String src, {
  Key? key,
  double scale = 1.0,
  ImageFrameBuilder? frameBuilder,
  ImageErrorWidgetBuilder? errorBuilder,
  String? semanticLabel,
  bool excludeFromSemantics = false,
  double? width,
  double? height,
  BoxFit? fit,
  AlignmentGeometry alignment = Alignment.center,
  bool matchTextDirection = false,
});
```

Admit the corresponding stored properties `image`, `frameBuilder`, `errorBuilder`, `semanticLabel`,
`excludeFromSemantics`, `width`, `height`, `fit`, `alignment`, and
`matchTextDirection`, plus inherited key/normal Widget behavior. Convenience
constructors retain the existing `AssetImage`/`NetworkImage` provider identity.
`Image(image: ...)` initially admits those two concrete providers only; file,
memory and custom provider requests fail clearly. Their existing use in
`DecorationImage` is unaffected. In this slice AssetImage.package must be null;
direct provider construction does not bypass the deferred package-asset contract.

All seven existing BoxFit values and directional alignment are admitted. Resolve
alignment against current Directionality. `matchTextDirection: true` mirrors
image pixels in RTL within the same allocated box; it does not mirror the outer
clip or native button. Size is independent of fit and alignment.

Asset limitation requiring explicit acceptance: resolve one **exact managed
asset key**, as existing `AssetImage` does. Null asset scale resolves to 1.0;
explicit positive finite scale changes logical intrinsic size. No density variant
selection, `DefaultAssetBundle`, package-asset discovery or `bundle` parameter is
admitted in this slice. This differs from Flutter's null-scale asset resolution.
Network sources are http/https; use existing native platform transport policy.
No arbitrary headers, Flutter ImageCache guarantee, eviction or prefetch API.

```dart
typedef ImageFrameBuilder = Widget Function(
  BuildContext context,
  Widget child,
  int? frame,
  bool wasSynchronouslyLoaded,
);

typedef ImageErrorWidgetBuilder = Widget Function(
  BuildContext context,
  Object error,
  StackTrace? stackTrace,
);
```

frameBuilder can return the supplied child, wrap it with ordinary widgets, or
replace it completely. frame is null before decoding and 0 after the first
admitted static image is ready. It remains 0 for that source. Returning a
placeholder does not suspend loading. errorBuilder returns an ordinary widget
and takes precedence after failure: frameBuilder does not wrap its result.
These are build callbacks, not one-shot notifications; normal rebuilds can invoke
them again. Callback exceptions propagate normally.

All first image deliveries are asynchronous to Dart: even native cache hits are
reported after native commit and rebuilt on a later framework turn. Therefore
wasSynchronouslyLoaded is accurately **false**, including for cached assets.
This is a declared availability/timing distinction, not a fabricated cache flag.

loadingBuilder remains deferred. In pinned Flutter its progress argument can be
null both before any bytes arrive and after completion. A loading placeholder
uses frameBuilder's frame instead. Do not expose a permanently-null progress
callback, invent percentages, or add ImageChunkEvent/download progress merely to
support a placeholder. Animated frames and byte progress are separate later work.

Width/height are finite and nonnegative; scale is finite and positive. Reject
invalid inputs in release as well as debug. Explicit infinite width/height are
not admitted; applications can request expansion using existing constraints.
The complete pinned-baseline classification is in [api-audit.md](api-audit.md).

Exact runnable target after approval/implementation:

```dart
SizedBox(
  width: 48,
  height: 48,
  child: ClipOval(
    child: Image.network(
      profileUrl,
      fit: BoxFit.cover,
      semanticLabel: 'Profile photograph',
    ),
  ),
)

ClipRRect(
  borderRadius: BorderRadius.circular(12),
  child: Image.asset(
    'assets/profile.png',
    width: 48,
    height: 48,
    fit: BoxFit.cover,
    excludeFromSemantics: true,
  ),
)

Container(
  width: 48,
  height: 48,
  alignment: Alignment.center,
  decoration: const BoxDecoration(
    color: Color(0xff673ab7),
    shape: BoxShape.circle,
  ),
  child: const Text(
    'BE',
    style: TextStyle(color: Colors.white, fontSize: 18),
  ),
)

IconButton(
  tooltip: 'Open profile',
  onPressed: openProfile,
  icon: SizedBox(
    width: 32,
    height: 32,
    child: ClipOval(
      child: Image.asset(
        'assets/profile.png',
        fit: BoxFit.cover,
        excludeFromSemantics: true,
      ),
    ),
  ),
)
```

`Colors.deepPurple` is absent from Natively's palette. The literal above is the
same ARGB color; no palette expansion is proposed. Extracted demo subtrees will be
dedicated widget classes. These same compositions go in body/list content and
existing AppBar leading/actions, with no new placement API.

### Concrete placeholder and replacement composition

The complete dedicated widget classes, including the source-switching example,
are in [the compiled Flutter reference](oracle/lib/avatar_contract.dart). It is
evidence for the proposed API, not a runnable Natively implementation yet.

Inside a reusable ProfileAvatar, constrain **all** branches with the outer box:

```dart
SizedBox(
  width: 48,
  height: 48,
  child: ClipOval(
    child: Image.network(
      url,
      fit: BoxFit.cover,
      semanticLabel: 'Profile photograph for BE',
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) =>
          frame == null ? const ProfileInitials(initials: 'BE') : child,
      errorBuilder: (context, error, stackTrace) =>
          const ProfileInitials(initials: 'BE'),
    ),
  ),
)
```

ProfileInitials is a dedicated StatelessWidget using the same Container,
alignment, circle decoration and Text composition shown above. Its meaningful
text label is 'Profile initials BE'. The frameBuilder returns that widget while
loading, returns the actual supplied image child on success, and errorBuilder
returns initials after failure. Any other ordinary widget can replace initials;
there is no framework-defined avatar/fallback type.

For the ordinary native button, use the same composition at 32 points and exclude
its image/initials semantics (ProfileAvatar.decorative sets those properties):

```dart
IconButton(
  tooltip: 'Open profile',
  onPressed: onOpenProfile, // null means disabled; current callback is retained.
  icon: ProfileAvatar(
    url: selectedProfileUrl,
    initials: 'BE',
    size: 32,
    decorative: true,
  ),
)
```

The native button remains the sole accessible action during loading, success,
failure and replacement. Its existing subtree suppression remains authoritative.
An ordinary body button still requires finite parent maxima, e.g. a 64×64
SizedBox; AppBar hosting still supplies its own inner allocation.

The source-switching example uses a stable `ValueKey('body-profile')` and updates
the URL with setState. Do not key Image by URL to force a new lifetime. The exact
required behavior under controlled delayed responses is:

| Sequence | Visible result | Stale completion rule |
| --- | --- | --- |
| A1 pending | Initials, frame=null | — |
| A1 succeeds | Image child, frame=0, synchronous=false | — |
| Replace with B2 pending | Initials; old pixels and error cleared | Ignore all A1 ready/failure events. |
| B2 fails | errorBuilder's initials or another ordinary widget | Do not reinstate A1. |
| Replace with A3 pending | Initials, previous failure cleared | A1 remains stale even though its URL matches A3. |
| A3 succeeds | Current A child, frame=0 | Ignore B2 and A1, including queued events. |

This is the proposed Natively per-acquisition requirement, not a claim that
Flutter ImageCache starts another network request for every A → B → A sequence.

## I2 — sizing and native presentation

Ownership analysis:
- Dart owns immutable source/style configuration, builder selection and the
  application placeholder/error widget trees.
- Natively owns retained Element/native identity, structural constraints, size,
  position and application of verified native intrinsic information.
- Native platform owns resource acquisition/decoding, platform caches, image
  presentation and clipping primitives. Existing native buttons own hit testing,
  activation, enabled state, accessibility action, feedback and their backgrounds.

Platform requirement being satisfied:
- UIKit UIImageView and Android ImageView display native decoded images; their
  intrinsic size must not make native layout the owner of Row/Column/Flex or
  existing subtree geometry. Acquisition completes asynchronously and cancellation
  does not establish that an already scheduled completion is harmless.

Why existing ownership is insufficient:
- Existing decoration acquisition never returns dimensions to structural layout.
  A URI/current-view check also cannot distinguish an old A request after A → B → A.
  It establishes source equality, not acquisition lifetime identity.

Extend existing layout helpers if they can express this cleanly; otherwise add
one pure image leaf node for the default pixels child. Its input is decoded oriented pixel width/height and
provider scale, never UIKit/Android objects or FFI. Fold requested width/height
into parent constraints. With no decoded image, choose the effective constraints'
smallest size. With decoded data, constrain the logical intrinsic extent while
attempting to preserve its aspect ratio, following recorded Flutter oracle cases.
Both explicit dimensions can intentionally change the allocated aspect ratio;
fit then determines pixels within that rectangle. Parent constraints win. An
unbounded maximum is legitimate when a finite intrinsic size exists. Invalid
constraints still fail. Do not use screen dimensions or invented intrinsic sizes.

For the default pixels child, pending/failure with no dimensions can therefore be 0×0 under completely loose
constraints. That is a defined constraint result, not a fallback for invalid
geometry. Tight 48×48 remains 48×48 before and after loading. One explicit width
without decoded data does not invent the missing height. Initial asset decoding
may also cause a later layout turn; no synchronous asset layout guarantee.

A builder replacement has its own ordinary layout. Image.width/height apply to
the supplied pixels child, not to an arbitrary widget returned by frameBuilder or
errorBuilder. An outer SizedBox constrains every branch in the examples. Preserve
normal keys/reconciliation within each branch; replacing initials with pixels
does not promise to retain the removed placeholder State.

Keep mutation ABI8, NATE and NATM/NATR23 unchanged. Use one private retained
`UIView`/NativelyViewGroup source container around the actual builder output.
It never paints image pixels or becomes an accessibility stop. Its structural
layout is an ordinary proxy of that output. The existing loader stores its
decoded result here even when a builder omits the pixels child.

Admit logical view type
`UIImageView`, mapped to a noninteractive UIImageView-based native leaf on iOS
and ImageView on Android. Use existing image rectangle calculations and native
image presentation (UIKit image geometry and Android MATRIX), with native
clipping to the allocated image box. An inner native image view may be necessary
for arbitrary alignment/cropping; it is a presentation detail, never a structural
layout child or an independently reconciled node. Do not manually redraw image
pixels into snapshots. Outer ClipOval/ClipRRect remain their current native owners.

Native intrinsic/adjustViewBounds behavior never resizes the canonical frame.
Native view creation/geometry stays on the UI thread. Expand existing passive
subtree admission to this leaf. Reuse preferred/final geometry and existing
native button fitting; no native button API, style, feedback or background change.
Source/fit/label/builder updates preserve the Image State and source-container
identity. A pixels leaf is retained while the builder keeps that compatible
branch; deliberate replacement/removal follows normal reconciliation. Loading
can invalidate preferred content size through the existing dirty/layout path;
the button/AppBar still supplies the final inner allocation.

Acquisition begins when the source owner is natively published, independent of
whether its builder included the pixels child. A body source owner can have a
valid 0×0 frame and still acquire. Existing AppBar slot publication still needs
an actual positive offer before descendants are published; do not bypass it to
preload images. The fixed outer size/placeholder in the examples avoids depending
on an unpublished image to establish that initial offer. No invisible extra
image, detached surrogate, forced dimensions or new publication mechanism.

## I3 — bounded optional capability and metadata contract

Add optional C export `natively_<platform>_image_abi_version()` returning **1**.
Its absence/zero/unknown rejects use of this Image leaf before effects with an
actionable unsupported-host error. Carry `nativeImageVersion` in the existing
decoded measurement/context plumbing, as other optional view capabilities do;
do not add a new measurement service or binary measurement record.

Use existing CREATE_NODE, SET_PROPERTY and registered native events. Keep source
ownership separate from the optional pixels child. These private properties are
separate from decoration properties:

| Name | NativeValue | Meaning / null reset |
| --- | --- | --- |
| `imageSource` | UTF-8 JSON string `[1,token,uri,scale]` | On the retained source container only. Atomic source identity; null clears decoded data and invalidates outstanding work. token is 16 lowercase hexadecimal digits in positive signed-64 range. |
| `imageOwner` | UTF-8 JSON string `[1,ownerNodeId,token]` | On the pixels leaf only; ownerNodeId uses the existing node-ID range, encoded as 16 lowercase hexadecimal digits. Binds to its ancestor source container's current decoded result without fetching, decoding or copying pixels again. Null clears the binding. |
| `imageFit` | int 0..6 | Existing BoxFit order; null restores **contain (1)** on this leaf. DecorationImage retains its existing scaleDown default. |
| `imageAlignment` | string `x,y` | Existing finite numeric alignment encoding; null restores center. Dart resolves direction. |
| `imageMirror` | bool | Resolved RTL mirroring; null restores false. |
| `imageSemanticLabel` | string | Label, including empty; null clears. |
| `imageExcludeSemantics` | bool | null restores false; enclosing native button/slot suppression still takes precedence. |

The mounted Element allocates a fresh internal source token on actual source
identity change (URI or scale), not on rebuild/fit/label changes. Tokens are not
reused during a root lifetime; exhaustion fails clearly. The token is not an
application API, navigation epoch, replay queue or desired-state coordinator.

Register internal event `imageState` on the source container. Its copied UTF-8
JSON payload is exactly `[1,token,status,pixelWidth,pixelHeight,errorCode]`.
`status=1` means
ready, positive finite integral oriented pixel dimensions, errorCode=null;
`status=2` means failed, dimensions=null and errorCode one of `transport`, `http`,
`decode`, `asset`. Bound payload length to 1024 bytes; it contains no response
body or raw credentials. No pending event or progress stream is needed: Dart
already knows it requested a new source. No native event exposes a new public
listener API. Dart uses ready/failure to rebuild the latest widget's builders.

Before ready, a present pixels child has no imageOwner binding and paints no
pixels. After ready, the ordinary Dart rebuild publishes the binding, or creates
the child if the builder previously returned only a placeholder. This uses the
same decoded native result; it adds no hidden image, subscriber registry or
second acquisition. A binding must name an ancestor source container in the same
root, with a matching current token and ready decoded image. Validate the complete
prospective batch tree before effects. Replacement clears old bindings/pixels
with the source change; late ready events cannot bind an old decoded result.

Hosts validate source schema/types/version/scale/token/scheme and all properties
in existing batch prevalidation. Unknown fields, malformed metadata or mismatched
capability fail clearly. Validate before launching a request. Apply source changes
once per committed effective descriptor. Ready/failure uses existing event
dispatch, payload copying and commit-generated deferral. Sync asset completion
must follow that same deferral rule, never re-enter a native commit.

Accept completion only if the registered view, current native state/load identity
and current source token still match. Dart independently ignores metadata for an
old token or disposed Element; validate dimensions before handing them to layout.
Cancel/close resources on replacement, clear, deletion and reset where native
transport permits it. Correctness rests on identity checks even when cancellation
races. Apply the same minimal per-load identity rule to the reused decoration
loader, closing its A → B → A hole without changing public decoration behavior.
No retained pointer escapes an event callback. Same model on FFI/dev transports.

## I4 — loading, defaults, accessibility and compatibility

On replacement, immediately clear old pixels, old intrinsic information, frame
and prior error (`gaplessPlayback=false` behavior). The latest frameBuilder sees
frame=null and may display initials or any other ordinary widget while loading.
Success supplies frame=0; returning child replaces the placeholder with native
pixels. A current failure invokes the latest errorBuilder directly instead of
frameBuilder. Updating a builder alone rebuilds from current state without
restarting acquisition. Source changes clear failure and retry as a new source
lifetime; equal-source rebuilds do not retry.

errorBuilder receives an ordinary Dart Exception whose sanitized message includes
the stable failure category (`transport`, `http`, `decode` or `asset`), and
stackTrace=null. Native acquisition has no Dart exception stack to supply. There
is no promise of Flutter's concrete NetworkImageLoadException type or fabricated
Dart stack. The builder owns handling the failure; do not also report it as an
unhandled framework error. Reused acquisition reports failure to its consumer:
decoration keeps its existing diagnostics, while Image reports an actionable
framework diagnostic only when errorBuilder is absent. No second loader is added.

Without builders, pending/failed default pixels remain transparent and parent
decoration stays visible. After an unhandled failure, frameBuilder (if supplied)
continues to see frame=null around that blank child; unlike Flutter debug mode,
Natively does not insert Flutter's debug error widget. Provide errorBuilder to
choose distinct failure content. Invalid source arguments/layout invariants and
exceptions thrown by application builders still fail clearly; they are not image
load failures to silently catch. There is no automatic retry, crossfade,
progressive loading or preservation of the previous source. Removing/reinserting
starts a normal new lifetime. Compatible reload retains Image State, source/load
and compatible native identity; restart/reset dispose and invalidate them.

Reuse existing native caching behavior: iOS managed UIImage resource cache and
URLSession's native HTTP behavior; Android current asset decode/HttpURLConnection
path. There is no verified shared decoded network bitmap cache on Android.
Do not invent one or promise Flutter's cache-all-images behavior. Network security,
transport availability and URL failures remain platform policy. PNG/JPEG static
images are the initial verified format target. Other formats are native decode
capabilities; animated/multiframe playback is not admitted (first decoded still
frame only). Exact Flutter filtering or color-managed pixel parity is not claimed.

`excludeFromSemantics=true` wins over any label on the supplied pixels child.
Otherwise that child exposes the native image role with its current label (empty
if null); callers should label meaningful images and explicitly exclude
decorative ones. As in pinned Flutter, the supplied child includes image semantics
before frameBuilder runs. A replacement or errorBuilder result owns its own
semantics: do not silently attach an image role or the old image label to initials.
The retained source container is always semantically transparent. Match Flutter's
semantic intent, not an identical VoiceOver/TalkBack utterance. Passive leading content keeps
existing suppression. Hosted IconButton content is suppressed as a subtree so
the named native button is the sole focus/action. Disabled state/current callback
remain the existing control owners. Plain body images never acquire a tap handler.

Use long-established native APIs across the repository's existing iOS/Android
floors; no deployment-floor change or newer-OS-only API is required. Existing
minSdk24 ImageDecoder fallback stays in place. Prove dimensions, fit, accessibility
and disposal at available runtime boundaries; record older unavailable targets as
unverified rather than silently widening admission. Existing AppBar/native button
compatibility qualifications continue to apply.

## Validation and stop boundaries

Independent work before approval: source/contract audit, pinned Flutter oracle,
controlled fixtures and a runnable baseline composition using existing public
APIs. No Image leaf, protocol or capability production edits before approval.

After approval, tests first where practical:
- Export independent pinned Flutter sizing cases, including pending/ready,
  explicit one/two dimensions, constrained/unbounded axes, scale and fit
  independence. Test all fits/directional alignment and clipping with native
  rendered asymmetric square/non-square fixtures, not geometry assertions alone.
- Controlled local HTTP/URLProtocol asset/failure/delayed A → B and A → B → A,
  clear, remove/reinsert, ready/failure metadata and malformed protocol cases.
- Dart layout/conformance, provider identity, latest callbacks, State/native
  retention and reload. Native metadata never directly changes structural frames.
- Builders that wrap, retain or omit the pixels child; request starts/continues
  while omitted; null→0 frame; error precedence and latest error/frame builder;
  arbitrary replacement sizes versus Image.width/height; cleared state on source
  replacement; handled/unhandled failures; no duplicate request after success.
- Native matched image views/buttons, including background/style/disabled state;
  meaningful/decorative image and single-button accessibility traversal.
- Separate runnable example: list/body, leading/actions, expanded/collapsed/narrow,
  theme/text scale/RTL, source switching, failure and lifecycle controls. Locally
  generated fixtures only; preserve Counter, personal assets and signing settings.
- Formatting, focused analysis, relevant Dart/native suites, source registration,
  managed asset packaging and installed-host capability checks.

Use only existing approved **unoccupied** devices. No device creation/clones,
physical device use, cross-chat messages, staging, commit or push. Tooling must not
auto-create test devices. If no unoccupied required runtime exists, report that
acceptance gap and leave full support/phase completion open. Update supported
surface only for checked behavior after tests pass; separate fresh evidence,
reused ADR-0045/0047 evidence, deferred APIs and unavailable validation.

## Sources and audit provenance

Flutter API verified: `Image`, `.asset`, `.network`, `.file`, `.memory`, their
stored properties and RenderImage sizing, from the pinned local SDK source.
Flutter baseline: 3.47.2 / Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, engine
`a804b261645ef8c13eb3d5c44a5c2fb0340c5539`.
Intentional deviations: exact managed asset resolution; no Flutter image stream
or cache contract; native sampling; narrower constructors/providers; finite
explicit dimensions; always asynchronous first delivery; native failure Exception
with null Dart stack; no Flutter debug error widget; native semantic announcements
and existing host limitations. loadingBuilder/byte progress and animation remain
deferred, not silently accepted with ignored behavior.

Independent native references:
- [Apple UIImageView](https://developer.apple.com/documentation/uikit/uiimageview)
  documents native image display, content modes, scaling and placement.
- [Android ImageView](https://developer.android.com/reference/android/widget/ImageView)
  documents native bitmap display, MATRIX/image matrix and content descriptions.
- [Apple URLSessionTask.cancel](https://developer.apple.com/documentation/foundation/urlsessiontask/cancel())
  documents asynchronous cancellation; request identity remains necessary.
These establish native owners, not proof that unimplemented Natively mappings pass.
