# Trailing text reproduction

Run the [shared native comparisons](../app_bar_supplementary_content_2026-11-07/REPRODUCTION.md).
The same UIKit/Android executable writes the 24 native paragraph cases.
Retained output is in evidence/native-contracts/{ios,android}. Ordinary Text and
read-only text-view paint are compared independently; these probes do not establish
integrated TextWithTrailing acceptance.

```sh
swift docs/tasks/trailing_text_layout_2026-11-07/probes/PaintComparison.swift docs/tasks/trailing_text_layout_2026-11-07/evidence/native-contracts/ios/paint /tmp/trailing-text-comparison.png
```

The original Android TextProbeTest.java.txt is also retained in probes/android/.
