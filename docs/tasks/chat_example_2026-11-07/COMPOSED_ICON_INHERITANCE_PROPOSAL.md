# Composed IconButton inheritance proposal

The owner approved the bounded amendment to ADR-0045 on 18 November 2026.
Before the amendment, Chat could fail during route preparation when the primary
phone symbol omitted its size. The implementation and application verification
are recorded below. [Accepted amendment](../../adr/0045-native-subtree-hosting-for-appbar-composition.md#accepted-bounded-amendment--composed-iconbutton-inheritance-18-november-2026)

## Verified contract and ownership

Flutter 3.47.2 resolves the button's state-dependent icon style and applies an
inherited icon theme to its content. `Icon` gives its explicit size and color
precedence over that theme. Natively's experimental direct iOS projection also
has platform-specific overrides. That projection retains its established
precedence. The proposed composed path applies explicit descendant properties
first, then admitted enclosing button and theme overrides, then the native
button defaults. Clearing a value recomputes that chain on the retained subtree.
Selection, disabled, focus, hover and press follow the existing control state
resolution where each state is available. Explicit symbol weight, direction,
local text scaling and app layout continue to use the existing Icon and layout
contracts. This admits no general-purpose `IconTheme` API.

- Dart owns composition, inheritance of explicitly supplied values, layout and
  retained identity. A composed caret may have its own size and weight.
- Natively owns the existing native subtree association and measurement cache.
  It carries a glyph's inherited/default fields through those boundaries.
- UIKit and MaterialButton own their defaults, native state transitions and
  appearance. The existing button is the sole input, accessibility and menu
  target. Native default tint comes from that live control. Existing passive
  composition limits on projected-image fade continue to apply.

## Evidence for the boundary

An iOS 26.4 UIKit probe used the built-in `phone.fill` resource in a system
button, a glass button and a stock bar item. The source image reported
19.67 × 17.67 pt. Applying an explicit 24 pt symbol configuration produced
27.33 × 25.33 pt. The mounted glass button allocated 24.67 × 24.00 pt to the
image at default size and 30.67 × 29.33 pt at an accessibility size. Its
detached fit for the accessibility case was 34.33 × 34.33 pt, and the mounted
fit was 39.00 × 39.00 pt. The stock source image size remained constant. The
navigation bar supplied its own effective content-size category. The resolved
image tint changed between light, dark, highlighted and disabled. A fallback
point size cannot recover these native metrics and colors. A detached control
must match the live button's effective traits before its fit can be used.

The Android factory already reads MaterialButton's native `iconSize` to size
its projected glyph and resolves the live color state list against the button
state. The composed reservation sets its icon size to zero. Capture the
underlying default before introducing that reservation. Use the same style and
the same local resource context for fitting and for the live button.

UIKit's public symbol configuration and Material's button contracts are the
platform references. [Apple symbol configuration](https://developer.apple.com/documentation/UIKit/configuring-and-displaying-symbol-images-in-your-ui?language=_1) · [Material icon buttons](https://github.com/material-components/material-components-android/blob/master/docs/components/IconButton.md)

## Minimum proposed change

1. Extend the existing hosted-button measurement contract with a versioned
   opt-in glyph fit using the configured control, glyph resource, explicit
   metric overrides and effective native traits. The result describes the
   logical glyph allocation needed by the current Icon layout node. Use the
   existing measurement context and cache invalidation. First validate that the
   existing native fitting context can reproduce mounted UIKit metrics for each
   admitted role. If it cannot, leave that role unsupported pending an approved
   way to get its effective metrics before layout.
2. Extend the existing hosted-subtree association to identify passive Icon
   leaves that need native defaults. The existing native Icon leaf installs
   the effective symbol configuration and tint for those fields. It paints
   through the same native owners as ordinary Icon. Use the existing native
   button appearance/state updates for default tint without replaying transient
   input state through Dart. Explicitly supplied icon colors retain their own
   precedence. Current direct projections keep their existing behavior.
3. Keep the prior explicit-only path on older hosts. Validate capability and
   structure before publication. No new mutation opcode, control, gesture
   listener, paint surface or navigation handshake is needed.

The existing whole-button fitting response only returns outer size and
baseline. The existing standalone symbol measurement requires an explicit
numeric point size. Neither response can describe the composed default glyph
from the actual control. Extending those existing responsibilities requires an
ADR-0045 amendment even though it adds no public widget or constructor field.

## Acceptance before claiming support

- Verify explicit versus inherited precedence, local versus themed overrides,
  style clearing and retained identity for normal and selected composition.
  Compare the Flutter API contract against the pinned 3.47.2 source while
  retaining the documented platform-specific projections in ADR-0038.
- Compare preferred glyph dimensions and paint against UIKit and Material
  reference buttons in light/dark, small/default/enlarged text, and the platform
  states. Check mixed explicit/inherited icons in the same composed subtree.
- Verify passive descendants remain outside hit testing and that the real Chat
  menu opens with the intended hit bounds, invokes its action, and returns. Run
  on the available iOS 26.4, 27.0, physical iPhone and Android targets when each
  is available for testing. A missing older host should be recorded explicitly.

## Implementation and verification

`natively_widgets` extends its existing configured-button and passive Icon
composition. The existing intrinsic service and FFI transport carry v26 glyph
fits, and the native subtree slot associates a glyph with its existing control.
The static AppBar and body fitting records continue to use v19 and v23.
On iOS 17 and newer, an interactive toolbar slot publishes its first offer
when UIKit mounts the button, even with an empty content reservation. This
gives the existing fit request the button's effective Dynamic Type category.
The navigation bar's own trait differed from the mounted button's at both
small and accessibility sizes. Previously the detached slot sent a positive
offer, the glyph fitter rejected the missing button traits with status
`-105`, and the destination rolled back before appearing.

UIKit legacy toolbar content uses the stock button's laid-out image bounds.
Its image view's unconstrained fit was larger than the actual toolbar image at
enlarged text size. Android captures `MaterialButton.iconSize` before reserving
space for composed content and resolves native tint against the live drawable
state. [Measurement and leaf record](../../FFI_ABI.md#composed-iconbutton-glyphs--subtree-capability-3-adr-0045)

The full Dart FFI package passed 170 tests, including a v26 response fixture,
mixed v23/v26 ordering, and v19 compatibility with subtree capabilities 1–3.
The focused widget run passed 83 tests across AppBar subtree composition,
navigation transactions and end-following lists. Android's five native button
tests passed, including stock MaterialButton comparisons across profiles,
light/dark, scale and state. In the running API 37 Chat app, the single call
target opened all three menu commands, Voice call opened its own page, native
Back preserved the draft, and the menu reopened.

On iOS 26.4, the rebuilt Chat app passed the same menu, Voice call, Back and
draft checks at the default and accessibility-large system text sizes. The
call control occupied a single accessible, hittable frame. Native XCTest
compared mounted UIKit buttons for legacy, plain, glass and prominent glass
at small, default and accessibility sizes in both appearances, including
explicit tint, state-dependent tint and retained image identity.

## Older-host compatibility

The delegated Chat review approved the experimental Natively extension
`IconButton.supportsComposedIconDefaults(BuildContext)` on 18 November 2026.
The Flutter 3.47.2 `IconButton`, including its filled, filled tonal and outlined
constructors, has no corresponding host query. The existing Icon and IconButton
audit in [ADR-0038](../../adr/0038-adaptive-native-icons.md)
still governs constructor parameters and properties. This proposal changes no
constructor, styling precedence, placement rule or rendered control.

`MenuAnchor.isSupported` is the existing public model for a read-only declaration
query. Its capability covers flat menus, including the action sheet on matched
iOS 16–17.3 hosts, and does not describe trigger glyphs. No public general host
capability lookup is available. `ButtonStyle`, `IconButtonTheme` and `IOSButtonStyle`
can supply explicit icon values. They cannot get a missing native glyph default
from a legacy host. `IconButton` owns the composed foreground and therefore the
query about inherited size, tint and weight in that foreground.

The query reads the nearest active native root's negotiated snapshot using
the same internal lookup as the menu query. It returns true for the exact admitted
subtree capability 3, which selects the configured glyph fit record v26. It
returns false for missing, inactive or detached roots, missing snapshots and
capability 0, 1, 2 or any unknown version. A nearer root takes precedence even
when it has no snapshot. This is a read of the current host, with no subscription,
new negotiation or native commands. Host ABI selection is fixed for the lifetime
of a successfully mounted host. Trait and metric refreshes may change glyph
results while leaving query admission unchanged. A subsequent call after a root
replacement reads the new host. The query describes inherited native glyph defaults
only. Existing placement, explicit-only composition and menu admission stay subject
to their own checks.

| Matched host | Query | Chat declaration |
| --- | --- | --- |
| Android and iOS 17+ with subtree capability 3 | True | Existing composed phone and secondary icon. Menu capability is checked independently by its owner. |
| iOS 16 with subtree capability 2 and flat-menu capability 6 | False | Direct adaptive phone in the same `MenuAnchor`, with the same tooltip and three actions. The native sheet presents the actions. |
| Missing or unknown subtree capability | False | Callers can choose the established direct icon when their placement and menu remain available. |

A new native-default mapping for iOS 16 would need to establish the mounted
control's glyph size, appearance and trait updates independently for the existing
UIKit toolbar-item path. Current admission keeps subtree capability 2 explicit-only
on iOS 16, and the recorded mounted comparison covers iOS 17+ machinery. An older
native library cannot decode or honor the v26 fit and passive glyph association.
Using an ordinary projected phone retains native styling and all call/menu actions
while omitting the secondary glyph. Chat chooses that fallback explicitly.
Applications targeting matched capability-3 hosts can keep their existing
declaration and rely on the button's native defaults.

`app_bar_subtree_test.dart` exercises the exact capability matrix on Android
and iOS, reads distinct roots without crossing their ownership, and verifies
detached nodes and retained element identity across metric refresh. Bootstrap
roots cannot be nested. The existing unsupported implicit-inheritance fixture
continues to reject the actual declaration on a capability-2 host.
`chat_example_identity_test.dart` checks the composed trigger and the iOS 16
fallback with one `MenuAnchor`, the same tooltip and the three action callbacks.
The live iOS 16 action sheet and native tap behavior remain open.

Glyph lookup stops at the nearest native presentation root or application root.
A composed glyph host is considered at that boundary before ending the search.
The Dart regression verifies nested presentation roots, updated defaults on a
retained owner and a branch moved between parents. Existing composed AppBar
tests continue to verify independent sizing and tint updates.
