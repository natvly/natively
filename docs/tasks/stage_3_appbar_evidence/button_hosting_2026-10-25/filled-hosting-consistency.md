# Equivalent implicit and explicit filled hosting — 2026-10-26

## Cause and correction

Base HEAD: `9a41329f109d0622723847ccfb87d5d07deb4d93`, branch
`phase/15-android-page-transition`, with pre-existing uncommitted framework,
evidence, example and Xcode project changes. This report covers only the selection
consistency follow-up. The preceding [contextual-default result](filled-toolbar-default-followup.md)
is superseded for simple default hosting and geometry.

`_hostedControl` consulted only the explicitly supplied bar style, while
`_hostedBarStyle` separately inferred prominence from the filled constructor.
Consequently implicit prominence retained a configured UIButton even when the
equivalent explicit prominence selected a system UIBarButtonItem. The two paths
have different fitting dimensions.

The shared element now resolves effective toolbar style before choosing the
representation. That pure resolution does not depend on hosting selection. Simple
icon-only filled buttons, implicit or explicit, use the existing system item in
both leading and actions. Their emitted properties are identical except for an
explicit fill. No square constraint, clipping, corner-radius or native geometry
patch is involved. Real requested sizing, styling, theme configuration and
secondary interactions still select configured hosting through the existing
feature checks. Clearing those features returns to the system path on the retained
native node. Explicit appearances retain their established precedence.

No native production source, standalone mapping, Android behavior, public API, ABI,
scrolling or interaction state changed in this follow-up.

## Independent regression checks

The direct implicit/explicit comparison failed in both slots before the correction.
It now compares the complete projected property maps after removing only the
requested fill, across default → explicit green prominence → cleared transitions.
It also checks retained native identity, current callbacks and disabled events.
Separate regressions retain configured hosting for explicit size, shared style
and long press, then verify stale configured properties clear on return to default.
Existing appearance/constructor matrices were updated where they had accepted
the divergent implicit configured path. Expected system selection follows the
owner-approved toolbar contract, not the selector under test.

Fresh validation:

| Check | Result |
| --- | --- |
| Focused AppBar/button Dart file | 143 passed |
| Full natively_widgets suite | 1,005 passed |
| Full natively suite | 110 passed |
| Root test/tool | 34 passed |
| Analysis of changed Dart source/test | No issues |
| Focused native hosting/group tests, iOS 27.0 | 2 passed |
| Focused native hosting/group tests, iOS 26.4 | 2 passed |
| Real-input comparison, iOS 27.0 | light and dark: 1 test passed each |
| Real-input comparison, iOS 26.4 | light and dark: 1 test passed each |

The native tests cover retained configured controls, current menu/event metadata,
and group/item retention against the existing independent UIKit reference. Full
native suites from the preceding work are reused, not claimed as fresh runs.
See the [filtered results](filled-hosting-consistency-validation.excerpt.log).

## Exact house comparison and visual result

The disposable Natively fixture uses `SFSymbols.house` / `Icons.home`, the same
default symbol weight and no explicit sizing in either slot. Phase 0 is implicit
leading / explicit green action; phase 1 swaps those styles; phase 2 clears both.
Each phase is exercised expanded and collapsed, with a 1.2-second actual press on
each item. Both are then disabled/re-enabled and their callbacks updated.

| Runtime and appearance | Leading item frame | Action item frame | Bar expanded / collapsed |
| --- | --- | --- | --- |
| iOS 27.0, light and dark | (24, 66, 36, 36) | (380, 66, 36, 36) | (0, 62, 440, 106) / (0, 62, 440, 54) |
| iOS 26.4, light and dark | (24, 66, 36, 36) | (380, 66, 36, 36) | (0, 62, 440, 106) / (0, 62, 440, 54) |

