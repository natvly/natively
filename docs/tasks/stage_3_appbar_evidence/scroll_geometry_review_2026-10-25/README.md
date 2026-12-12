# Scroll geometry and Scaffold identity review — 2026-10-25

No ABI or ownership change. The owner’s counter fixture is preserved.

## Relative correction and geometry order

Both hosts now capture the live logical offset at the start of the outer host
batch, before new content geometry is installed. Relative corrections use that
baseline, rather than converting the old physical position through the new
extent. Android now begins its scroll batch before applying a geometry property.
The native tests use real mutation order: content extent then correction. They
cover vertical/horizontal, reverse/LTR/RTL, and positive/negative extent changes.
For the independent reversed case: extent 1200, viewport 200, logical 400 means
physical 600; an extent and logical correction of +100 must leave physical 600.
No momentum, gesture, prepared-window or status-top policy was changed.

## Body identity and envelope dimensions

Scaffold keeps one logical slot path in standard and collapsing modes. Native
envelope/body containment is conditional; body Element, State and native child
identity remain retained. Only the bar changes geometry ownership and is replaced.
The regression switches standard → medium → large → standard → large → standard
on both platforms, checks one State instance/no disposal, retained native text ID,
and counter updates before and after switching. It failed on Android before the fix.

Envelope insertion preserves the supplied LayoutParams dimensions (the actual
Dart frame assigned before insertion). Reattachment records the new frame again.
The mismatch diagnostic checks width and height against MDC’s allocation.
A deliberate mismatch proves this guard executes. The Fold acceptance compares
MDC allocation and actual body bounds with the recorded Dart request, instead of
comparing two native-derived dimensions.

## Initial validation (historical; superseded below)

- Dart: widgets 946, layout 292, engine 105, framework 55, natively 110 passed.
- Analysis: changed widgets package clean.
- Android host: 231 tests passed. Fold `emulator-5554`: four collapse acceptance
  flows passed (59.327 s), including the stronger requested-frame assertions.
- iOS 27.0: correction regression passed. Full suite: 156 tests, one skipped,
  five failed tests containing seven failed assertions/errors.
- iOS 26.4: correction regression passed. Full suite: the same 156 tests,
  one skipped, the same five failed tests/seven failures.

[27.0 excerpt](ios27.excerpt.log), [26.4 excerpt](ios26.excerpt.log),
[Fold excerpt](fold.excerpt.log).

The five failed tests emitted mutation ABI v5 while the decoder required v6:
canonical ABI vectors, malformed huge count, registry lifecycle, canonical
navigation begin, and zero-edit prepare. The original diagnosis called these
pre-existing; that attribution was incorrect. These initial runs are not passes.

Correction, 2026-10-25: these literals were missed by the ABI 6 bump in b34f006
(SwiftPM `NativelyIosTests.swift` and `NavigationWireTests.swift`), so they were
introduced by that commit, not inherited. All 13 headers are now v6. The SwiftPM
suite then passed: 156 tests, 1 skipped, 0 failures, on iOS 27.0 and on 26.4.

## Fresh scoped-commit validation

See [commit-validation.md](commit-validation.md) for the exact validated scope,
fresh suite results, the Android setup failure, and the ownership analysis.
These results supersede the historical counts above. The Fold excerpt is reused
prior evidence, not a newly executed physical or emulator run.

## Remaining acceptance

No physical device used. The new body-mode-switch retention coverage is a Dart
reconciliation/native-model test; a real-touch stateful mode-switch flow remains
unverified. Existing Fold collapse flows exercise initial envelope geometry but
do not switch title-size mode in place. No claim of Phase 15 completion.
