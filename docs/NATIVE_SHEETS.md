# Native modal sheets

`NavigationPresentation.sheet()` presents a real UIKit sheet on iOS or a stock
Material Components `BottomSheetDialog` on Android. The API is experimental.
The same value works on `NativeRoute<T>`, `NavigationPage<T>` and
`NativePageRoute<T>`. A sheet requires an existing page presenter; stacked
sheets and pages pushed inside a sheet are not admitted by the current Navigator.

## Start with native defaults

Use `presentation: const .sheet()` when you do not need customization. Natively
assigns no sheet options. UIKit chooses its stock large detent; Android retains
its theme and Material library opening/peek behavior. Natively no longer forces
medium plus large on iOS. Empty `IOSSheetOptions()` or `AndroidSheetOptions()`
objects have the same meaning as omission.

Null means **do not set the native property**, not “write a Natively default.”
This matters across OS versions and app themes. Providing only `ios:` leaves
Android defaults untouched, and conversely. Both option objects are validated
regardless of the platform on which the application runs.

## Declare resting positions

Use the same presentation value for a routed, declarative or imperative
sheet. `initialStop` is optional and applies only when the route opens.

```dart
final picker = NavigationPresentation.sheet(
  stops: const [.content, .full],
  initialStop: .content,
  ios: IOSSheetOptions(prefersGrabberVisible: true),
  android: AndroidSheetOptions(showDragHandle: true),
);

final noteEditor = NavigationPresentation.sheet(
  stops: const [.full],
  ios: IOSSheetOptions(dismissible: false),
  android: AndroidSheetOptions(dismissible: false),
);

final threePositions = NavigationPresentation.sheet(
  stops: [SheetStop.height(120), SheetStop.fraction(0.5), SheetStop.full],
  initialStop: SheetStop.fraction(0.5),
);
```

| Stop | Size |
| --- | --- |
| `.content` | Fits the child's ordinary layout, capped at the available height. Use it alone or with `.full`. An expanding `Scaffold` can fill the offer and reach the same position as `.full`. |
| `.height(120)` | Requests a 120 logical-pixel viewport. The native maximum can reduce it as the window changes. |
| `.fraction(0.5)` | Requests half the available native extent. A fraction of one is equivalent to `.full`. |
| `.full` | Uses the platform's available sheet extent. Layout still receives its safe areas and keyboard insets. |

For a short picker, use a shrink-wrapped child, such as a column with
`mainAxisSize: MainAxisSize.min`. For the Notez-style editor, use `.full`
with an expanding `Scaffold` and a multiline `TextField`. Put longer content
inside a scroll view when it must remain reachable at a smaller stop.

Supply a nonempty list with unique stops. Put `.full` last. Heights must be
positive and finite, and fractions must be in `(0, 1]`. Values in the same
numeric family increase in authored order. Native layout sorts physical
positions as the window changes and merges coincident positions. Without an
initial selection, the sheet opens at the first authored stop. If two authored
stops coincide, they have one resting height. During rotation and resizing,
native selection follows the ordered physical positions. The opening request
does not reapply after a drag, keyboard change or resize.

The dimensions refer to native logical layout. System insets, density rounding
and compact adaptation affect the painted bounds. iOS 16+ uses native detents.
iOS 15 opens shared custom stops at native large. Android supports up to three
shared positions through the Material behavior. To target an unsupported Android
combination, choose native options explicitly or use fewer shared stops.

`IOSSheetOptions.detents` supplies iOS-only stop and opening choices. An
iOS `initialDetent` requires an explicit iOS list when shared stops are present.
On Android, set `useSharedStops: false` to opt into native opening and geometry
options such as `peekHeight` or `initialState`. When shared stops apply, fields
that would change those positions are rejected. Appearance and dismissal options
still apply. Programmatic pop remains available after native dismissal is disabled.
To have a list scroll at a smaller resting position, use the platform option
that keeps the native scroll gesture from expanding the sheet. On Android,
set `draggableOnNestedScroll: false`. On iOS, set
`prefersScrollingExpandsWhenScrolledToEdge: false`.

