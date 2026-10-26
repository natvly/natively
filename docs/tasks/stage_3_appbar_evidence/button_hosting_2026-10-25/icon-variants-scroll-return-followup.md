# IconButton variants and deep status-bar return follow-up — 2026-10-26

## Disposition

The constructor/bar-appearance restriction is corrected. All four IconButton
constructors accept shared, standalone and prominent bar appearances in leading
and actions. Explicit iOS appearance replaces the constructor default on iOS;
Android retains its Material constructor appearance. No public API or ABI changes.

The reported return-to-top blank interval **is reproduced and remains unresolved**.
Unchanged toolbar projection was unnecessary work and is corrected, but the A/B
runs do not establish it as the cause of the blank viewport. Arrival at Item 0 is
not acceptance of content coverage during the animation. Phase 15 remains open.

## Mapping and regression coverage

- Compatible icons use the existing system item when an explicit bar appearance
  replaces a constructor default. Configured content/interactions retain the
  shared configured-button path; bar appearance uses plain/content-only UIButton
  content inside the native bar item. UIKit owns the background and interaction.
- Explicit configured foreground remains effective. The system prominent item's
  contrast restriction stays specific to that representation. Direct IOSButtonStyle,
  availability gates, native overflow and Android styling retain their contracts.
- Removed the duplicated constructor rejection in AppBar/IconButton and the
  configured-content restriction in the shared resolver/native configuration.
- The host derives changed bars from the current transaction before applying it:
  creation, bar/member properties, membership/order and event registration changes.
  Empty/unrelated row batches retain existing group and menu identities. This adds
  no persistent state or new cache. Callback-only registration/removal still refreshes
  availability; replacing the Dart callback uses current event routing.
- Eight Dart matrix tests cover both platforms, both slots and configured/system
  representations across four constructors and three explicit bar appearances
  (plus constructor default), emission, selected/disabled and callbacks. Native
  coverage exercises all seven current constructor profiles, retained controls,
  appearance restoration, menu updates, reorder and unrelated-batch group identity.
  Expected restored colors are snapshots taken before updates, not resolver output.
- Before the projection correction, the focused native test failed group/menu
  identity assertions. The unrelated icon-only title expectation was separately
  corrected from empty string to nil. See before/after excerpts.

Visual samples: [iOS 26.4 constructor/style grid](variants264-contact.jpg),
[iOS 27.0 grid](variants27-contact.jpg). Each grid shows both slots and four
constructor rows with default/shared/standalone/prominent columns. Explicit bar
appearance no longer retains an unintended constructor fill. These are reviewed
simulator captures, not owner visual acceptance or proof of arbitrary capacity.

## Validation actually executed

| Check | Result |
| --- | --- |
| natively_widgets | 998 passed |
| natively | 110 passed |
| natively_ffi | 110 passed |
| natively_layout | 292 passed |
| root test/tool | 34 passed |
| Android host unit tests | 235 passed, 0 skipped |
| iOS 26.4 full native suite | 158 tests, 1 skipped, 0 failures; 20.504 s |
| iOS 27.0 full native suite | 158 tests, 1 skipped, 0 failures; 23.666 s |
| iOS 26.4 hosted/mixed real-input ControlTests | 2 passed; 252.597 s |
| iOS 27.0 hosted/mixed real-input ControlTests | 2 passed; 248.500 s |
| Fold instrumented hosting acceptance | 2 passed; 27.928 s |
| Final native test after independent expectation cleanup | passed on both runtimes |

The native input fixture covers all seven constructors in both slots, style
cycling for each IconButton constructor, disabled/reenabled state, callback counts,
RTL and automatic-leading transitions. The Fold additionally checks retained native
control/background through iOS-only style changes and crowded native overflow.
Existing shared-style/mixed-item acceptance was reused and extended, not replaced.

Analysis: widgets/FFI/layout clean. natively has six pre-existing compatibility-alias
info diagnostics; no errors or warnings. Initial Gradle device discovery failed
before the Fold was available; the explicit emulator-5554 run above passed.
This is scoped validation, not a fully green repository claim: the earlier six
mutation-ABI golden mismatches and native-library-dependent root integration test
were not repaired or reclassified here.

Result excerpts: [native 26.4](variants-native264.excerpt.log),
[native 27.0](variants-native27.excerpt.log), [input 26.4](variants-input264.excerpt.log),
[input 27.0](variants-input27.excerpt.log), [Android input](variants-android-input.excerpt.log),
[Dart/analysis/Android build](variants-dart-android.excerpt.log),
[before](variants-before.excerpt.log), [after](variants-after.excerpt.log).

## Scroll reproduction and bounded attribution

Source: c437785 plus the pre-existing uncommitted hosting work and this follow-up.
Build: debug, pinned Flutter Zero runtime ending f98b486b54eb4fa6237be0c29842fd0ef5c76412.
No physical-device operation. Both installed iOS simulators used the same disposable
100,000-row fixture, deterministic colored rows, deep jump beyond Item 99,970 and
real status-bar coordinate taps. Each run makes two mixed-toolbar and two
system-only returns. The driver checks Item 0 and its unchanged position for
1.2 seconds after settlement. Ordinary swipes and toolbar state/callback updates
are exercised in the retained hosting selections; fast-fling release performance
is not established by these debug runs.

The owner's original variable-frame-rate recording has 447 decoded frames. Its
44 white-interior candidates span PTS 3.518333–4.236667 s, separate from the earlier
end-of-list overscroll. The recording does not identify the exact status-bar tap.
See [owner contact sheet](return-owner-contact.jpg) and
[candidate indices](return-owner-candidates.json).

