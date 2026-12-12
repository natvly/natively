# Primary-scroll invalidation — 2026-10-23

## Scope and ownership

Dart-only performance correction. No native host, API, navigation ownership,
publication semantics, or full-materialisation fallback changes. This does not
complete Phase 15 or the large-title acceptance work.

Existing abstractions inspected:
- NativeControlRootElement native membership, measurement context and materialisation.
- NativelyPrimaryScroll / _PrimaryScrollElement selection and layout configuration.
- _AppBarElement configuration and element lifecycle.
- MultiChildLayoutElement keyed child reconciliation.
- LazyScrollViewElement range reconciliation and existing presentation-root boundaries.

Reason a new abstraction is necessary:
- No new owner, registry, queue, epoch or state machine is needed. Internal tree
  helpers find the existing presentation boundary and inspect moved branches.
  Elements retain their existing boundary reference across logical detachment
  because the framework clears the parent before delivering deactivation.

Ownership analysis:
- Dart owns structural layout and selection configuration.
- Natively owns element identity, native membership and property publication.
- The native platform owns scrolling and managed navigation chrome.
- Platform requirement being satisfied: preserve the existing managed primary
  scroll selection and large-title admission rules.
- Existing ownership is sufficient. The defect was invalidation attached to
  generic native membership, rather than to selection inputs.

## Change

Generic native structure changes still set `_full = true`, but no longer walk
all primary-scroll elements. Candidate mount/removal/candidacy, managed AppBar
mount/removal/title-size changes and retained keyed branch reorder invalidate
selection in the affected route. Reorder inspection runs after the new child
order is published and inspects moved retained branches only.

Presentation roles are fixed for an element lifetime; replacing a boundary
mounts/removes its selection inputs. Platform changes invalidate all routes;
metric-only context changes do not invalidate primary selection. Nested scroll
mount/removal does not displace an outer candidate. A newly mounted nested scroll
still validates large-title restrictions during its own first layout, including
when it first enters a lazy window.

## Independent regression evidence

- Operation-count test: 100,000 outer entries with horizontal 20-item inner
  lists, several range shifts; no root selection traversal and no retained
  primary wrapper marked for layout. Failed before the correction, passed after.
- Candidate insertion/removal, candidacy update, AppBar insertion/removal,
  retained large-title change, platform versus metric-only context update,
  route-local invalidation, and retained keyed branch reorder.
- Reorder test failed before the explicit reorder notification (the old first
  scroll remained selected), then passed with it.
- Large-title fixture starts with plain lazy rows; a nested horizontal scroll
  entering later rejects before successful publication.
- Full package suites: natively_widgets **933**, natively_engine **95**,
  natively_framework **55**, all passing. Widgets analyzer: no issues.

These are requirement/operation assertions, not timing thresholds. Existing
primary-scroll, Scaffold, AppBar, lazy viewport and navigation tests are included
in the full widgets suite.

## Reproducible JIT measurements

Run from repository root:

```sh
dart --packages=.dart_tool/package_config.json docs/tasks/stage_3_appbar_evidence/primary_scroll_invalidation_2026-10-23/probe.dart
```

[Probe source](probe.dart): 100,000 entries, itemExtent 50, viewport 400×850,
1,200 events 25 logical pixels apart through `dispatchEvent`, then `flushLayout`
and `materialiseIncremental`. Discard first 200; total is the remaining 1,000
samples, p99 is sorted sample 990. Nested rows contain 20 horizontal entries;
plain rows contain Text. No native host or measurement service is involved.

Five independent VM invocations per version; table entries are medians of each
run's total and p99. Historical packages were extracted outside the working
checkout and used the same probe and external dependency package configuration.
“Before” preserves the uncommitted tree at task start. Times are milliseconds.

| Workload | 6ffbc6f total / p99 | Before total / p99 | After total / p99 |
|---|---:|---:|---:|
| Nested horizontal lists | 86.693 / 2.296 | 602.278 / 14.279 | 128.489 / 2.895 |
| Plain Text | 38.662 / 0.857 | 52.438 / 1.055 | 43.826 / 0.897 |

Source: [measurements.log](measurements.log). Nested total improves about 79%;
plain total improves about 16%. These are Dart VM JIT observations on this Mac,
not native frame-rate evidence or portable performance guarantees. Outliers are
retained in the log. A later seven-run interleaved control after the reorder
notification measured current plain 46.702 ms and nested 130.522 ms (see
[wrapper-ablation.log](wrapper-ablation.log)); timing varies between blocks.

## Secondary investigation — report only

The reproducible historical step is **52697c7a95e3d347a3df79547c1543dcfeb21101**,
`feat(navigation): add scoped retirement and coherent publication protocol`.
Five interleaved parent/commit invocations isolate a 39.320 → 44.595 ms plain-row
step. The preceding 33ab7f0 and later cb9a209 comparisons do not establish
similar independent steps in this run:

| Revision | Plain total median (ms) |
|---|---:|
| 33ab7f0 parent | 40.105 |
| 33ab7f0 | 38.659 |
| 52697c7 parent | 39.320 |
| 52697c7 | 44.595 |
| cb9a209 parent | 44.793 |
| cb9a209 | 45.275 |

See [paired-history.log](paired-history.log). Earlier exploratory blocks
([early-bisect.log](early-bisect.log), [secondary-bisect.log](secondary-bisect.log))
were noisy and are not used to blame 33ab7f0 or cb9a209.

An isolated diagnostic in an extracted 52697c7 tree replaced **only**
`NativeControlRootElement.materialise(Element)` with that method from 52697c7's
parent, leaving the rest of the commit intact. Five interleaved invocations:

| Diagnostic | Plain total median (ms) |
|---|---:|
| 52697c7 unchanged | 44.978 |
| 52697c7 with parent materialise method | 40.582 |

See [materialise-ablation.log](materialise-ablation.log). The method changed
from directly constructing the snapshot to building the live-node map, rebuilding
child-order maps and copying each node, including when `_nativeLeases` is empty.
The lazy membership changes still require full materialisation, so this added
work is exercised by the plain-row benchmark. This identifies a concrete
contributor to the residual slowdown, independently of primary-scroll
invalidation. It does not prove that every millisecond of the current-versus-
6ffbc6f gap comes from that one method.

A separate seven-run diagnostic removed the primary-scroll wrapper from the
current extracted widget package: plain 46.974 ms versus current 46.702 ms.
That did not recover the residual plain-row cost. See
[wrapper-ablation.log](wrapper-ablation.log).

Both ablations were outside the checkout, solely for attribution. They are not
proposed fixes and are not safe replacements for the navigation ownership
contract. No secondary performance fix was made. Any future optimisation of
retirement/publication must independently preserve those contracts and satisfy
the Phase 14 audit requirement.

## Remaining limits

- No native runtime measurements were requested or performed here.
- The full-materialisation fallback remains intact; its cost is not solved here.
- JIT timing varies across runs; operation-count regressions are the stable
  acceptance tests.
- The working tree already contained extensive unrelated changes. This task
  preserved them and changed only the listed Dart selection/reconciliation
  sources, its tests, PERFORMANCE_ARCHITECTURE and this evidence folder. Nothing
  was staged, committed or pushed.
