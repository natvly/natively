# ADR-0033 — Defer physical iOS Universal Link association proof

- **Status:** Accepted by explicit project-owner approval on 2026-10-08
- **Date:** 2026-10-08
- **Amends:** [ADR-0032](0032-native-uri-ingress-and-deep-link-delivery.md), acceptance evidence timing only

## Context

ADR-0032 requires separate iOS association and normal OS-selection proof before
Phase 14E acceptance. The project owner has approved deferring **normal
physical-device iOS Universal Link association and OS selection against a
production sample application's real domain** until production sample-app
development. The temporary Cloudflare domain served an updated AASA file, but
Apple's canonical association response still carried the previous Team ID during
the signed Debug/Profile device tests. Normal Notes taps opened Safari. Signed
entitlements, installation, AASA reachability and simulator URI callbacks do not
prove normal physical-device selection.

## Decision

For Phase 14E acceptance only, classify that specific production-domain physical
iOS association/selection proof as **DEFERRED — OWNER APPROVED**. Framework cold
and warm URI callback handling, ingress identity, mapping, RouterDriver delivery,
navigation, native Back, and interaction checks remain required Phase 14E evidence.
Do not classify simulator `simctl openurl` as physical Universal Link selection.
Do not claim Universal Links are fully verified.

During production sample-app development, verify the signed app identity,
Associated Domains, AASA, normal physical-device Universal Link selection,
cold/warm navigation and native interaction using the production domain.

This changes the timing of one acceptance proof. It does not change URI ownership,
the ingress or navigation ABI, public APIs, or Android association requirements.

## Consequences

Phase 14E can be reviewed against its remaining mandatory requirements while the
physical iOS association row remains visible as deferred. The production sample
app cannot claim complete physical Universal Link support until its own domain
and signed identity pass the deferred verification.

## Alternatives considered

- Treat the temporary tunnel's signed entitlement or simulator callback as
  physical association proof: rejected because normal device selection opened
  Safari.
- Block all unrelated Phase 14E verification on the temporary domain: rejected
  by the owner's explicit deferral decision.

## Reversal conditions

If normal physical-device selection becomes available before Phase 14E review,
record and assess that evidence directly. If production sample-app association
cannot be established, retain the limitation and investigate that app/domain
without broadening Natively's URI or navigation ownership.
