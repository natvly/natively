# Search follow-up evidence — 2026-11-01

Sections marked superseded describe the retired iOS inline field and are kept
as history. Fresh checks for this round are at the end.

Fresh simulator evidence on iPhone 18 Pro Max (iOS 27.0) and iPhone 17 Pro Max
(iOS 26.4). No physical device was operated. Owner's `icon_button.dart` was not
modified; its search block is currently commented out, so the screenshot
configuration was reproduced by the separate fixture
`examples/counter/lib/search_inline_alignment_acceptance.dart`.

## Inline field alignment (painted surfaces)

> **Superseded 2026-11-01:** the iOS appBar+field title-view mapping measured
> here was retired (ADR-0044 amendment). This section is historical evidence;
> fresh results for the separate-row fallback are under
> [Retired iOS inline field](#retired-ios-inline-field--fresh-checks-2026-11-01).

Painted extents were measured from actual simulator captures (`simctl io
screenshot`), column by column, in points. The UIKit reference is
`RunnerTests.testInlineSearchFieldAlignmentUIKitReference`: plain system bar
items (standalone ellipsis with `sharesBackground = false`, `.prominent` plus
tinted `0x00AF5A`) and candidate public title-view fittings, held on screen
while the host captured it.

`alignment-ios27-dark.png`, top to bottom:

| Row | Source | Leading top/h | Pill top/h | Action top/h | Pill offset |
|---|---|---|---|---|---|
| 1 | Owner screenshot 2026-10-31 (430 pt device) | 59/44 | 63/44 | 59/44 | +4.0 |
| 2 | Natively appBar+field | 62/44 | 66/44 | 62/44 | +4.00 |
| 3 | UIKit UISearchBar titleView, `.topAttached` | 62/44 | 66/44 | 62/44 | +4.00 |
| 4 | UIKit UISearchBar titleView, default `.any` | 62/44 | 72/44 | 62/44 | +10.00 |
| 5 | UIKit UISearchTextField titleView | 62/44 | 67/34 | 62/44 | 0.00 |
| 6 | UIKit managed `.integrated` | 62/44 | 62/44 | 62/44 | 0.00 |
| 7 | Natively appBar+adaptive (existing `.integrated` mapping) | 62/44 | 62/44 | 62/44 | 0.00 |

`alignment-ios26.4-dark.png`: Natively appBar+field, UIKit `.topAttached`,
UIKit UISearchTextField, Natively appBar+adaptive. Offsets −0.33, −0.33, 0.00,
0.00. `.minimal` UISearchBar style equals `.topAttached` on both runtimes.

Natively equals the matched UIKit reference to the point in dark, light,
accessibility-extra-large text, after opening/dismissal/reopening and after body
scrolling. The +4 pt difference on iOS 27 is UIKit's own UISearchBar title-view
layout: the field frame is identical on both runtimes (top 66, height 44) while
iOS 27 places bar items 4.33 pt higher. Aligned public alternatives change the
contract: UISearchTextField paints a 34 pt field (ADR-0044 maps this entry to a
real UISearchBar), and `.integrated` places the field after the actions rather
than between the leading item and actions.

**Owner direction, 2026-11-01:** draft an ADR alternative for the inline entry
rather than accept the +4 pt UIKit layout. The current mapping is unchanged until
that proposal is approved.

## RTL — cause found and fixed

> **Partly superseded 2026-11-01:** the `appBarDirection` correction below
> remains. The inline field's title-view direction fix was removed with the
> retired mapping, and the field screenshots here describe that mapping.

`rtl-appearance-proxy.png` (before the fix): the repository's
`-NativelyAcceptanceRTL` input (UIView appearance forced RTL; Dart direction
derives from the root view's effective direction). Rows: Natively field 27.0,
UIKit `.topAttached` 27.0, Natively adaptive 27.0, Natively field 26.4, UIKit
`.topAttached` 26.4. UIKit mirrored bar items and fitted the field; Natively's
bar stayed LTR-ordered for both entries and the inline field spanned the bar
beneath its items.

**Cause.** Both hosts take bar direction only from
`appBarTitle.textDirection`, which Dart published only from a projected title
`Text`. The fixture's AppBar is titleless, so iOS `applyChrome` received no
direction and explicitly set the navigation controller view and
`UINavigationBar` to `.unspecified`. That explicit value replaces the
appearance proxy's `.forceRightToLeft`, and `.unspecified` resolves from the
LTR application trait. The proxy input is valid: it is not the cause.

Live state read with lldb on 27.0 before the fix: root `NativelyViewController`
view `semanticContentAttribute` 4 (`forceRightToLeft`), effective RTL;
`UINavigationBar` and its superview 0 (`unspecified`), effective LTR, trait LTR.
Setting both to `forceRightToLeft` in the live process mirrored the items and
fitted the field between them.

**Fix.** A titleless AppBar publishes `appBarTitle.textDirection` from ambient
`Directionality`, the rule static measurement already used
(`packages/natively_widgets/lib/src/app_bar.dart`). Dart regression:
`titleless AppBar publishes and tracks ambient bar direction`.

After the fix, dark, painted horizontal extents in points (440 pt width), built
with the pinned runtime `0.1.0-c61ae743…-f98b486b…`; an earlier unpinned build
gave identical values:

| Runtime | Source | Plus | Field pill | Ellipsis |
|---|---|---|---|---|
| 27.0 | UIKit `.topAttached` (proxy row 2) | 20–64 | 72–368 | 376–420 |
| 27.0 | Natively field (`rtl-fixed-field-ios27.png`) | 20–64 | 72.33–367.67 | 376–420 |
| 26.4 | UIKit `.topAttached` (proxy row 5) | 20–64 | 72–368 | 376–420 |
| 26.4 | Natively field (`rtl-fixed-field-ios26.4.png`) | 20.33–63.67 | 72.33–367.67 | 376.33–419.67 |

The ±0.33 pt differences are one-pixel antialiasing at the measurement
threshold. The adaptive entry (`rtl-fixed-adaptive-*.png`) is the exact
mirror of its LTR capture (x → 440 − x) on both runtimes: 27.0 plus 272–316,
field 20–260, ellipsis 376–420; 26.4 plus 280–324, field 20–268, ellipsis
376–420. No RTL UIKit `.integrated` capture was taken. `-AppleLanguages (ar)`
cannot exercise RTL because the example declares only English, and its Xcode
project was out of scope.

## Retained reopening — Dart application

`examples/counter/lib/search_retained_reopen_acceptance.dart`, real UIKit Close
taps driven on the simulator, Dart `print` read from the unified log:

| Runtime | Variant | Results State | Close callbacks | Offset close → reopen |
|---|---|---|---|---|
| 27.0 | managed, retained | init 1, no dispose | `changed=""` ×1, `active=false` ×1 | 431.67 → 431.67 |
| 27.0 | direct, retained | init 1, no dispose | `changed=""` ×1, `active=false` ×1 | 423.67 → 423.67 |
| 27.0 | managed, reopen from `onActiveChanged(false)` + rapid close/reopen | init 1, no dispose | as above; reopen and rapid cycle add only activity | 441.0 throughout |
| 26.4 | managed, reopen from callback + rapid | init 1, no dispose | as above | 443.67 throughout |
| 26.4 | direct, retained | init 1, no dispose | as above | 432.0 → 432.0 |
| 27.0 / 26.4 | managed, default disposal | dispose 1 after close, init 2 on reopen | as above | 427.33 → 0 (fresh State) |

The results list is query-independent, so the cleared query changes neither
content nor constraints; any offset change would be an unwanted reset. The
builder received `""` on the same State before suspension.

## Managed scroll-view selection

`testManagedSearchReopeningKeepsRetainedResultsOffsetAndInsetInScene`: with
`.integratedButton` (appBar+icon) a retained NativelyScrollView (`.never`)
collapses the large title by 52 pt, equal to UIKit references with `.never` and
`.automatic`; stacked field placement collapses in neither Natively nor UIKit.
Retained offset (900) and zero inset hold over three reopen cycles. Selection
across single, nested, horizontal-first, sibling, pager, wrapped, loading and
replaced compositions remains covered by
`testManagedResultsContentScrollMatchesUIKitDefaultInScene`.

## Additional candidates for the proposed ADR-0044 amendment

> **Superseded 2026-11-01:** the iOS appBar+field title-view mapping measured
> here was retired (ADR-0044 amendment). This section is historical evidence;
> fresh results for the separate-row fallback are under
> [Retired iOS inline field](#retired-ios-inline-field--fresh-checks-2026-11-01).

`alignment-candidates-ios27-dark.png`, top to bottom: Natively appBar+field
(+4.00), UIKit bare UISearchTextField (0.00, 34 pt tall, 209 pt wide), UIKit
UISearchTextField in a container with `layoutFittingExpandedSize` width (0.00,
28 pt tall, 288 pt wide), Natively appBar+adaptive (0.00, field after actions),
UIKit `.integratedCentered` (field moves to a second row: bar 108 pt on 27.0,
114 pt on 26.4). iOS 26.4 values are identical for the two UISearchTextField
candidates; at accessibility extra-large text the expanded field paints 33 pt
(+0.17) on both runtimes while UISearchBar grows to 52 pt (+8.00 on 27.0).

## Titleless RTL correction — title transitions and Android (2026-11-01)

### Direction precedence as implemented

`appBarTitle.textDirection` is the bar direction on both hosts (Android
`Toolbar.layoutDirection`; iOS navigation-container semantic attribute). It
is the title's resolved direction when a title exists (explicit
`Text.textDirection`, otherwise ambient) and the ambient direction when there is
no title. Removing a title or clearing its explicit direction restores ambient
direction with no other `appBarTitle.*` key left behind.

**Resolved by owner decision 2026-11-01 (ADR-0042 amendment): title text only.** Previously recorded conflict: an explicit title direction therefore
directs the whole bar. Flutter applies `Text.textDirection` to the title text
only, ADR-0042 states bar direction follows the route direction, and the
subtitle path already wraps text direction inside the bar's direction. The
title path predates the titleless correction (commit 773cd7c) and needs an
owner decision.

### Dart regressions

- `icon_button_app_bar_test.dart` — one mounted bar with leading and action
  through titleless LTR→RTL→LTR, title add/remove in both directions, explicit
  LTR under RTL, explicit RTL under LTR, clearing explicit direction, and
  ambient changes under an explicit direction; iOS and Android contexts. Checks
  published direction, no stale title keys, AppBar/button identity, enabled
  state, one current callback per tap, and (Android) the static measurement
  request's direction and title.
- `app_bar_search_test.dart` — titleless appBar+field search and title-bearing
  adaptive search through the same transitions on both platforms, with the
  search node retained and only current activity callbacks invoked.

### Android end to end (Pixel_9_Pro_Fold emulator, API 37, folded display)

Fixture `examples/counter/lib/appbar_direction_acceptance.dart`; positions from
the live view hierarchy, taps by `adb input`, callbacks from logcat. Every tap
in every state invoked its current-generation callback exactly once; no bar
controls overlapped in any state.

`android-direction-standard.png`: titleless LTR, titleless RTL, appBar field
LTR, appBar field RTL — mirrored, field between leading and actions.

| State | Result |
|---|---|
| Titleless LTR↔RTL, standard | mirrored (leading 39–156 ↔ 904–1021 px) |
| Title add/remove, explicit LTR/RTL, clearing | ambient restored on removal; explicit direction flips the whole bar (conflict above) |
| Adaptive search, LTR and RTL | open, submit, dismiss, reopen; one submit per Enter after correction |
| appBar field, LTR and RTL | mirrored, vertically centred with items, same flow |
| Large collapsing, LTR and RTL | expanded/collapsed/titleless taps correct |
| Plain IconButton leading (navigation slot) | start edge in all states, both directions |

`android-direction-large.png`: large RTL with plain leading (start edge), large
RTL with filled leading (beside actions), large LTR filled after switching from
plain (restored by correction 2).

### Independent MDC reference

`AppBarDirectionReferenceTest` lays out MaterialToolbar without Natively.
Navigation slot: before the title in both directions. START custom view: after
the title; inside a large CollapsingToolbarLayout it precedes the title
placeholder in LTR and sits beside the menu in RTL. Natively's filled
(hosted, custom-view) leading reproduces exactly this native placement, so a
filled leading follows the title on standard titled bars and sits beside the
actions on large RTL bars. That is MDC behaviour for the existing hosted
mapping, not a mirroring error; it differs from Flutter's leading-before-title
order and is recorded as a limitation.

### Defects found and corrected (each with a failing-first regression)

1. **Hardware Enter submitted twice** (`NativelyAppBarSearch.kt`). The editor
   reports the search action on key down and, once consumed, again on key up.
   The listener emits on the search action and consumes the paired key-up.
   `AppBarSearchSubmitTest`: hardware Enter `[abc, abc]` → `[abc]`; soft
   keyboard action stays `[abc]`.
2. **Filled leading lost on large bars after a navigation-slot leading**
   (`NativelyAndroidHost.applyAppBarNavigation`). The hosted control was
   appended after CollapsingToolbarLayout's title placeholder and received
   zero width; it is now inserted at the toolbar start, the first-mount order.
   `hostedLeadingReturnsBeforeCollapsingTitlePlaceholderAfterNavigationSlot`:
   width 0 → ≥ 96 px in LTR and RTL, no action overlap.

Android unit suite: 280/286 pass; the 6 failures are
`NativelyWireDecoderTest` literal fixtures throwing `UNSUPPORTED_VERSION` at
the decoder header check, where the working tree changes `ABI_VERSION` 6 → 8.

### iOS (fresh, 26.4 and 27.0)

Package `NavigationPageTests` + `NativelyAppBarSearchTests` (46) and the six
search scene regressions (query outcome, direct and managed retained
reopening, interrupted opening, scroll selection, alignment reference) pass on
both runtimes.

Application check with the same fixture, ambient RTL from Dart
`Directionality` on an LTR device. `ios27-direction-transitions.png`, top to
bottom: titleless RTL (mirrored), RTL with title (mirrored), explicit LTR title
under RTL (**bar stays RTL**), title removed (RTL), titleless appBar field in RTL
(**field overlaps items**). `ios26.4-rtl-field-overlap.png`: the same overlap on
26.4.

Open defects, not corrected here:

1. **Platform disagreement on explicit title direction.** The same published
   `appBarTitle.textDirection = LTR` flips the whole Android bar but leaves the
   iOS standard bar in ambient RTL. Which result is correct is the precedence
   conflict recorded above.
2. **iOS inline field overlap under Dart-only RTL.** Standard bars receive
   direction only through `semanticContentAttribute` (ADR-0042: standard routes
   keep the semantic mapping, no trait override). The titleView `UISearchBar`
   follows trait direction (LTR), so with the titleless correction publishing RTL
   the bar is RTL while the field fits as LTR and spans the bar. Before the
   correction this bar stayed LTR (consistent but unmirrored). A fix needs a
   decision on the standard-route direction boundary.

### Owner decision implemented — title direction is text-only (2026-11-01)

The bar now follows ambient direction through `appBarDirection`;
`appBarTitle.textDirection` is published only for an explicit title direction
and applied to the title text (Android `BidiFormatter`, iOS Unicode isolate).
Dart regressions now assert ambient bar direction in every transition. Android
emulator: under RTL an explicit LTR title is wrapped `RLM LRE Chats PDF RLM`
while leading/actions keep RTL placement; under LTR an explicit RTL title is
wrapped `LRM RLE Chats PDF LRM`. Platform disagreement 1 above is resolved.

## Retired iOS inline field — fresh checks (2026-11-01)

Fixture `examples/counter/lib/appbar_direction_acceptance.dart` (unchanged since
the previous round), simulator debug builds from the final code, driven by taps
with Dart callbacks read from the unified log. iPhone 18 Pro Max (iOS 27.0,
light) and iPhone 17 Pro Max (iOS 26.4, dark).

`fresh-bars-ios27-ios26.4.png`, top to bottom: 27.0 RTL with plain title and
appBar+field; 27.0 RTL with explicit LTR title; 27.0 back to LTR with the title
cleared; 26.4 RTL with plain title and appBar+field.

- appBar+field with a title and subtitle-free bar is admitted (previously
  rejected) and uses the separate-row managed field. On iPhone 26.4/27.0 UIKit
  hosts that managed field in the bottom toolbar, exactly as for automatic+field;
  the host regression proves both placements produce the same navigation-item
  configuration.
- Leading, title and actions mirror under Dart-only RTL. Explicit LTR and RTL
  titles, and clearing the title, leave the bar direction unchanged. Returning to
  LTR restores the bar.
- Search opens, reports `active=true`, delivers each query edit, clears on
  close, reports `active=false` and reopens, on both runtimes. Leading, camera
  and add callbacks report the current generation after each change.

**Open finding — field interior under Dart-only RTL.**
`fresh-search-field-rtl-ios27-ios26.4.png`: the search field's magnifier and
placeholder stay on the left under Dart-only RTL on both runtimes, idle and
active, while the bar items mirror. The earlier
`rtl-fixed-adaptive-ios27.png` shows the same for the integrated adaptive field,
so this predates the retirement. A UIKit probe showed that a forced semantic
attribute on a standalone `UISearchBar` mirrors its field (magnifier x 12 → 351
of 384 on 26.4), but setting the semantic attribute, and the iOS 17 layout
direction trait, on the managed `searchController.searchBar` did not change the
toolbar-hosted field on 26.4 or 27.0. UIKit draws that field from its own
hierarchy and follows the device direction. The attempt was reverted, not
shipped. A correct mapping needs a decision (for example a navigation-container
trait override for every bar size, which also reaches body content), so it is
recorded, not fixed.

**Android:** no Android code changed this round apart from tests and a reverted
experiment. The full Android unit suite passes (291 tests). Fresh emulator
interaction was blocked: the Pixel_9_Pro_Fold emulator ran at load average 38
with repeated "isn't responding" dialogs caused by slow accessibility dumps, and
coordinate taps landed on the wrong controls. The previous round's Android RTL
evidence above remains the latest valid emulator result. The MDC reference tests
for leading placement are listed in ADR-0041's proposed amendment.

## iPhone XS (iOS 18.7.9) verification steps — pending, not run

Physical-device execution was not authorized for this round. The Dart flow
regression (`icon_button_app_bar_test.dart`, "iOS 18 flow builds the home bar
and then the next page's explicit glass buttons") reproduces the earlier device
failure without the fallback and passes with it, but it is not device evidence.
To verify on the XS (`00008020-000B453134C2002E`), from `examples/counter`, with
the owner's unchanged `lib/icon_button.dart`:

1. `natively run -t lib/icon_button.dart --profile -d 00008020-000B453134C2002E`
2. Launch: the home page shows title, subtitle, adaptive search, the leading
   ellipsis and both actions. Expect no `requires iOS 26` error, no
   `Natively navigation` diagnostic and no `NavigationFailure`.
3. Tap the camera action (pushes `/buttons`). Expect the page to appear with its
   glass buttons drawn as plain buttons and no error.
4. Go back, tap the leading ellipsis (pushes `/new`), go back, tap the plus
   action (presents `/sheet`), dismiss it.
5. Open search, type, dismiss and reopen it.
6. Pass condition: no exception, no rollback message and no null-check message
   in the log at any step.
