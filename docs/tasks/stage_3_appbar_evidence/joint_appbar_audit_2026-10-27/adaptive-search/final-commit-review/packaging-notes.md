# Proposed search commit contents

This is an inventory for later authorized packaging, not a staged patch. Compare
the current diff again before committing. Hashes identify this review checkpoint;
they are not permission to overwrite concurrent changes.

## Production dependencies to keep together

- `packages/natively_widgets`: AppBar integration, search/controller/query builder,
  default disposal/retention, shared editor payload extraction, retained measured
  presentation root, ordinary reconciliation and bounded publication admission.
  The `text_field.dart` changes move common editor payload validation to the shared
  owner; do not omit that extraction or the `text_button.dart` shared capability
  path merely because their names are not search-specific.
- `packages/natively_native_model`: immutable OPEN exit manifest and publication
  model/validation. `packages/natively_ffi`: ABI 8 codecs, independent capabilities,
  internal search events and NATM/NATR v16 search measurement. Include the v7 and v8
  fixtures together to retain compatibility/rejection evidence.
- `packages/natively_layout` and `packages/natively`: intrinsic search request/key,
  cache/service integration and public exports. Keep capability checks before effects.
- Android: search owner, AppBar attachment, measurement factory, host callbacks,
  publication/lease validator, wire decoder and JNI capability exports. The Counter
  light/night theme additions configure the same native Expressive search mapping.
- iOS: search owner, host/event/capability integration, measurement, navigation
  transaction handoff and wire/publication validator. Native search retention and
  results release remain distinct. No hard-edge appearance workaround.

## Tests and reproducible examples

Include the listed Dart widget/root/bootstrap/engine/measurement/transport tests,
Android unit/instrumentation tests, iOS package/Runner/Control tests and test-selection
metadata. The bootstrap cases exercise actual publication resolution; mocked host
acknowledgements are not native validation. Selection metadata belongs with its
tests so fixture-mounted Runner checks are not misclassified as hostless tests.

Include all five dedicated Dart search acceptance entry points. They are fixtures,
not changes to the owner's example. Include CLI generated-source inclusion checks.
The new safe-area regression lives in Control and needs no Runner selector entry.

## Mixed protected Xcode project

Keep the entire working file untouched during this review. A later authorized
commit needs exactly four existing `NativelyAppBarSearch.swift` registration lines:

1. PBXBuildFile `A83BD715CC904E0AB420F001` referencing `…F002`.
2. PBXFileReference `A83BD715CC904E0AB420F002`, source under `native/ios/Sources`.
3. That file reference in the group.
4. That build-file reference in Sources.

Exclude the two symbol-catalogue ordering moves in the same diff. Do not stage the
whole project file. Omitting these four additions makes the normal Counter target
incomplete even though Swift package tests can build the implementation.

## Specifications and evidence

Include the accepted portions of ADR-0044 and ADR-0026, ABI/publication,
reconciliation/supported-surface documentation, ADR index and joint task/audit updates.
ADR-0044 retains clearly labelled unimplemented proposals; including documentation
does not approve or implement them. Historical supersession discussion remains
unapproved and must not be represented as an implemented permission.

The `adaptive-search/` directory contains compact reports, source snapshots,
patches, selected logs, manifests and comparison images. Keep the failed-run record
and later qualifications together. These reproductions are evidence, not additional
production sources. Raw recordings and full logs identified by local paths are not
Git contents. No raw recording, generated build product or cache is proposed here.

## Exclusions

- Every hunk of `examples/counter/lib/icon_button.dart`.
- `examples/counter/assets/sitting 1.png`.
- The unrelated Xcode ordering moves above, plus any subsequent owner changes.
- Ignored generated/build/cache output, local `/tmp` recordings/logs/result bundles.

The inventory covers all Git-visible modified and untracked paths, including
excluded paths. This review does not create an isolated commit tree, so no claim
that a staged snapshot was tested is made. Normal fixture build plus source
dependency review establishes the proposed packaging; any later selectively staged
tree still requires its own diff/dependency check before committing.
