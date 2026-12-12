# ADR-0073: Stock single-selection SegmentedButton

**Status:** Bounded implementation approved 3 December 2026. Public admission
requires the pinned semantic oracle and real UIKit and Android verification.
See the [constructor audit](../tasks/remaining_public_apis_2026-12-02/segmented-button-decision.md).

## Ownership

`SegmentedButton<T>` keeps a controlled `Set<T>` containing exactly one
listed value. The surrounding key and the values in the segment list supply
control and segment identity respectively. A null callback disables the
control. Individual segments may be disabled, including the selected segment.
A plain `Text` label projects its nonempty single-line data to the native
title. The title supplies the native accessible name. Omitted, styled, rich
or arbitrary labels fail with a diagnostic. The control uses native title
typography, accessibility and selected appearance. Clearing selection,
multiple selection, vertical orientation and the Flutter selected checkmark
are outside this slice.

Dart owns the selection request, values and callback. Natively owns the
retained native control and per-value token association, enabled and ordered
descriptors, property observation, and strict fitting. UIKit and MDC own the
segment visuals, fitting inputs, interaction and accessibility. Use
`UISegmentedControl` on iOS and an MDC `MaterialButtonToggleGroup` with
single selection and required selection on Android. Consume the native
activation that changes selection once, including when Android also reports
the prior segment being unchecked. A programmatic selection has no user
callback. An unaccepted native selection returns to the latest Dart request
through the existing native property observation and commit path.

Retain tokens across compatible updates and reordering. Remove a token when
its value leaves the list, even when that value might be inserted later.
Resolve actions by token against the active control and its current enabled
segments. Ignore an obsolete activation after an affected segment retires.
Do not recreate segments on selection-only changes. Use native segment
selection and fitting without custom painting or input recognition.

## Additive wire allocation

The canonical Dart, iOS and Android version registries were checked through
LinearProgressIndicator v33. Reserve NATM/NATR **v34**, kind **10**, backed by
an independent optional `natively_<platform>_segmented_button_abi_version()`
which returns 1. Use the existing 16-byte header and 1–4096 records.
Each request record has u32 total length, u16 kind 10, u16 zero, u64
metric-context serial, and UTF-8 JSON array of ordered plain title strings.
The record length determines the title payload length, with at most 32768
payload bytes. The existing 28-byte result carries native preferred width,
height and the standard non-baseline sentinel and status. All records are
validated before committing any response. Layout accepts a larger parent
minimum and rejects bounds below the preferred fit.

`NativeSegmentedButton` has a retained string property `segmentDescriptor`
using `[1, [[token, title, enabled], ...]]` with unique positive signed
32-bit tokens and a 32768-byte UTF-8 limit. `segmentSelection` is one token
of an entry. `enabled` and `textDirection` use the ordinary properties. The
`segmentChanged` event carries one positive token in four little-endian
bytes. A projection may update the descriptor and selection in one commit.
The selection is applied from the latest committed token and order,
independent of the order of these two properties within the commit.

## Required proof

Independently verify stock fit and selected appearance, per-segment and
whole-control accessibility, native activation, no action on a selected
segment, accepted and rejected selection, no-rebuild rejection, live
updates and reorder, constrained fitting and RTL. Older native host
binaries are identified through the capability query. Record the OS versions
actually verified separately from the host binary capability.
