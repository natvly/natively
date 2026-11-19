# ADR-0039: Reproducible wireless-debugger toolchain correction

## Approved amendment: managed creation locations on native debug builds

The managed tooling patch can also provide application widget creation
locations for the existing ordinary publication refill diagnostic. The
owner approved the bounded [managed source-link decision](../tasks/framework_error_reporting_2026-11-18/MANAGED_SOURCE_LINK_INTEGRATION.md)
on 18 November 2026.

The Dart 3.12 package graph contains the null reader at
`package:natively_runtime/src/creation_location_v1.dart`. The managed
native debug frontend selects a compiler-only package map that resolves
this file to the SDK reader, while the rest of the runtime package keeps
its normal sources. Both resident and packaged compilation pass one
selected package map. Pub, assets, and the analyzer keep the ordinary
configuration. Generated inputs are keyed by package-map and provider
content and published atomically.

For packages with this marker, the shared build-mode selection enables
the reader and compiler tracking together in native debug. Debug tracking
opt-out, profile, and release use the fallback. A caller that explicitly
supplies raw frontend package-map or filesystem flags retains those
compiler inputs. Managed debug creation metadata can distinguish const
instances created at different sites. Key equality and Element
compatibility keep their existing contracts.

Bootstrap supplies the optional lookup to the Dart publication diagnostic
after admission fails. It preserves the existing exception and throw stack.
The managed SDK keeps its pinned revisions and verifies the combined
patch bytes under a new digest. Native hosts and mutation transport have
no role in the lookup.

Status: Accepted — owner approved 23 October 2026.

## Problem and evidence

The pinned Flutter Zero revision c61ae743ad8c7cf5ebd3152dd62442708f9987c7
launches wireless iOS applications with `--vm-service-host=0.0.0.0`
(`packages/flutter_tools/lib/src/device.dart`). Its iOS discovery path connects
to the device address advertised by mDNS (`ios/devices.dart`).

The running Dart VM service rejects that address at its Host/origin check.
On the owner's wireless iPhone, the same authenticated getVM request produced:

| Host and request | Result |
| --- | --- |
| Advertised device address, valid token | 403 forbidden origin |
| Wildcard bind address, valid token | 200 VM response |
| localhost, valid token | 200 VM response |
| localhost, missing token | 403 missing or invalid authentication code |
| localhost, valid token, foreign Origin | 403 forbidden origin |

These are diagnostic requests, not a proposed Host-header substitution.
The application is functional; debugger attachment repeatedly fails separately.
No authentication or origin checks were disabled.

Dart's public vmservice_server.dart implementation checks Host against loopback
or the HTTP server's bind address and port. This explains the observed wildcard
versus advertised-address mismatch. The public source inspected is current
upstream, not a claim that the engine's exact source revision was reconstructed.

https://github.com/dart-lang/sdk/blob/main/sdk/lib/_internal/vm/bin/vmservice_server.dart

Upstream Flutter Zero HEAD still equals the installed pin at investigation time.
There is no newer upstream revision to adopt as a demonstrated correction.

## Approved scope

Permit a narrowly scoped, versioned Flutter Zero tooling correction through the
existing managed runtime provisioner. Do not mutate an active verified cache in
place. The base revision and engine remain pinned; a checked-in patch with an
explicit digest becomes part of runtime identity and verification. Provision
and verify a fresh generation using ADR-0011's existing atomic activation.
Preserve the previous generation.

The runtime tooling owns device-address selection, service launch arguments,
and debugger discovery. Correct it to bind and discover the same specific
reachable device address, rather than binding a wildcard and connecting with a
different Host. Before implementation admission, a disposable physical-device
probe must establish address availability before launch and prove this mapping
works with the existing iOS launcher and mDNS/device discovery. If that mapping
cannot be established, stop and revise this proposal; do not substitute headers,
disable checks, or introduce a Natively proxy as an implicit fallback.

Do not modify widgets, native UI hosts, application bootstrap, or the engine's
security checks. Do not add dependencies or a second debugging stack.

## Verification required

- A fresh wireless launch connects the Flutter tool to the VM service.
- Hot reload succeeds through that connection.
- Missing/incorrect authentication tokens remain rejected.
- Foreign browser Origins and unrelated Host values remain rejected.
- USB, simulator and Android launch argument behavior remains unchanged.
- Provisioning tests cover patch identity, mismatched patch rejection, and
  preservation of the active generation on failure.

## Existing abstractions and ownership

Existing abstractions inspected: RuntimeManifest, RuntimeCache, RunCommand,
Flutter Zero DebuggingOptions, IOSDevice and MDnsVmServiceDiscovery.
No new rendering/runtime adapter abstraction is necessary. The only proposed
provisioning extension is reproducible patch identity/application.

Dart VM owns authentication and origin enforcement. Flutter Zero owns device
launch/discovery/debugging. Natively CLI owns reproducible toolchain provisioning.
The current CLI delegates launch correctly; it cannot correct the upstream
wildcard-address mismatch through an existing exposed secure host-binding option.

## Owner decision

