# ADR-0010: Pre-release source distribution and host handshake

**Status: Accepted — explicitly approved by maintainer on 2026-09-13**

## Confirmed problem

All Natively packages are unpublished workspace packages. A generated hosted
`natively: ^0.1.0` dependency cannot resolve. ADR-0009 specifies runtime provisioning
but does not select a distribution mechanism for the framework and native hosts.
The iOS thread probe is currently supplied only by an example's spike-named symbol.

## Proposed decision

For local pre-release development and CI, `natively create` copies a self-contained
source snapshot from the CLI's matching source distribution into the generated
project under `natively_sdk/`. This contains the transitive framework packages,
canonical `native/ios` and `native/android` sources, and provenance metadata.
Generated package manifests use project-local relative dependencies, with workspace
resolution removed from copied manifests. No hosted Natively package, repository
path, symlink back to the checkout, SDK checkout, or developer absolute path is
required. Existing third-party notices are preserved. This is a local source
workflow; it does not select a licence or authorize a public release.

The complete canonical Counter platform projects supply application infrastructure
(Xcode project/workspace, Gradle wrapper, Activity/AppDelegate and acceptance tests).
Generation adjusts identifiers and native source references to the project-local
snapshot. It does not fork the host implementation or introduce another rendering
pipeline. Framework snapshots change only through explicit regeneration/upgrading.

Add the symmetric `bool natively_ios_is_main_thread(void)` host capability alongside
the existing Android probe. Bootstrap requires readiness and thread probes and
rejects old hosts missing these capabilities before resetting or dispatching.
At the time of this decision the mutation wire format remained ABI v1. Phase 11 native-backed animated scrolling later extended `SCROLL_TO` and advanced the mutation wire to ABI v2 under ADR-0017; Phase 13's native ensure-visible command advances it again to ABI v3. Existing symbols remain available for
low-level tests; phase report symbols are optional test instrumentation. The CLI,
framework snapshot and native hosts are distributed together at the same version;
mixing legacy hosts with the new bootstrap is unsupported and fails clearly.

## Alternatives

Hosted publication is unavailable while the licence/release decision is pending.
Git dependencies cannot include the current uncommitted implementation or supply
native application integration on their own. Depending on the source checkout
would fail the explicit outside-repository requirement.

## Costs and limits

Each generated project carries a framework/native source snapshot. This avoids
external checkout dependencies but increases project size and requires explicit
upgrades. Public package/binary distribution remains a separate future decision.
Real generated Android/iOS builds and device tests are required before the gate
can be declared complete.
