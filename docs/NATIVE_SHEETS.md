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

## Declare platform resting positions

Pass either option object on its own, or supply both for different native
behavior in the same app. The following Android sheet opens halfway with
room to expand. UIKit keeps its default sheet.

```dart
final androidHalf = NavigationPresentation.sheet(
  android: AndroidSheetOptions(
    stops: [AndroidSheetStop.fraction(0.5), AndroidSheetStop.full],
    initialStop: AndroidSheetStop.fraction(0.5),
    showDragHandle: true,
  ),
);
```

For a short picker on Android, use its content and full stops.

```dart
final androidPicker = NavigationPresentation.sheet(
  android: AndroidSheetOptions(
    stops: const [.content, .full],
    initialStop: .content,
  ),
);
```

On iOS the same kind of picker uses a content detent and UIKit's large detent.

```dart
final iosPicker = NavigationPresentation.sheet(
  ios: IOSSheetOptions(
    detents: const [.content, .large],
    initialDetent: .content,
    prefersGrabberVisible: true,
  ),
);
```

Combine platform options by assigning both. For a Notez-style editor, use
an expanding Scaffold with a multiline TextField and a Save action that pops.

```dart
final noteEditor = NavigationPresentation.sheet(
  ios: IOSSheetOptions(detents: const [.large], dismissible: false),
  android: AndroidSheetOptions(stops: const [.full], dismissible: false),
);
```

Give a content-sized picker a shrink-wrapped child, such as a column with
`mainAxisSize: MainAxisSize.min`. An outer Scaffold can fit its AppBar and
a short body with a sole Android content stop or a sole iOS content detent
on iOS 16 and later. By default, a fitted iOS body without an automatic
content scroll starts below the managed AppBar. The designated primary
scroll keeps UIKit's inset adjustment, and explicit extension can lay out
behind the bar. An expanding body still fills the offer. With content and
full together, a Scaffold can fill the offer and the two stops can
coincide. Fixed and fractional stops size the viewport. Use a list or
scroll view to keep longer content reachable at smaller stops.

Native insets, density rounding and compact adaptation affect the visible
bounds. A coincident content and full position has one resting height.
Use `draggableOnNestedScroll: false` on Android or
`prefersScrollingExpandsWhenScrolledToEdge: false` on iOS to keep a body
scroll from expanding the sheet at the scroll boundary. On Android, the
outermost eligible vertical scroll in a route with stops participates in
Material's native drag and scroll behavior.

The runnable [Counter fixture](../examples/counter/lib/native_sheet_stops_main.dart)
uses both route entry paths and includes fixed/fraction/full Android positions.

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

Options configure native creation. `initialDetent`, `initialStop` and
`initialState` apply once on opening. UIKit and Material own subsequent dragging,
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
| `detents` | Nonempty, immutable copy of 1–32 ordered stops; unique identifiers. System `medium`/`large`, `content` alone or before `large`, or an ascending numeric family optionally followed by `large`. |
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

- `IOSSheetDetent.content` fits the ordinary layout up to the available height.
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
| `stops` | 1–3 distinct positions. Use `AndroidSheetStop.content` alone or before `.full`. Within each numeric family, values must increase. Full is last. |
| `initialStop` | Opening choice from `stops`. Defaults to the first authored entry. |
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

The Android stop list supports `.height(logicalPixels)`,
`.fraction(value)` in `(0, 1]`, `.content` and `.full`. A fraction of one is
full. Material resolves physical order at the available height and merges
coincident positions. Use `initialState`, `fitToContents`, `peekHeight`,
`halfExpandedRatio`, `expandedOffset`, `maxHeight` or `skipCollapsed` with
the existing native geometry path by omitting `stops`. These fields conflict
with the list. Appearance and dismissal options can accompany either path.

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

When migrating from the unreleased shared-list API, move the Android list and
its opening choice into `AndroidSheetOptions` and use `AndroidSheetStop`.
Use `IOSSheetOptions.detents` and `initialDetent` for iOS, with `.large` for
full height. For low-level Android geometry, omit the Android stop list.

`Navigator.supportsAndroidSheetStopsOf(context)` detects native stop-list
support. `Navigator.supportsIOSSheetContentDetentOf(context)` detects native
content fitting on iOS 16+. An updated iOS 15 host accepts `.content` and
opens at native large. Use ordinary platform options or defaults as a fallback
when the app must run with a host that predates the new platform options.
An older host only requires a fallback for the options of its own platform.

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