`Navigator.sheetStopSupportOf(context)` returns `.unavailable` on an older
host, `.fullOnly` for iOS 15 and `.custom` when custom native positions are
available. Use omitted stops or the existing platform options with an older host.
Rebuild the native host to opt into the shared configuration. The runnable
[Counter fixture](../examples/counter/lib/native_sheet_stops_main.dart)
contains all three recipes and both route entry paths.

## Routed and imperative example

This complete example uses the same configuration on both entry paths. Replace
`presentation` with `const NavigationPresentation.sheet()` for native defaults.

```dart
import 'package:natively/natively.dart';

final presentation = NavigationPresentation.sheet(
  ios: IOSSheetOptions(
    detents: [.medium, .large],
    initialDetent: .large,
    prefersGrabberVisible: true,
  ),
  android: AndroidSheetOptions(
    initialState: .expanded,
    showDragHandle: true,
    accessibilityPaneTitle: 'Choose a value',
  ),
);

void main() {
  runApp(
    NativeApp.router(
      router: Router(
        defaultLocation: '/',
        routes: [
          NativeRoute(path: '/', builder: (_, _) => const Home()),
          NativeRoute<int>(
            path: '/choose',
            presentation: presentation,
            builder: (_, _) => const ChoiceSheet(),
          ),
        ],
      ),
    ),
  );
}

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => HomeState();
}

class HomeState extends State<Home> {
  String result = 'No choice yet';

  Future<void> open(bool routed) async {
    final int? value = routed
        ? await Navigator.pushPath<int>(context, '/choose')
        : await Navigator.of(context).push<int>(
            NativePageRoute<int>(
              presentation: presentation,
              builder: (_) => const ChoiceSheet(),
            ),
          );
    if (!mounted) return;
    setState(() => result = value == null ? 'Dismissed' : 'Selected $value');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Text(result),

            TextButton(
              onPressed: () => open(true),

              child: const Text('Open routed sheet'),
            ),

            TextButton(
              onPressed: () => open(false),

              child: const Text('Open imperative sheet'),
            ),
          ],
        ),
      ),
    );
  }
}

class ChoiceSheet extends StatelessWidget {
  const ChoiceSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton(
        onPressed: () => Navigator.of(context).pop<int>(42),

        child: const Text('Choose 42'),
      ),
    );
  }
}
```

A custom RouterDriver uses the identical `presentation:` value in its
`NavigationPage<int>(key:, location:, configuration:, builder:, presentation:)`.
The imperative route retains `builder`, `settings`, one-use route ownership and
its typed `popped` future. Programmatic `pop<int>(42)` completes the typed result
with 42 after settlement. Native user dismissal completes it with null, once.
A failed push completes with an error, not a successful null result.

## Configuration lifetime

Options configure native creation. `initialDetent` and `initialState` do not
control the live selected height. UIKit and Material own subsequent dragging,
scroll expansion, keyboard adaptation and animation.

Value-equal configurations—including newly allocated equal option objects—retain
native presentation identity. Changing sheet options while retaining the same
logical route fails before native work. Remove that route and open a new one to
change options. This includes changing initial selection during hot reload.
Ordinary content rebuilds and equal hot-reload configurations retain compatible
State, native editor identity and platform-owned selection. Existing explicit
page/modal/sheet **kind** replacement is a separate navigation contract.

Do not use options as a live sheet controller. There is no selected-height stream,
Dart drag state, arbitrary animation controller or synchronous Dart resolver.

## iOS options and versions

Dimensions are iOS points. Null preserves native behavior for every row.

| Option | Native meaning and constraints |
| --- | --- |
| `detents` | Nonempty, immutable copy of 1–32 ordered stops; unique identifiers. System `medium`/`large`, or ascending custom heights/fractions optionally followed by large. |
| `initialDetent` | An equal enabled stop; with omitted detents only large is enabled. Null lets UIKit choose its smallest active stop. Applied once. |
| `prefersGrabberVisible` | Native grabber, including UIKit accessibility resizing behavior. |
| `prefersScrollingExpandsWhenScrolledToEdge` | UIKit scroll-at-edge expansion. No Dart gesture interception. |
| `prefersEdgeAttachedInCompactHeight` | Requests native edge attachment instead of the default compact-height adaptation. |
| `widthFollowsPreferredContentSizeWhenEdgeAttached` | Lets preferred width influence edge-attached sheets; ignored by UIKit in compact-width, regular-height environments. |
| `preferredContentWidth` | Finite positive preferred width, not a forced frame. Its effect depends on native presentation mode and traits. |
| `preferredCornerRadius` | Finite nonnegative preferred radius; zero requests square corners. UIKit controls when the preference applies. |
| `prefersPageSizing` | iOS 17+: native property. iOS 15–16: native page/form presentation styles. Omission retains the OS-specific default. |
| `dismissible` | False sets `isModalInPresentation`; programmatic pop remains available. No Dart veto callback is introduced. |