| Debug simulator video | Returns | White-interior candidate frames | Per-return candidate spans (s, first–last recorded sample) |
| --- | --- | --- | --- |
| 27.0, unchanged projection suppressed | 2 mixed + 2 system | 148 / 764 decoded | 0.705, 0.568, 0.588, 0.590 |
| 27.0, old every-batch projection restored temporarily | 2 mixed + 2 system | 156 / 771 | 0.740 (+ one isolated sample), 0.652, 0.587, 0.592 |
| 26.4, unchanged projection suppressed | 2 mixed + 2 system | 206 / 1160 | 0.737, 0.592, 0.602, 0.607 |

All twelve returns reached stable Item 0, but both toolbar types had visible
coverage gaps. With two samples per toolbar type, do not infer a performance
improvement from the small numerical difference between the A/B recordings.
[Current timeline](return27-timeline.jpg), [old-replay timeline](return27-replay-timeline.jpg),
[full candidate data/method](return-video-candidates.json).

Video screening uses original decoded frames/PTS, an interior body crop
(x100,y650,1100×1800 scaled to110×180), and >=99.5% pixels with all RGB>245 after
initial colored content. The owner crop differs (documented in its JSON). These
are candidate recorded frames, not display refresh/hitch counts, full-viewport
pixel proofs, or physical finger latency. Representative full frames were visually
inspected. Cropping excludes AppBar/status-bar and some edge/behind-bar regions;
partial missing rows are not comprehensively counted. Startup/trailing idle time
makes total frame denominators unsuitable for comparing rates. Recording and
instrumentation overhead are unquantified; no release-performance claim.

Native samples correlate physical offset, requested interval, prepared interval,
attached row count, actual row-frame intersections and request result in one
CACurrentMediaTime clock. On 27.0 one sample at t=369285.351 had offset 5,121,468.67,
prepared interval 5,600,120–5,600,620, 13 attached rows and **zero intersecting the
viewport**. The synchronous request returned scope escape (5). On 26.4 the same
pattern occurs at t=369645.918: offset 5,098,342.33, prepared interval
5,600,031–5,600,531, 14 attached rows and zero visible intersections.

Disposable Dart attribution identifies pending layout outside the admitted subtree:
`FlexLayoutNode:BoxConstraints.tight(Size(440.0, 956.0))`; the engine's layout-scope
admission check refuses the request. The existing asynchronous path then prepares
ranges behind UIKit's progressing animation. This explains the observed immediate
coverage failure, **not why the ancestor became dirty or which change introduced it**.
The result is compatible with the accepted scope-refusal fallback, but remains an
unaccepted visible defect. Neither extending scope nor replaying offsets was implemented.
Dart print timestamps are not aligned to the native monotonic clock; no exact
cross-clock pipeline latency is claimed. Small request-call durations alone do not
measure preparation or display cost.

[Representative observations](return-observations.excerpt.log) and retained disposable
[fixture](return-probe.dart.txt), [driver method](return-probe-control.swift.txt),
[native observation patch](return-probe-host.patch). Raw recordings and result bundles
remain **local only**, not included in Git; [manifest](return-local-artifacts.json)
identifies retained recordings by path/hash. A failed hot-restart attempt was
excluded; the clean rerun supplied the scope attribution.

## Restoration, boundaries and next decision

The owner example is unchanged (SHA-256
1788631e9a5398a6d3d4d360df7e0175c42eb8d945287c4ec1509dafdc97cafd).
Temporary scroll/engine/layout diagnostics and disposable driver/fixture were
removed or restored byte-for-byte against their pre-probe copies. Production
scroll files match their pre-task contents. Existing work remains uncommitted;
no staging, commits, pushes or physical-device operations. No XCTestDevices clones
remain. The final follow-up inventory is relative to the captured dirty baseline,
not the whole git diff: [inventory](variants-followup-inventory.md).

Existing abstractions inspected: shared hosted configuration, native button factory
and fitting, system/configured bar-item projection, group menu/event routing,
mutation shadow state, ADR-0043 range admission and asynchronous preparation.
Reason a new abstraction is necessary: none; existing paths were extended.

Ownership analysis:
- Dart owns composition, state, constraints, identity and admitted row preparation.
- Natively owns configuration translation, scope admission and transaction-derived
  projection invalidation; it must not replay unchanged toolbar structure.
- UIKit/Android own native placement, interaction and overflow. UIKit owns the
  status-bar animation; its existing exception allows native progress outside the
  prepared interval when synchronous work is refused.
- Platform requirement: preserve native toolbar appearance/interaction and current
  event semantics without replacing groups on unrelated row batches.
- Existing ownership is sufficient for the toolbar correction. The scrolling
  uncertainty needs ancestor-invalidation attribution, not a new scheduler/guard.

Flutter API verified: existing complete Button/TextButton/IconButton/AppBar audit
reused against pinned Flutter 3.47.2; no new Flutter-like parameter added.
Intentional deviations: existing native appearance/fitting/placement/overflow and
Natively-specific iOS appearance precedence; Android Material defaults unchanged.

Next: trace the specific ancestor layout invalidation on a clean deep return and
prove whether it is avoidable within the current scope before proposing a scope
change. Physical release coverage/cost remains unverified and requires separate
authorization. No broader synchronous preparation, ABI or ownership expansion is
approved or implemented. AppBar owner visual acceptance and Phase 15 stay open.

## Later resolution — 2026-10-26

The investigation requested above subsequently traced the scope refusal to
unnecessary ancestor invalidation. The separately committed constraint-sized lazy
viewport boundary corrects that cause without broadening synchronous preparation.
See [cause, regression tests and simulator evidence](status-return-layout-boundary.md).
The owner tested the fix on their physical iPhone in **profile mode** and reports
that status-bar scroll-to-top worked correctly. This is owner interaction
verification, not an instrumented release-performance measurement. The earlier
recordings and limitations above remain historical evidence.