Values are in points, within floating-point roundoff. These are actual XCUITest
accessibility item frames, not measurements of the full painted glass or an
inferred hit target. Simple configurations have no configured UIButton to measure.
The frame equality and non-overlap were asserted in every phase. Both items were
hittable and activated exactly once per press. Each flow reached counts 6/6 after
the six holds per slot, then 8/8 after two updated callbacks (increment 2 each).
Disabled items reported disabled; re-enabled items used the current callbacks.

Agent inspection of the retained images shows matching circular native toolbar
surfaces, with the requested green fill as the only configured distinction. Both
slots remain circular during native enlargement/highlight on press; no default
capsule is present. The runtime-specific native press appearance is preserved.
These are agent visual observations, not owner visual acceptance.

- [iOS 27.0 comparison sheet](filled-hosting-consistency-ios27.jpg)
- [iOS 26.4 comparison sheet](filled-hosting-consistency-ios264.jpg)

Each sheet has rest / leading held / action held columns, light then dark rows,
and disabled captures. Rest images are XCTest screenshots; held images are
selected from simulator video near logged press calls and visually checked to be
inside the held state. Capture startup offsets were accounted for when selecting
frames. This is visual evidence, not latency or performance measurement.

## Reproduction and restoration

Retained disposable sources:
- [Dart fixture patch](filled-hosting-consistency-fixture.patch)
- [XCUITest method](filled-hosting-consistency-driver.swift.txt)

Apply the fixture patch, insert the method into ControlTests, and build its entry
point with the pinned Flutter Zero runtime in simulator debug mode:
`flutter build ios --simulator --debug -t lib/filled_hosting_consistency_probe.dart`.
Install the built Counter app, set light/dark simulator appearance, and run only
`ControlTests/testNativelyFilledHostingConsistency` through the existing Control
project on each installed runtime. Record using simctl recordVideo when held
images are needed. The fixture includes a route push so a real managed large bar
can be compared expanded and collapsed. It does not replace the owner's example.

Full local logs, recordings, screenshots and xcresults remain outside Git under
`/tmp/natively-prominence-consistency/`; these are local temporary artifacts, not
included repository evidence. Only compact sheets, reproducible sources and the
named excerpt are retained here.

The disposable Dart fixture was removed and ControlTests restored byte for byte
to its starting content. The Xcode project is byte-identical to its starting
content. The owner example was never edited by this task; additional owner edits
arrived during validation and were preserved. Existing native source/test changes
were not modified by this follow-up. No simulator clones remain. Nothing was
staged, committed or pushed.

## Ownership, abstraction and fidelity

Existing abstractions inspected:
- Effective `_hostedBarStyle` and `IconButton._requiresHostedControl`.
- Shared button configuration, native fitting and system/configured projection.
- Existing bar prominence, retained groups, menu representation and event paths.

Reason a new abstraction is necessary: none. This corrects the ordering of two
existing decisions; it adds no coordination, renderer or sizing mechanism.

Ownership analysis:
- Dart owns composition, requested configuration and semantic identity.
- Natively owns contextual style resolution and native representation selection.
- Native platform owns toolbar placement, fitting, background, press interaction
  and overflow.
- Platform requirement being satisfied: equivalent simple prominent requests use
  the same toolbar-native representation and fitting behavior.
- Why existing ownership is insufficient: it is sufficient; the prior selector
  consulted unresolved input instead of the resolved contextual style.

Flutter API verified: existing complete IconButton/AppBar audit reused; no API
shape added. Flutter baseline: pinned 3.47.2. Intentional deviations: the approved
iOS contextual native-toolbar appearance and existing explicit platform styling;
no claim of identical Flutter paint or geometry.

## Remaining limits

No fresh crowded-overflow, RTL, Android native, physical-device or full native
suite run was required for this Dart-only selection correction; existing evidence
is reused for unchanged paths. Configured-feature transitions are protected by
Dart projection and existing native retention tests, not a new visual matrix of
every requested style. No universal visual acceptance or Phase 15 completion is
claimed. Owner acceptance remains open.
