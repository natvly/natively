# Carrying the native measurement rejection reason

**Status** · Accepted on 2026-11-18 by the coordinating reviewer under
the owner's delegated approval. ADR-0012 and FFI_ABI record the optional
boundary.

## What the old host can tell Dart

NATM/NATR fitting failure records are exactly 12 bytes. They carry a kind and
status with no reason payload. The exchange may also return a negative status
with no NATR buffer. The UIKit fitting branch catches generic fitting and
configuration errors as `-105`. That same code can originate from a symbol
resolver failure or a missing UIKit fitting environment. The decoder cannot
distinguish these cases from the result it receives.

The Chat session independently reproduced the inherited glyph request
arriving before its toolbar button had a window. The attachment guard rejected
that request. That is evidence for this reproduction. An arbitrary `-105`
is insufficient evidence for that diagnosis. The existing diagnostics now
identify the fitting operation, status, wire version, failed record and
available request context and explicitly say that the underlying reason was
unavailable. The Chat session owns the fitting lifecycle itself.

## Options

| Option | Effect |
| --- | --- |
| Extend NATR failure records | Keeps the cause next to the failing record and can represent all record failures. Older decoders reject these records by length. A new negotiation layer would need to coexist with several NATM versions, alter existing response-capacity calculations, and separately handle negative exchange returns that carry no NATR. |
| Expand status codes | Keeps sizes fixed and works on negative exchange returns. Older intrinsic decoders reject codes outside the admitted range, so this still needs negotiation. Every newly identified native cause becomes a protocol constant. A negative exchange return still has no failed-record index. |
| Existing native diagnostic event | Can print a platform message. It calls back into Dart from inside measurement and is separately logged. It has no reliable correlation to the failing record or to the exception reported later. |
| Optional synchronous diagnostic output | Pairs the first reported cause with the measurement call that produced it. Existing packets, statuses, capacity and caller behavior stay valid. It adds one optional versioned entry point per host and a bounded output for the explanatory data. |

## Proposed boundary

Use `natively_ios_measure_text_with_diagnostics_v1` and
`natively_android_measure_text_with_diagnostics_v1`, discovered by symbol
lookup. The legacy measure entry point is used when this symbol is absent.
The proposed entry point takes the same request, response and response-length
arguments, followed by `uint8_t* diagnostic_bytes`,
`uint64_t diagnostic_capacity`, and `uint64_t* out_diagnostic_length`. It
returns the same Int32 status as the legacy entry point.

The caller supplies up to 256 bytes of diagnostic storage. The optional
diagnostic is a 16-byte little-endian header followed by at most 240 bytes
of UTF-8:

| Field | Meaning |
| --- | --- |
| `i32 status` | The negative status of the associated exchange or error record. |
| `u32 recordIndex` | Zero-based index in this request. `0xffffffff` indicates an exchange-level failure for which a record is unavailable. |
| `u16 kind` | Existing intrinsic operation kind if known. `0xffff` indicates unavailable. |
| `u16 reserved` | Zero in this revision. |
| `u32 messageLength` | Number of following UTF-8 bytes. |

The host initializes the diagnostic length to zero. It only writes a cause
it can establish at a native failure site. It writes at most one cause for
the first rejection that the canonical decoder would surface. The message is
an allowlisted operation-specific diagnostic selected at that site. It may
name the missing condition, such as a toolbar control's unattached window,
without carrying app text, a path, an arbitrary native exception string, or
instructions inferred from the numeric status. Missing details, unavailable
storage or a cause that exceeds the capacity leave the diagnostic length at
zero and preserve the same failure result.

For a framed failure the Dart caller verifies that the index, kind and status
match the first rejected NATR record. For a negative exchange status it
verifies the status and the in-range index or sentinel and uses only the
verified metadata. Invalid or unrelated optional diagnostic data is discarded
and the existing contextual exception remains the report. A success cannot be
converted into a failure by this data, and a failure cannot be converted into
readiness or successful materialisation.

The buffers are borrowed only for the synchronous platform-thread
measurement call. Neither platform retains them or re-enters Dart.
Android's native entry point and JNI/Kotlin measurement path must transfer
only the first verified cause from the same exchange. UIKit records the reason
at the actual rejection site. No last-error cache, shared request identifier,
event, additional callback, or asynchronous recovery is needed. A legacy
host, or either host without a cause for a particular failure, continues to
produce the current diagnostic with a stated limitation.

## Decision and validation

Approve the optional output boundary before changing native exports, JNI
or ABI documentation. Keep the native glyph attachment fix and the failed
navigation rollback acknowledgement as separate decisions.

Required coverage includes absent capability, old-host failure, framed and
negative-exchange failures, first and later record indices, buffer bounds,
malformed UTF-8, status or kind disagreement, zero/oversized output, valid
success, and a known real rejection on each native platform with its reason
from the failing native boundary. Verify that the Dart observer receives
the primary error and that a failed measurement supplies no layout result
or navigation readiness. Platform execution must use approved idle targets.
