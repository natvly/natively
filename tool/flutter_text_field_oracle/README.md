# Flutter TextField geometry oracle

This tool records the focused Phase 13 `TextField` geometry baseline from
Flutter 3.47.2 / Dart 3.13.2. It uses Flutter widget tests so the output is
deterministic and independent of Natively's measurement implementation.

Run it with an exact Flutter 3.47.2 checkout:

```sh
dart run tool/flutter_text_field_oracle/generate.dart \
  /path/to/flutter-3.47.2/bin/flutter
```

The generator refuses any other Flutter/Dart version and writes
`fixtures/text_field_geometry.json` only after the oracle test succeeds.
The fixture records default single-line geometry, explicit padding, a larger
font and hint, a long focused single-line editor, and multiline content.
It also records the layout and RTL mirroring of all four widget-valued
decoration slots, plus the empty, short-content, and overflowing geometry of a
fixed three-line field.

The multiline completion matrix additionally records minimums 1, 3, and 5 with
maximum 5 for content lengths 1, 2, 3, 4, 5, and 7 lines, plus minimum 1 with an
unbounded maximum. These undecorated cases isolate line sizing from Material's
minimum touch-target height. Native typography remains platform-specific.

Outlined multiline cases additionally cover fixed five-line and growing one-
and two-line minimums, with one, five, and seven content lines and default,
zero, and 12px explicit padding. Compare the editable rectangle, not glyph
ink, to distinguish reserved line space from decoration padding.

Empty outlined/filled one-line and five-line cases also record the hint rectangle.
Each uses a distinct key so a previous case's internal editing state cannot carry
into the hint-position comparison.