System detents and other listed properties have native iOS 15 mappings. UIKit's
medium stop becomes inactive in compact height. This is native adaptation, not a
missing Natively height. Custom detents require iOS 16:

- `IOSSheetDetent.height('compact', 240)` requests a fixed safe-area height,
  capped at the native available maximum as the container shrinks.
- `IOSSheetDetent.fraction('compact', .35)` uses a fraction of the native maximum.
  The value must be in `(0, 1]` and is resolved again by UIKit as its container adapts.
- Heights exclude UIKit's bottom safe area; UIKit adds it when edge-attached.
- On iOS 15, custom stops collapse to one native large stop. A custom initial
  selection resolves to large. The content and modal remain usable, but custom
  sizing is unavailable. The minimum-target build and mapping policy are tested;
  no iOS 15 simulator runtime is installed for a device-level claim.

Custom identifiers contain 1–128 UTF-16 code units and cannot use `medium` or
`large`. Use the same detent value in `detents` and `initialDetent`. Mixed custom
height/fraction families or mixed medium/custom lists are not admitted: their
order can reverse as native size changes. This limitation avoids an additional
live sorting/selection policy. It is not a claim that UIKit lacks custom resolvers.

## Android options

The mapping uses pinned Material Components Views **1.14.0**, Android API 24+.
Dimensions are logical pixels (dp), converted at the actual native density;
maximum dimensions must remain representable as positive native pixel sizes.

| Option | Native meaning and constraints |
| --- | --- |
| `initialState` | `.collapsed`, `.expanded` or `.halfExpanded`; applied once. Hidden/dragging/settling are not visible initial states. |
| `fitToContents` | Native content-fitting expanded height. Explicit false is required for half-expanded state, ratio and expanded offset. |
| `peekHeight` | Finite nonnegative collapsed height, or `AndroidSheetOptions.peekHeightAuto` for Material's own automatic calculation. |
| `halfExpandedRatio` | Strictly between zero and one, also at native float precision. Requires `fitToContents: false`. |
| `expandedOffset` | Finite nonnegative expanded top offset. Requires `fitToContents: false`; native inset policy still applies. |
| `maxWidth`, `maxHeight` | Native upper limits; not forced content sizes or device-size substitutes. |
| `draggable` | Native drag enablement. It does not disable programmatic navigation or all other dismissal paths. |
| `draggableOnNestedScroll` | Native nested-scroll dragging policy. |
| `skipCollapsed` | Material's hide-path policy; does not select an expanded initial state. Conflicts with `dismissible: false`. |
| `dismissible` | Coordinates native dialog cancellation and drag-to-hide. False still permits programmatic Navigator.pop. |
| `dismissOnTouchOutside` | Native outside/scrim cancellation; true conflicts with `dismissible: false`. Null preserves the native dialog policy. |
| `showDragHandle` | Adds the actual Material `BottomSheetDragHandleView`, reserving its measured chrome height above route content. False/null adds no handle. |
| `accessibilityPaneTitle` | Native pane label, 1–256 UTF-16 code units and not whitespace-only. |

Separate contradictory hideability/cancelability switches are intentionally not
exposed. Native Back, predictive Back where available, scrim and keyboard behavior
remain Material's. An expanding body may extend below the initial collapsed fold;
users reveal it by native expansion/scrolling. Short content continues to use the
existing content-measurement contract. A sheet's visible MediaQuery viewport is
not the maximum height offered to its content.

## Design, accessibility and adaptive layout

