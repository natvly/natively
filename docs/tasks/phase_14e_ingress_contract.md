# Phase 14E — application link configuration and ingress handoff contract

**Status:** implementation contract frozen 2026-10-07 under accepted [ADR-0032](../adr/0032-native-uri-ingress-and-deep-link-delivery.md). This is not Phase 14E acceptance evidence.

## One application configuration source

An application may place `natively_links.json` beside `pubspec.yaml`:

```json
{
  "version": 1,
  "https": [
    {"origin": "https://example.com", "pathPrefix": "/app"}
  ]
}
```

Absence means no external HTTPS origin is admitted. `version` must be exactly
`1`; `https` is a nonempty list of entries. Each origin is an absolute HTTPS
URI containing only a DNS host, with no userinfo, explicit port, path, query or
fragment. Hosts are normalized to lowercase ASCII. A path prefix is an optional
literal absolute path (`/` by default) without empty, dot, dot-dot, percent
escaped, query or fragment segments. Duplicate or overlapping origin/prefix
entries are rejected, rather than depending on declaration order. Prefix
matching is at a segment boundary. After removing a non-root prefix, the
remaining path is the canonical application path, or `/` if empty. The original
query is parsed once; repeated values for each name retain their order, while
distinct-name ordering follows ADR-0030. Fragments, malformed percent escapes,
unsupported authorities and non-hierarchical paths fail explicitly.

The CLI reads this one file before `run` or `build`. It generates the iOS
Associated Domains entitlement and Android App Link intent filters, and passes
the validated configuration into the Dart build as a compile-time value. The
native callbacks never perform application location mapping. The generated
application may edit `natively_links.json`; regeneration must not replace it.
Remote AASA and `assetlinks.json` remain the application owner's responsibility.
Changing the file requires a rebuild; hot reload does not alter OS association.

## Ingress-only bridge ABI v1

This protocol is separate from mutation ABI v5, navigation commands/events,
native-node events and native presentation settlement. Its only payload is an
immutable delivery envelope. The exact C boundary is:

```c
uint32_t natively_<platform>_ingress_abi_version(void); // exactly 1
int32_t natively_<platform>_ingress_initial(uint64_t session_epoch,
                                            struct natively_ingress_record *out,
                                            uint8_t *uri_buffer,
                                            uint32_t uri_capacity);
int32_t natively_<platform>_ingress_next(uint64_t session_epoch,
                                         struct natively_ingress_record *out,
                                         uint8_t *uri_buffer,
                                         uint32_t uri_capacity);
int32_t natively_<platform>_ingress_bind(uint64_t session_epoch,
                                         void (*notify)(uint64_t epoch));
int32_t natively_<platform>_ingress_ack(uint64_t session_epoch,
                                        uint64_t host_incarnation,
                                        uint64_t delivery_sequence);
void natively_<platform>_ingress_unbind(uint64_t session_epoch);
```

`natively_ingress_record` is a fixed 32-byte, naturally aligned structure of
four unsigned 64-bit fields: `host_incarnation`, `delivery_sequence`,
`session_epoch`, and `uri_length`. Both reads copy into a Dart-provided buffer
and never transfer native ownership. The callback is only a signal that warm
records are available; it carries no borrowed URI memory. Dart binds, drains
`next`, and drains again on each signal. This is event-driven delivery, not
periodic polling. It is compatible with an asynchronous Dart FFI listener.
The URI is strict UTF-8, with no NUL terminator, length 1–8192 bytes. Zero
incarnation, sequence or epoch, oversized/invalid UTF-8, and missing pointers
are invalid. The native owner allocates a random nonzero host incarnation at
process-host creation and an increasing nonzero sequence for each real OS
delivery, shared by cold and warm deliveries. Reforwarding a single OS event
retains its envelope ID. Sequence overflow is an explicit failure, never wrap.

Return values: `0` success, `1` no initial envelope, `2` supplied buffer too
small (record contains required length; no URI bytes copied), negative values
for invalid input, unsupported ABI or closed host. A read never consumes or
acknowledges the envelope. `initial` addresses only the cold slot. `next`
returns the lowest-sequence unacknowledged warm envelope. `bind` installs one
callback for that epoch; an already-pending warm envelope causes a signal.
`ack` is
idempotent for an already acknowledged ID and only removes that pending
envelope; it does not imply navigation settlement. Unknown ID or mismatched
epoch is rejected. `unbind` prevents further signal dispatch for the epoch
before Dart releases its callback. A signal may already be queued on Dart's
isolate after unbinding; its epoch check makes it inert. Native signal delivery
is serialized and does not hold a lock while invoking Dart. No native call into
the callback may begin after `unbind` returns.

The initial slot is assigned once to the first admitted cold OS delivery before
Dart starts. A later delivery is warm even if Dart has not mounted. A session
reset closes the old callback epoch; acknowledged envelopes never replay, while
unacknowledged envelopes retain their IDs and can rebind to the new epoch.
The native owner stamps the currently bound epoch only at delivery/read time;
the stable incarnation and sequence do not change. Old-epoch callback work
cannot navigate a new session. Host recreation allocates a new incarnation.
The bridge stores only pending envelopes and acknowledgements, never route
state, native presentation state, or mapped application locations.

No ingress symbol may be wired into production until a test proves initial
read, warm ordering, duplicate acknowledgement, stale-epoch rejection,
unbind-before-callback-release and reset/rebind with stable identity.
