# RefreshIndicator ownership review

The candidate scope is a native-by-default pull-to-refresh indicator for one
explicit ordinary vertical Natively scroll view. A native activation starts
one `Future<void> onRefresh()` operation. The native presentation remains
active until that operation settles. Physical scroll offset, overscroll,
gesture recognition and the refresh indicator remain native. A compatible
rebuild retains the scroll and its content. Removal or retirement of the
scroll association detaches its indicator and ends its presentation.

The scoped native boundary, AndroidX dependency and attached controller are
approved under [ADR-0074](../../adr/0074-native-scroll-refresh.md). Public
admission awaits verification.

## Native placement and accessibility

UIKit attaches `UIRefreshControl` directly through `UIScrollView.refreshControl`.
Use its native `.valueChanged` activation and `endRefreshing()` for completion.
This preserves the existing UIScrollView's auto-inset and AppBar associations.
Verify that the refresh-specific temporary native displacement is represented
correctly by the ordinary scroll metrics and lazy preparation path. See
[UIRefreshControl](https://developer.apple.com/documentation/uikit/uirefreshcontrol).

Android needs the documented `SwipeRefreshLayout` around one direct scroll
child. `dependencyInsight` found no SwipeRefreshLayout in the managed
counter's current runtime classpath. If this mapping is approved, pin the
stable AndroidX 1.2.0 dependency in the managed Android SDK build path. The
Android host's `NativelyScrollView` already implements `NestedScrollingChild3`,
but it enables nesting for the AppBar or Material sheet's designated child.
Refresh must have its own explicit attachment to one scroll. Reusing a route
primary-scroll bit would change gesture behavior for unrelated controls. See
[AndroidX source](https://android.googlesource.com/platform/frameworks/support/+/refs/heads/androidx-main/swiperefreshlayout/swiperefreshlayout/src/main/java/androidx/swiperefreshlayout/widget/SwipeRefreshLayout.java),
[SwipeRefreshLayout contract](https://developer.android.com/reference/androidx/swiperefreshlayout/widget/SwipeRefreshLayout)
and [AndroidX 1.2.0](https://developer.android.com/jetpack/androidx/releases/swiperefreshlayout#1.2.0).

AndroidX's documentation calls for a separate accessible refresh action
because the stock swipe container supplies no accessibility activation.
An existing native menu or button can be the app's activation surface. A
programmatic route through the same Future and stock refresh presentation
requires review. Flutter supplies `RefreshIndicatorState.show` through a
`GlobalKey`, which Natively does not expose. Safer candidates are a single
attached controller using existing native-controller lifecycle conventions, or
an explicitly proposed platform accessibility custom action on the retained
scroll. Neither candidate needs to recognize a swipe in Dart. See
[Android swipe accessibility guidance](https://developer.android.com/develop/ui/views/touch-and-input/swipe/add-swipe-interface).

## Android cancellation probe

A [disposable attached-window probe](refresh_android_ownership_probe.kt.txt)
used real Android touch events with AndroidX 1.2.0 on Android API 24. It
compared a downward pull from the top ending in `ACTION_UP` with the same
pull ending in `ACTION_CANCEL`. Add the AndroidX dependency to the
disposable app's instrumentation configuration to reproduce it.

| Child under AndroidX SwipeRefreshLayout | Release callbacks | Cancellation callbacks |
| --- | ---: | ---: |
| Stock NestedScrollView | 1 | 1 |
| NativelyScrollView with nested scrolling enabled | 1 | 1 |
| NativelyScrollView with native parent interception and no nested exchange | 1 | 0 |

The nested path finishes the spinner from `onStopNestedScroll`, which has
no cancellation flag. Starting with native direct interception avoids
interpreting a canceled nested stop as a refresh. The bounded Android
proposal therefore covers one ordinary vertical scroll without a competing
nested parent. Collapsing AppBars and Material sheets retain their existing
ownership until an independent native nested mapping can meet the cancellation
contract. Further admission checks must include short content, a pull that
starts below the top, and a below-threshold pull.

The pinned Flutter Material oracle starts one refresh on an armed pointer
cancellation. The approved Android direct stock behavior leaves that pull
canceled. This is a platform behavior difference in the first slice.

## Pinned Flutter audit

Flutter 3.47.2 / Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`, `material/refresh_indicator.dart`.

| Surface | First-slice assessment |
| --- | --- |
| `key`, `child`, `onRefresh` | Candidate. Require exactly one explicitly associated vertical ordinary `ListView` or `SingleChildScrollView` subject to proof. Preserve callback settlement and suppress duplicate work during an in-flight refresh. |
| `notificationPredicate`, `triggerMode`, `RefreshIndicatorTriggerMode` | The default edge gate is a candidate. Flutter's cross-descendant notification depth filter and `anywhere` mode change who recognizes the gesture. Keep those APIs outside a stock attachment. |
| `displacement`, `edgeOffset`, `color`, `backgroundColor`, `strokeWidth`, `elevation` | Native appearance and content clearance own initial presentation. Android and UIKit expose different controls for native tint and offsets. A styling field needs independent mapping and verification before admission. |
| `semanticsLabel`, `semanticsValue` | Stock native presentation and the separately reviewed activation path own accessibility. Prove naming and progress semantics before exposing overrides. |
| `.adaptive`, `.noSpinner`, `onStatusChange`, `RefreshIndicatorStatus` | One native-by-default constructor. The spinner-free drag and Flutter's intermediate drag/snap/armed phases have no stock shared mapping established. |
| `RefreshIndicatorState.show(atTop:)` | The stock hosts have programmatic refreshing but differ in how they reveal it. Flutter also supports a detached bottom presentation. Top-only app activation requires the accessible path decision above. |

## Decisions required before implementation

1. Approve the asymmetric placement, the packaged AndroidX dependency and
   the explicit scroll association. Preserve existing scroll identities,
   viewport geometry, safe-area allocation and route ownership. Start with
   ordinary vertical scrolls and establish nested, collapsing AppBar and
   sheet behavior before expanding admission.
2. Choose the accessible entry point. Verify that it uses the same request
   lifecycle as pull, preserves focus, and starts the stock indicator without
   a second callback.
3. Prove below-threshold pulls, an anchored top edge, partial offset, short
   content and fling using the proposed direct interception, and reproduce
   comparable acceptance and cancellation on UIKit. During active refresh,
   a second activation must never restart the application Future.
4. Approve an additive optional capability and one stable association with
   a native activation and scoped completion. Frame or scroll samples carry
   no new Dart feedback. Verify cleanup for rejection, exception, disposal,
   hidden retained routes, an old Future finishing after scroll replacement
   and lost or retried commits. Allocate wire IDs only after review.
