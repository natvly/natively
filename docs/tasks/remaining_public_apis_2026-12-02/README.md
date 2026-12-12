# Public API implementation inventory

The inventory follows the 33 assessed names. The 32 positive assessments are
in scope, including `WidgetSpan` and `SelectionArea` below the table and the
three top-level functions counted individually. `Drawer` is excluded.
The verified count is **12 of 32**. Stock probes and pending approvals do
not count as verified public admissions.

The first slice uses the existing Dart layout owner. Subsequent slices must
resolve native ownership questions and verify each API against the pinned
Flutter baseline before export. See the [API audit](../../API_FIDELITY.md) and
[capability ledger](../../SUPPORTED_SURFACE.md).

| API | Existing work or starting point | Status |
| --- | --- | --- |
| `AspectRatio` | Single-child box layout and constraint fitting | Implemented and verified, experimental |
| `FractionallySizedBox` | Single-child box layout and directional alignment | Implemented and verified, experimental |
| `Wrap` | Existing ordered multi-child layout and native rectangular clip | Implemented and verified, experimental |
| `Switch` | Stock UIKit switch and existing MDC dependency | [Implemented, public admission pending](switch-validation.md) |
| `Checkbox` | Stock Android tri-state control. iOS candidate uses a native button and system symbols. | [Native representation and API review](checkbox-decision.md) |
| `Radio` | Stock MDC direct-child mutual exclusion and native radio role | [iOS representation and Flutter group ownership pending](radio-decision.md) |
| `Slider` | Stock UIKit and MDC continuous range controls | [Implemented and verified, experimental](slider-validation.md) |
| `RangeSlider` | MDC has two-thumb input, iOS needs a shared native range owner | [iOS native capability decision](range-slider-decision.md) |
| `SegmentedButton` | UIKit and MDC own stock single selection | [Implemented and verified, experimental](segmented-button-validation.md) |
| `DropdownMenu` | Search/input and MenuAnchor exist with separate ownership | Pending native interaction audit |
| `showDatePicker` | UIKit `UICalendarView` and stock MDC date dialog | [Implemented and verified, experimental](date-picker-validation.md) |
| `showTimePicker` | Existing UIKit sheet and a stock Android MDC dialog | [Implemented and verified, experimental](time-picker-validation.md) |
| `AlertDialog` | Stock UIKit and MDC presentation, including resolved Material 3 Expressive in the tested app | [Implemented and verified, experimental](alert-dialog-validation.md) |
| `showDialog` | Centered UIKit widget presentation and Material custom panel, with direct native stock alerts | [Implemented and verified, experimental](dialog-extensions-validation.md) |
| `SnackBar` | Audit native transient presentation, action and timing | Pending native contract audit |
| `ScaffoldMessenger` | Audit lifetime and ownership across retained routes and Scaffolds | Pending native contract audit |
| `LinearProgressIndicator` | UIKit determinate bar or unknown-progress spinner, MDC linear in both modes | [Implemented and verified, experimental](linear-progress-validation.md) |
| `TabBar` | Existing navigation destinations and pager are separate public surfaces | Pending selection and indicator audit |
| `TabBarView` | Existing PageView owns native paging | Pending pager and tab controller audit |
| `Drawer` | Existing AppBar leading and route presentation | Excluded from the 32 positive assessments |
| `RefreshIndicator` | UIKit attachment and AndroidX direct interception on ordinary vertical scrolls | [Implemented and verified, experimental](refresh-indicator-validation.md) |
| `Dismissible` | Existing native gesture research | Pending gesture and removal audit |
| `ReorderableListView` | Existing lazy list layout and identity | Pending reorder ownership audit |
| `CustomScrollView` | Existing lazy viewport and sliver delegate geometry | Pending sliver composition audit |
| `SliverAppBar` | Existing native collapsing AppBars, with different public contract | Pending sliver and native chrome audit |
| `AnimatedOpacity` | [Stock paint, hit-testing and accessibility probes](animation-boundaries.md#animatedopacity) | [Visible overflow blocks the current compositor candidates](animation-boundaries.md#visible-overflow-comparison) |
| `AnimatedSize` | [Pinned layout oracle and verified shared layout policy](animated-size-validation.md) | Implemented and verified, experimental |
| `AnimatedSwitcher` | Existing reconciliation and native animation lifecycle | Pending overlapping child identity audit |
| `Hero` | Existing UIKit and Android navigation transition owners | Pending shared-element transition audit |
| `GestureDetector` | Existing [native-first probes and withdrawn ADR](../gesture_detector_2026-11-25/README.md) | Blocked under current ownership and complete-admission decision |
| `InkWell` | Existing native button press feedback, with different scope | Pending press and feedback ownership audit |

`WidgetSpan` remains unsupported. Reconsideration requires approval of a native
inline attachment approach that preserves baseline and constrained line geometry,
child lifecycle, accessibility and selection in both native text systems.

`SelectionArea` remains unsupported under ADR-0020. Reconsideration requires
evidence of native selection across separate mounted controls on both platforms,
or a separately approved change to cross-view selection ownership. Existing
editing and selection inside individual native text controls stay independent.
The [text ownership review](text-selection-boundaries.md) records the attachment
and selection capabilities needed before reconsidering either API.

Initial cross-platform mapping reviews are recorded for the
[native controls](control-preflight.md) and
[picker and dialog routes](presentation-preflight.md).

## Box sizing audit

The first slice uses `widgets/basic.dart`, `rendering/proxy_box.dart` and
`rendering/shifted_box.dart` from Flutter 3.47.2 / Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`.

| Pinned widget | Constructor parameters and properties | Admission target |
| --- | --- | --- |
| `AspectRatio` | `key`, required `aspectRatio`, `child` | All admitted for finite positive ratios with at least one bounded axis. Ordinary key and child reconciliation applies. Parent constraints win when the requested ratio and bounds conflict. |
| `FractionallySizedBox` | `key`, `alignment`, `widthFactor`, `heightFactor`, `child` | All admitted for finite nonnegative factors on bounded axes. A null factor forwards that axis's constraints unchanged. Alignment resolves against ambient directionality. |

Natively exposes mounted box layout through existing single-child widgets and
layout nodes. Flutter's render-object creation/update, dry/intrinsic layout,
and diagnostic extension hooks are outside admission. Fractional overflow
follows the existing native ancestor hit-testing and clipping rules. It has no
independent native view or hit-test boundary. Invalid geometry reports a
framework layout error even outside debug builds.

Both widget Elements reuse the existing single-child reconciliation without
native node registration. The layout packages are unchanged at their
dependency boundaries. The new layout policies are required because
`SizedBox` clamps explicit child sizing to incoming bounds and `Align`
multiplies a child's measured size. Neither implements fraction-of-offer
sizing or ratio fitting. Conformance measures size and child offset in a
locked Flutter oracle, then checks those outputs against Natively layout.
Mounted tests additionally check directionality changes and retained native
leaf identity.

### Reproduce the layout oracles

Copy `box_sizing_oracle_test.dart.txt` and `wrap_oracle_test.dart.txt` as
`*_test.dart` files into a scratch Flutter package with SDK dependencies on
`flutter` and `flutter_test`. Confirm `flutter --version --machine`
reports Flutter 3.47.2, Dart 3.13.2 and framework revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`.
Set `NATIVELY_SIZING_INPUT` and `NATIVELY_WRAP_INPUT` to the respective
input JSON files here. Set `NATIVELY_SIZING_OUTPUT` and
`NATIVELY_WRAP_OUTPUT` to scratch paths and run `flutter test`. Compare
the output with the two checked-in oracle JSON files.

The two oracle recordings cover 18 sizing cases and 15 Wrap cases.
Natively tests consume the recorded inputs, sizes, offsets and clip outputs.
Additional cases cover invalid numeric constraints, missing directionality,
500 ratio invariants, native child identity and an unchanged-size Wrap
updating its clip property without creating or deleting any native nodes.

```sh
dart test packages/natively_layout/test/box_sizing_conformance_test.dart \
  packages/natively/test/box_sizing_public_test.dart
```

## Wrap audit

Pinned Flutter 3.47.2 `widgets/basic.dart` and `rendering/wrap.dart` define
`Wrap` and its two alignment enums. The target admits `key`, `direction`,
`alignment`, `spacing`, `runAlignment`, `runSpacing`,
`crossAxisAlignment`, `textDirection`, `verticalDirection`, `children`
and the existing bounded `clipBehavior` values. All six `WrapAlignment`
values (start, end, center, spaceBetween, spaceAround and spaceEvenly) and
all three `WrapCrossAlignment` values (start, end and center) are in scope.
The definition distinguishes alignment within a run from alignment between
runs. It resolves horizontal direction from an explicit value or the nearest
`Directionality`. Missing direction fails whenever pinned Flutter would
assert that horizontal order or alignment is ambiguous.

Flutter's render-object and parent-data diagnostics, intrinsic and dry layout
hooks are outside admission. Rectangular geometry clipping uses the existing
native clip property for `hardEdge` and `antiAlias`. `antiAliasWithSaveLayer`
is outside the existing compositor contract and fails clearly.
The accepted conditional projection keeps default `Clip.none` virtual and
keeps the opt-in boundary mounted while overflow appears and disappears.
Layout reports overflow. Only the existing mutation pipeline publishes the
property, and UIKit and Android own painting and hit testing. The new layout
node is needed because Flex only positions a single run and Stack needs
explicit parent data or overlap.

### Native Wrap verification

Run `wrap_runtime_probe.dart.txt` as a Dart entry point in a disposable
Natively application. The probe holds the Wrap at 150 × 80 logical units.
It increases the second child's height, then restores it while retaining
the opt-in clip boundary. The two solid colors let the driver sample paint
independently of accessibility and touch handling.

| Probe | iOS 26.4 on iPhone 17 Pro Max | Android 16 (API 36) on Pixel 9 Pro |
| --- | --- | --- |
| Inside / outside sample | (32, 214) / (32, 265) points | (96, 724) / (96, 877) pixels |
| Short, overflowing with clip, then restored | Red inside, background outside throughout | Red inside, background outside throughout |
| Overflow with `Clip.none` | Red at both points | Red at both points |
| Native taps | Inside increments after every clipped transition. Outside increments only when the clip boundary is absent. | Same result using adb touch input and UIAutomator counter queries |

On iOS the observed colors were `[255, 34, 34]` and
`[245, 245, 245]`. On Android the sampled colors after image color space
conversion were `[255, 60, 44]` and `[247, 247, 247]`. The outside tap did
not increment the counter while overflow was clipped. The inside taps
after resize and restore moved the count from 1 to 2 to 3. The final
unclipped outside tap moved it to 4 on both hosts. A virtual `Clip.none`
Wrap therefore can receive touches through a visually overflowing native
child beyond the logical Wrap allocation. Flutter's RenderBox stops its
hit test at its bounds. Natively keeps the existing native ancestor's
bounds and interaction rules.
