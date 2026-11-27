# Flutter Compatibility Strategy

## Goal

Natively should be familiar to Flutter developers and progressively compatible with well-defined portions of Flutter's programming model.

Compatibility must be semantic, not cosmetic.

## Compatibility levels

### Level 0: Dart compatible

Pure Dart business logic works unchanged.

### Level 1: conceptual API compatibility

Natively provides familiar concepts:

- Widget
- StatelessWidget
- StatefulWidget
- State
- BuildContext
- Key
- Row
- Column
- Padding

Names alone do not imply identical semantics.

### Level 2: tested semantic compatibility

A supported API passes Natively's defined Flutter conformance fixtures.

### Level 3: source migration compatibility

An application can migrate selected UI code with import changes and small documented edits.

### Level 4: source compatibility

Specific documented code can compile with no source changes under a compatible Natively toolchain.

This is a long-term target, not an initial promise.

## Import strategy

Practical early target:

```dart
import 'package:natively/natively.dart';
```

rather than pretending to be `package:flutter/material.dart`.

A future compatibility package may provide a narrower migration layer.

### Native SF Symbols (ADR-0038, approved 2026-11-04)

The experimental `SFSymbols` catalogue is a Natively extension. Every name in its
identified public Apple release inventory is exposed, including public aliases,
localized/directional variants and usage-conditioned names. Technical API access
does not waive Apple's usage conditions. Catalogue completeness is independent
of availability on a particular device; each constant records its own minimum
iOS version. See the [catalogue contract](../tool/icon_catalogues/README.md).

UIKit owns symbol drawing and native adaptation. The existing `arrowBackward`
fixed pair preserves per-icon direction selection; other names travel unchanged.
`Icon.textDirection` cannot uniformly force a native-owned variant across button
images, bar items and label text attachments. No synthetic mirroring, private
lookup, custom artwork or fallback renderer is admitted.

The accepted availability behavior is unchanged: validate the recorded minimum,
then require UIKit resolution. Failure rejects the measurement/mutation request
with the existing status and actionable native log. Batch rejection preserves
committed UI atomically; it is not silent glyph substitution. An application
selects an available symbol explicitly. Neither a new fallback nor a runtime
capability API is introduced by catalogue expansion. Older runtime behavior
without fresh evidence remains a documented verification gap. Phase 15 stays open.

## Pure Dart packages

Pure Dart packages should work naturally if runtime assumptions are satisfied.

## Flutter-dependent packages

Packages importing Flutter framework APIs are not automatically compatible.

Examples include many packages built specifically on:

- Flutter Widgets
- RenderObject
- SchedulerBinding
- platform channels
- dart:ui

Natively should provide explicit compatibility adapters where justified rather than pretending those packages are pure Dart.

## State management

State-management libraries should be evaluated by dependency layer.

A pure Dart state library is easier to support than a package tightly coupled to Flutter's widget layer.

Compatibility status should be documented package by package.

## Material and Cupertino

Natively's purpose is native UI, so "Material" and "Cupertino" need careful semantics.

Possible future directions:

- `natively/cupertino.dart` maps to UIKit-native conventions
- `natively/material.dart` maps to Android-native/Material controls

Do not promise that Flutter Material pixel output will be reproduced.

## Flutter semantics as a behavioural reference

For supported layout APIs, Flutter may be used as a behavioural oracle.

Natively should not copy Flutter implementation unnecessarily.

The objective is compatible observable semantics where useful.


## Tooling compatibility

Natively's initial tooling strategy is to inherit as much of the existing Flutter developer workflow as practical through Flutter Zero.

Desired experience:

```text
debug/run
hot reload
hot restart
device selection
VM service/debugger
iOS/Android builds
```

may initially be provided by compatible Flutter tooling underneath a Natively-specific developer experience.

A future `natively` CLI should preferably orchestrate or wrap this substrate rather than reimplementing the full Flutter toolchain.

Tooling compatibility does not mean Natively uses Flutter's renderer.


## Version policy

Conformance must record the Flutter version it targets.

Compatibility statements should look like:

```text
Natively Row semantics conform to the tested fixture set generated with Flutter X.Y.
```

not:

```text
Natively is fully Flutter compatible.
```


## Pinned behavioural baseline

The initial conformance baseline is **Flutter 3.47.2 / Dart 3.13.2**.

See `docs/COMPATIBILITY_BASELINE.md`.

Never generate conformance expectations against an unpinned `stable` or `latest` installation.


## API fidelity

Public source compatibility requires more than familiar class names.

Constructor shapes and parameter ownership must match the pinned Flutter API wherever Natively claims source compatibility.

See `docs/API_FIDELITY.md`.


## Native alternatives across platforms and runtime versions

MenuAnchor's owner-approved initial feature boundary is Android24+ / iOS17.4+;
the framework still supports iOS16. The completed alternatives assessment did not
establish a compliant older visible-trigger mapping. Applications choose a real
alternative using the existing capability snapshot before declaring a menu; see
[native menus](NATIVE_MENUS.md). An unsupported declaration is rejected under the
policy below; no unavailable-OS no-op or availability-only exception is added.
Older menu runtime execution remains unverified and tracked for future admission.

