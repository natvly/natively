# Retained hosted-content measurement

7 November 2026. Implemented defect correction in the existing subtree owner;
independent of the subsequently approved and implemented `centerTitle` amendment.

## Cause and correction

A descendant's inherited text-scale update could resize its text under the tight
native allocation without invalidating the host's loose preferred measurement.
The native bar consequently retained the previous preferred width. A later
owner/theme rebuild happened to remeasure it, concealing the defect.

`packages/natively_widgets/lib/src/native_subtree_host.dart`,
`_HostedRootElement.markNativeGeometryChanged`, now invalidates its existing
`_HostedLayoutNode` when geometry originates in a descendant. Its normal layout
remeasures against the native offer before publishing preferred geometry. It
does not introduce a sizing constant, native frame override, synchronization
mechanism or new public contract. Existing constraints and native title fitting
continue to own allocation.

## Independent expectations and regression

The deterministic text fixture supplies independent font metrics. At scale 1,
the two-line title prefers 72×20; at scale 1.6 it prefers 115.2×32. The regression
failed before the correction with stale width 72. It passes for both platform
mappings, then clears back to 72×20, retaining root and descendant native IDs.
The failing run was observed in the terminal; no archived red log is claimed.

```sh
cd packages/natively_widgets
dart test test/app_bar_subtree_test.dart
```

Fresh final result: 17 tests pass, including scale clearing. The earlier combined
subtree/list/trailing-text invocation passed 44 tests. The
[Chat integration ledger](../chat_example_2026-11-07/evidence/remaining/hosted-local-scale/PROVENANCE.json)
retains exact logs, actual iOS captures, driver, build logs and original paths.
Actual iOS normal→large→theme→cleared checks pass in 28.261 seconds. The light/dark
large-text captures were inspected: name and status fit. These measurement checks alone do not establish title placement. The subsequent
actual title/transition runs are linked from README.md.
Android build passes; fresh device acceptance is recorded separately in Chat's
current report, rather than inferred from the platform-mapping regression.

Existing abstractions inspected:
- `_HostedRootElement`, `_HostedLayoutNode`, `_HostedContentElement`.
- Layout invalidation/relayout boundaries and AppBar preferred-size publication.

Reason a new abstraction is necessary: none; repair existing invalidation.

Ownership analysis:
- Dart owns inherited context, structural constraints and preferred measurement.
- Natively owns retained subtree identity and preferred-size publication.
- UIKit/Android own the bar's final native allocation and interactions.

Platform requirement being satisfied: the native allocation must receive current
intrinsic information after a retained content update. Existing ownership is
sufficient; a missing invalidation left stale information at that boundary.

Flutter API verified: no constructor/property admission or semantics change.
Flutter baseline: unchanged pinned 3.47.2.
Intentional deviations: none added by this correction.