The implementation follows native ownership rather than copying a screenshot.
Apple's sheet guidance motivates task-focused modal content, appropriate detents
and a grabber when resizing is useful. Material's overview/guidelines/specs cover
modal versus standard sheets, content, scrim, expansion, larger displays and native
system insets. Its accessibility guidance requires alternatives to drag-only
resizing and appropriate focus/labels. The optional native handles implement the
platform resizing controls; apps still own meaningful content, labels and an
accessible way to finish or dismiss their task.

Omission does not add a handle automatically or force a half-screen opening.
Material's general 50%-opening design guidance is distinct from the pinned Views
library's stock `PEEK_HEIGHT_AUTO`. Actual native defaults take precedence for
`.sheet()`. Native adaptive widths remain native; a larger window does not silently
convert this modal route into a side sheet. Platform focus confinement, system
insets, keyboard adaptation, gestures and motion preferences remain native-owned.
Automated accessibility-action checks do not establish spoken VoiceOver/TalkBack
quality; see the evidence report for the exact coverage.

## Excluded and deferred capabilities

**Not admitted by this modal route contract:** standard persistent/nonmodal sheets,
`largestUndimmedDetentIdentifier` interaction with the presenter, stacked sheets,
Android arbitrary multi-stop detents, custom-rendered chrome/animations and
synchronous Dart resolver callbacks. These need different ownership or lack an
approved native mapping.

**Deferred to separately reviewed capabilities:** live selected-height callbacks
or updates, iOS source-view anchors/newer placement options, and per-detent native
background materials. These are not silently emulated. Other Material tuning
controls such as velocity thresholds, state-save flags and multiple-scroll-child
policy remain native defaults; no public parameter claims to expose them.

## Migration and host compatibility

Replace old enum spellings `NavigationPresentation.sheet` / `.sheet` with
`const NavigationPresentation.sheet()` / `const .sheet()`. Page and modal remain
`.page` and `.modal`. Enum iteration/name APIs are no longer the presentation
configuration API; the read-only `kind` identifies its category.

Rebuild native hosts when adopting configured options. Configured requests use a
separate framed prepare action and settlement version. An older host rejects the
configured request before applying the batch; it never silently opens a default
sheet instead. Unconfigured sheet messages retain their old kind-only encoding.

See [supported surface](SUPPORTED_SURFACE.md), [ADR-0023](adr/0023-native-navigation-and-routing.md),
[wire contract](FFI_ABI.md) and [validation report](tasks/native_sheet_options_2026-11-19.md).
The runnable acceptance example is `examples/counter/lib/native_sheet_options_main.dart`.

## Release-check support matrix (19 November 2026)

Availability of a native API, a declared deployment target, successful app launch,
and completed interaction checks are separate evidence.

| Target | Actual runtime availability | Production-runtime launch / interaction evidence |
| --- | --- | --- |
| iOS 15 / 16 | No installed simulator runtime or connected device; only Xcode.app is installed | Not run. Native fallback branch tests and iOS 15 compilation do not establish old-OS launch. The built Release Flutter.framework declares MinimumOSVersion 15.0. |
| iOS 26.4 iPhone / iPad simulators | Existing devices available | Public sheet flows passed; iPhone native keyboard, grabber, dismissal and rotation passed. |
| iOS 27.2.1 physical iPhone 14 Pro Max | Connected device available | Isolated signed Release application installed and launched. Interactions incomplete: hosted test exited early; UI runner authentication canceled; owner then withdrew access. No further phone commands authorized. |
| Android API 24 | Existing NativelyAvatarApi24 emulator | Actual production-runtime app launched and the full public interaction regression passed, including IME/Back and native accessible handle actions. This supersedes the earlier Robolectric-only limitation. |
| Android API 37 Fold | Existing emulator | Full public interaction regression passed. TalkBack service/TTS initialization observed; audible output and complete real TalkBack focus traversal remain unverified. |
| Physical Android | No connected device | Not run. Emulator evidence does not establish physical-device acceptance. |

Spoken VoiceOver/TalkBack acceptance requires an actual audible observation and
focus-flow check. A native accessibility action, hierarchy, focus highlight or
TTS synthesis request is insufficient. See the
[release-check evidence](tasks/native_sheet_options_2026-11-19.md) for exact
results, limitations and restoration of device settings.