Owner approved adding a narrowly scoped, digest-verified tooling patch to managed
runtime provisioning, subject to the physical-device probe and checks above.
This is an extension of ADR-0009/0011, not approval to disable security checks,
change the engine, create a proxy, or mark the debugging issue fixed.

## Implemented mapping

For debug-enabled wireless CoreDevice launches only, `IOSDevice.startApp` reads
`connectionProperties.tunnelIPAddress` from the existing CoreDevice device list,
matching the requested UDID. It replaces the wildcard VM-service bind argument
with that concrete address. Existing mDNS discovery continues to obtain the
service port and authentication path; the returned URI uses the same tunnel
address. Missing, malformed, unspecified, loopback or multicast addresses fail
before application launch. There is no wildcard or header-substitution fallback.

USB, simulator, Android, release, and older non-CoreDevice launch paths retain
existing behavior. This is not a claim to fix older non-CoreDevice wireless
hosts. Engine security code, authentication tokens and origin checks are unchanged.
No custom proxy is introduced; Flutter's existing DDS remains in use.

The CLI embeds the exact source/test patch in `runtime_tooling_patch.dart`.
`RuntimeManifest.toolingPatchDigest` records its Git blob SHA-1 and adds it to
runtime identity. Provisioning checks the digest and verifies the complete
tracked Git diff against the embedded patch, including full blob identities.
It rejects any additional tracked edits. The digest is an identity mechanism,
not a new signing/trust service. The base Flutter Zero and engine pins do not
change. The copied tool snapshot/stamp are invalidated in staging so the patched
tool is rebuilt before verification and atomic activation. The active SDK is
never edited in place. Unpatched manifests retain their existing cache identity.

## Physical probe and regression evidence (23 October 2026)

The owner-approved admission probe succeeded on the paired iPhone 14 Pro Max,
iOS 27.0.1, using its CoreDevice IPv6 tunnel over the wireless connection.
The tunnel address was available before launch. The tool connected and completed
a real one-library hot reload; restoring the original example also reloaded.
The entry point was `examples/counter/lib/icon_button.dart`.

Direct requests to the bound VM service returned 200 with a valid token, and
403 for missing/wrong tokens, a foreign Origin, and an unrelated Host.
An initial mDNS discovery warning still occurred before attachment; this change
corrects the 403, not all Apple wireless discovery latency.

The patched upstream launch/device selection suites pass 109 tests, including
wireless bind/discovery agreement and invalid-address rejection. Existing wired,
nonprebuilt and general device tests remain unchanged. CLI tests cover patch
identity, unknown digest rejection, and failed patch application preserving an
existing generation. A disposable copy of the real provisioned generation
accepted the exact patch, rejected an extra tracked edit, accepted restoration,
and rejected altered patch metadata.

The final normal `natively run -t lib/icon_button.dart -d
00008120-000C4CA61168C01E` path provisioned a fresh managed generation and attached
successfully over Wi-Fi. A real tooltip source change reloaded one of 198
libraries in 696 ms; the original file was restored and reloaded afterward.
The final managed VM independently returned the same 200/403 security matrix.
The global path-activated CLI now selects this verified generation; the original
runtime generation remains intact. No device security setting was changed.

Validation: all 80 existing CLI tests plus five new patch tests pass; whole-package
CLI analysis is clean. The 109 upstream tests were run in the isolated pinned SDK
with `FLUTTER_ROOT` set, using `ios_device_start_prebuilt_test.dart`,
`ios_device_start_nonprebuilt_test.dart`, and `device_test.dart`. No physical
Android/USB or simulator rerun was performed for unchanged paths. No Phase 15
completion is implied.

## Verification portability correction — 23 October 2026

Owner approved correcting Git-configuration-dependent verification and removing
the staging patch artefact. The SDK is a Git checkout so the provisioner can
verify the pinned base revision and reject tracked changes beyond the approved
patch; Git is not part of application rendering or the VM service protocol.

Diff generation now fixes prefixes, color, relativity, context, ordering, rename
detection, algorithm, indentation heuristic and blank-line presentation explicitly.
External diff/text conversion remain disabled. Exact full-index patch comparison
is retained: this does not replace integrity checking with a permissive reverse
patch check. The indentation heuristic is enabled explicitly because the approved
patch uses it. Patch identity and runtime generation identity do not change.

Existing RuntimeCache verification/application logic uses internal helpers in
runtime_tooling_patch.dart; no new public CLI API, package, transport or ownership
layer is introduced. The staging tooling.patch is removed in a finally block on
success or failure, before activation. Existing active generations are not
rewritten merely to remove their old unused patch artefact.

Regression tests cover individual and combined Git presentation preferences,
additional tracked edits, already-applied patches, digest/application failures,
and temporary-file cleanup. The complete CLI suite passes 92 tests; analysis is
clean. A read-only check of the installed actual approved runtime also succeeds
with conflicting prefixes, color, relative output, context and indentation
preferences supplied through an isolated environment.

Authentication/origin enforcement, the embedded wireless patch bytes, engine
revision, launch arguments and discovery behavior are unchanged. Existing physical
wireless/hot-reload/security evidence above is reused; this provisioning-only
correction does not claim a new device run.
