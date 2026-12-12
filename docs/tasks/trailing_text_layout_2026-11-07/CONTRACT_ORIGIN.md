# Trailing text layout — original scoped proposal

Historical proposal extracted without changing its contract wording. Its pending
approval language is superseded by [the recorded approval](../app_bar_supplementary_content_2026-11-07/APPROVALS.md).
The complete pre-relocation documents remain in the shared history archive.

## T — native final-line geometry and reusable trailing text composition

Expected: timestamp plus native delivery mark at the trailing edge of the final
message line when it fits; otherwise a new metadata line. Current Column always
adds a footer. TextSpan supports styled text only; adding spaces, estimating glyph
width in Dart or assuming the widest paragraph line is the final line is incorrect.

Proposed bounded extension: request optional final-line metrics through the existing
native text measurement owner, then admit one Natively extension widget,
TextWithTrailing, composed from an existing Text and a passive trailing widget.
This is not a claim to Flutter WidgetSpan semantics. Proposed constructor:

```dart
TextWithTrailing(
  text: Text(message.text, style: bodyStyle),
  trailing: MessageStatus(message: message),
  gap: 6,
)
```

The proposed default gap is 0; Chat supplies 6 explicitly. The bounded internal
baseline query and exact candidate measurement record are in [the concrete contract](README.md).
Its refined native comparison rejects borrowing text-view metrics for UILabel.
The proposed body instead reuses the existing passive SelectableText native owner
with interactive selection disabled, so rendering and final-line geometry have
one native owner. Ordinary Text rendering is unchanged. This opt-in mapping is
part of the requested T decision, not an already-approved implementation.

Native shaping supplies the final line's typographic rectangle, baseline and resolved
direction in paragraph coordinates, including explicit newlines/mixed scripts.
The existing Dart layout owner fits both allocations within parent constraints:
use the final line if its occupied interval leaves the trailing allocation plus gap;
otherwise put trailing on the next line. Ambient direction determines the bubble's
trailing edge independently of message glyph direction. Preserve natural width,
text scale and quoted-content minimum width; don't truncate content to fit metadata.
Text and trailing native leaves retain their separate semantic identities.

Owners: natively_layout intrinsic measurement contract, natively/FFI measurement
request/result representation and corresponding UIKit TextKit / Android StaticLayout
measurement hosts; natively_widgets text composition. This requires a versioned
optional measurement result/capability (old hosts must reject requests clearly,
ordinary text measurement unchanged), layout conformance/invariants and ABI tests.
Exact wire fields/version must be recorded in an ADR amendment before implementation;
this proposal authorizes no unrelated text attachments or transport redesign.

Public native line APIs exist; exact bidi/last-line fitting and trailing baselines
need a narrow native comparison before production. Minimal reproduction: long quote
with short body 'Yes', multiline body and RTL body with LTR timestamp. Current own-line
footer persists. Acceptance includes both fitting and wrapping final-line cases,
retained keys, native measurement and tight constraints on both platforms.