This is a framework-wide admission policy, accepted by the owner on 2026-10-27
([ADR-0006 amendment](adr/0006-native-first-capability-model.md#accepted-amendment--native-alternatives-before-rejection-2026-10-27)).
It applies when the preferred native API is unavailable on a supported platform,
runtime or implementation stack. An availability annotation alone is not a
feature classification.

Before classifying a request as unsupported:

1. Define its essential content, behavior, supported explicit styling and
   accessibility semantics. Separate those from a particular platform appearance.
2. Check existing supported native alternatives in the same stack. Assess them
   against layout and measurement ownership, reconciliation/native identity,
   interaction, accessibility, and update/clearing contracts.
3. Prefer a validated native fallback that preserves those essential semantics.
   Document legitimate differences in appearance, placement or animation. Preserve
   unspecified native defaults and supported explicit requests; clearing restores
   the current native default.
4. Also assess an intentional, explicitly documented and tested no-op where it is
   compatible with the declared API contract. Such behavior is supported
   compatibility, not an implementation omission. State the availability boundary,
   what has no effect, resulting content or functional limits, and capability
   information callers need to adapt. Do not invent a no-op to hide missing
   implementation or silently drop actions, security guarantees or essential
   functionality. Native appearance differences do not themselves require errors.
5. If neither a native mapping nor an admitted compatibility behavior covers the
   request, expose the capability limitation and actionable adaptation path, then
   fail the unsupported request clearly. Invalid arguments and broken framework
   invariants still fail. Distinguish a missing native API, an unverified candidate,
   an intentional no-op, and an older host unable to transport the request; name
   the setting and relevant platform/runtime or host requirement. An old host is
   not permission to send an unknown wire record: select an already supported
   encoding if it can express the declared behavior, otherwise require an upgrade.

Record alternatives considered, evidence, remaining limits and the chosen mapping
or no-op in the relevant capability/ADR, API documentation and supported-surface
entry. Tests must cover the declared behavior on both sides of an availability
boundary, including update/clearing and preserved essential functionality. A
plausible alternative is not verified support. An unavailable test environment is a validation limit,
not evidence that a native alternative cannot work.

This policy permits native controls, approved native composition and native
subsystems; it does not authorize custom rendering, interaction emulation,
replacement layout ownership, or new lifecycle machinery to avoid an exception.
Those decisions retain their existing approval gates. It does not itself implement
fallbacks or silently supersede feature-specific accepted decisions. Reassess them
when the feature is admitted or changed, recording any required amendment.

The experimental `NavigationBar.ios.bottomAccessory` uses `UITabAccessory`
on iOS 26 and later. On iOS 18 with host capability 13, the retained
regular content occupies a transparent 64-point allocation above the
visible stock bottom bar. A qualifying primary scroll can draw behind
it and keeps the last row clear at rest. iOS 15–17 and iOS 18 hosts
with capability 12 use a reserved 52-point strip. Hosts below 12,
Android and legacy top-bar or sidebar presentations omit the slot. See
[ADR-0058](adr/0058-legacy-ios-bottom-accessory.md).


### AppBar subtitle and Android alignment — accepted 27 October 2026

`AppBar.subtitle` is experimental plain Text secondary content. Android uses
Toolbar/CollapsingToolbarLayout; iOS 26+ uses both managed compact/expanded
attributed subtitles. On supported iOS releases before iOS 26, **neither subtitle text nor styling
is displayed**. This owner-approved content limitation is an intentional no-op,
not a prompt/titleView fallback. Titles, actions and navigation geometry remain
unchanged. No exception is thrown solely for this OS boundary.
`ConfiguredButtonMeasurementContext.supportsAppBarSubtitle` combines independent
host content-projection capability 1 with numeric OS availability, so applications
can supply alternative content. An older host lacking projection support still
requires an upgrade; OS availability does not imply protocol compatibility.

AndroidAppBarStyle's nullable compact/expanded alignment fields have a documented
no-op on iOS. Clearing restores current native Android placement. Wrapping and
truncation remain native-owned; no exact-line-count or forced-newline API is
admitted. Availability-branch tests on iOS 26.4/27.0 are not execution evidence for
supported iOS releases before iOS 26, which remains an explicit validation gap.

### Search-entry compatibility — accepted ADR-0044 amendment, 31 October 2026

`AppBarSearchEntry` is an experimental Natively extension. Adaptive preserves all
existing behavior. Entry is fixed for one native owner. Changing its value on an
AppBar uses a fresh Search child on the existing AppBar, including during hot
reload. Retained placement, controller and style updates keep the same entry.
[Entry replacement](adr/0044-appbar-search-entry-replacement.md).

UIKit inline appBar+field requires titleless/subtitleless composition and uses a
separate public UISearchBar plus directly presented UISearchController. Its idle
entry and active editor need not share placement or identity. Automatic field uses
the pinned managed row. Icon below iOS 26 uses an ordinary native item and direct
presentation; automatic row uses the accepted stacked/hidesSearchBar fallback.
None installs no built-in entry and directly presents from application intent.
Older-runtime execution is owner-deferred; API availability is not execution proof.
No automatic runtime exception, custom rendering or hard-edge workaround is added.

Nondefault entry needs independent host capability 1; a host lacking it is an
incompatible protocol, not an older-OS limitation. Default adaptive retains older
wire selection. Neither entry capability nor v18 upgrades nested button support.
The accepted iOS 26.4 navigation-legibility limitation remains unfixed. Managed
search-item ordering remains deferred. See the complete mapping in ADR-0044 and
[focused implementation evidence](tasks/stage_3_appbar_evidence/joint_appbar_audit_2026-10-27/adaptive-search/search-entry-options-2026-10-31/implementation/README.md).
