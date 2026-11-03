# Fresh implementation evidence — 3 November 2026

This is the recorded 3 November implementation run. The separate
[4 November staged-snapshot validation](../../commit-validation.md) reuses this
native evidence and does not claim a fresh native integration run.

**Acceptance: PASS for the bounded experimental compact centerTitle contract.**
This does not complete broad AppBar, menu acceptance or Phase15. See the
[implementation report](../../implementation.md) and
[complete repeated API audit](../../api-audit.md). The parent evidence index is
historical assessment evidence, not a description of these later application runs.

## Compact native comparison

![Null, true, false and clearing](compact-comparison.png)

Original screenshots and frame observations: [Android API37](android/geometry.json),
[iOS26.4](ios/geometry.json). The derived sheet crops/scales native screenshots;
it does not re-render native controls. Android was in its existing dark system
appearance and iOS in light; cross-platform colors or pixel equality are not
acceptance criteria. The native comparison is each platform's own behavior.

| Fresh application observation | null | true | false / cleared |
| --- | --- | --- | --- |
| Android plain title x/width, px | 180/328 | 476/328, midpoint640 in retained1280 Toolbar | 180/328, original native edges |
| Android native subtitle x/width, px | 180/253 | 514/253, midpoint640.5 | 180/253 |
| Android composed Team x, px | 266 | 588 | 266 |
| Same composed Available x, px | 234 | 556 | 234 |
| Android RTL rich sibling leading, Team x | 699 | 425 | 699 |
| iOS compact title frame, points in bar | {{180,6},{79.667,18}} | Identical | Identical; clearing additionally mutation-free in Dart |
| iOS compact subtitle frame, points in bar | {{182,24},{76,14}} | Identical | Identical |
| iOS composed Team / Available frames, points in bar | {{202.5,4},{35,17}} / {{191,21},{58,17}} | Identical | Identical |

Composed descendants retain identity, dimensions and relative offsets; the root
translation changes Android placement. Assertions cover clearing and RTL, not
just recorded coordinates. Native iOS bar/navigation item/search controller and
composed titleView remain retained through compatible updates. The observer
keys comparisons by native representation/direction/height and waits for actual
titleView attachment; transient search geometry is not compared as an idle title.

![Native collapse and search input](collapse-search-comparison.png)

Real swipes produce expanded/collapsed states. The Android CTL is retained with
y=-266px across the compact update, collapsed gravity8388627→17 and unchanged
expanded gravity8388691. The final downward swipe is a partial return: the file
name `large-expanded-after-update` is an input-step label, **not a claim of fully
expanded rest**. No offset was assigned. iOS also retains its bar while normal
swipes and compact updates change the native presentation naturally.

Automatic and integrated Android search both retain the exact native EditText
and query through null→true→false→null. Native Back closes the automatic search;
Android retains its query, so new input in integrated search appends (`needlenarrow`).
Integrated idle images show the native heading-space limitation; no title offset
was added to recover it. Fresh iOS search retains query `needle`, controller and
bar, then closes through the rendered native close control. See
[Android search records](android-search/geometry.json),
[Android search log](android-search-final.log),
[iOS input log](ios-input-test3.log) and
[iOS observation log](ios-observer-test3.log).

Run the offline assertion suite on these records:

```sh
node application/validate-records.mjs evidence/implementation
```

Run from the task directory. [Result](record-validation.log): PASS. It checks
independent midpoint/clearing invariants, composed dimensions/relative positions,
retained CTL state, search editor identity/query and UIKit idle no-op geometry.
[Compact machine-readable comparisons](comparison.json).

## Fresh tests and checks

| Check | Retained result |
| --- | --- |
| Widgets, including seven new regressions | [225 passed](widgets-final.log) |
| Static AppBar layout/cache | [7 passed](layout-final.log) |
| Measurement/subtree/passive wire goldens | [15 passed](wire-final.log) |
| Android host fitting/subtree/search plus new task-local composed regression | [36 passed](native-host.log), four TEST XML records alongside this file |
| Independent public MDC reference | [2 passed](native-reference.log), 192 fitting cases plus four CTL default/clear combinations |
| Pinned Flutter repeat | [2 passed](flutter-repeat.log), 54 resolution and12 geometry cases |
| iOS subtitle/subtree/search | [26 passed](ios-native.log), existing iOS27.0 simulator |
| iOS real input and native observation | [1 input](ios-input-test3.log) + [1 observer](ios-observer-test3.log), both passed |
| Focused production/test analysis | [No issues](analysis-final.log) |
| Generated application fixture analysis | [No issues](app-analysis.log) |
| Record assertion suite | [Passed](record-validation.log) |

Formatting and scoped `git diff --check` also passed. A whole-tree whitespace
check reports an existing trailing space in Counter's untouched source; this task
does not fix unrelated formatting. The [test-first compile failure](test-first-red.log)
is retained: the new public constructor entry did not exist before implementation.
The independent Android native reference was executed outside the repository with
MDC1.14.0 / Robolectric4.14.1 native graphics, API34/JDK17. Production native tests
use the generated application snapshot, not Counter changes. [Sources and
reproduction](../../application/README.md).

## Targets, earlier attempts and evidence boundaries

Fresh app input initially used existing Android emulator-5554 API36. Its completed
base run is retained under `android-api36/`. During a separate-search repeat that
target disconnected. The owner explicitly approved using the running emulator;
by execution time the running existing target was Pixel_10_Pro API37,
emulator-5554,1280×2856px. Full automatic/integrated search and the complete base
input flow passed there, including the final retained-collapse assertions.
No emulator was created, started or stopped by this task.

Existing iPhone17ProMax iOS26.4
`21D1D23A-4F67-45D6-8002-4522F9BC3403` ran the application observer/input pair;
existing iPhone18ProMax iOS27.0
`394B2939-328F-412D-9199-74C45E9164E6` ran the26 native tests. Explicit destinations
and disabled parallel cloning were used. No simulator was created and no physical
device was operated.

Earlier application attempts exposed fixture/harness issues: a search-results
button under status chrome was corrected with fixture SafeArea; UIKit geometry
comparison now waits for title attachment/settlement; the icon-only native close
control was tapped at a screenshot-grounded input coordinate (the final log names
it `close`, while initial expected Cancel/Close search names were wrong); Android's existing
query retention was initially asserted with the wrong expected string. Corrected
final runs pass. These failures are not classified as production alignment
failures. The Android disconnect interrupted one attempt and is not a passing
run. No other task's emulator/process was stopped to recover it.

Reused evidence is linked in [the assessment index](../README.md): independent
UIKit/navigation/subtitle and remaining-Toolbar/composition/search findings.
Those historical results were not reclassified as fresh tests. No new native
navigation-transition, older-iOS or broad accessibility acceptance is inferred.

## Snapshot and preservation boundaries

[Snapshot comparison](preservation.json) is point-in-time evidence. Counter source
and its Xcode/test files match the initial snapshot and were not edited. Other
files, including shared measurement/control/menu sources and the menu ADR,
changed concurrently and were left intact. The report records their before/after
hashes; it does not attribute those changes to this task. A concurrent
standalone-SearchBar audit appended to API_FIDELITY.md was retained; this task
changes only its AppBar centerTitle classification.

Generated application/native runs used the recorded isolated SDK snapshot before
those later concurrent menu changes. After detecting those changes, the affected
225-widget, 7-cache and 15-wire suites and focused analysis were rerun against the
current tree: all passed. See the `*-current.log` files. Native visual acceptance
applies to the recorded slice/snapshot, not to unreviewed menu changes. Source
hashes distinguish the current owning files, executed snapshot and task fixtures.
See the [source hashes](source-manifest.json) and
[machine-readable validation verdict](validation.json). The reference's composed
assertions were strengthened for implementation; the
parent assessment's old source manifest is historical, not a current hash claim.

No restoration, deletion of concurrent files or menu coordination was attempted.
The Git index matches the initial empty index; no staging, commits or pushes.
No Python tooling was used.
