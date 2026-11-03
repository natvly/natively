# Compact verification evidence

These artifacts verify the tooling migration; they are not new AppBar acceptance.
Reproduce using the commands in [the tooling README](../README.md).
[The workflow audit](../verification.md) records scope and missing historical inputs.
[manifest.json](manifest.json) records exact retained-artifact/source hashes, oracle
candidate inventories and the original-source audit. Temporary paths are provenance,
not durable reproduction dependencies for offline synthetic tests.

| Retained excerpt | Meaning |
|---|---|
| self-final.log | 21 archived/native/offline checks |
| analysis-final.log | 21 independent media/XML/timing/timeline checks |
| verification-final.log | 8 capture isolation, deadline, cleanup and original build-input checks |
| protocol-final.log | 14 SDK parsing/cleanup/recorder/packaging/navigation checks; injected cleanup exit9 is expected |
| native-paths.log | 12 fake-native command/association/export/collection/failure checks; no physical device |
| recipe-test.log | Four remedy/paired-playback/hold/contact checks |
| contrast-before.log / contrast-test.log | Same regression rejects the prior device-RGB conversion, then passes six archived regions/seven pairs |
| media-final.log | Eight retained-sampling/extraction/sheet checks |
| android-selection.log / android-support.log | 12 existing selection/report-count tests; six wrapper readiness/report/timeout checks |
| oracle-comparison.log | Final generated candidates match 40+6 Flex /34+1 Stack independent cases |
| flex-final.log / stack-final.log | Both pinned generators succeeded in temporary directories |
| analyze-final.log / packaging.log | Analyzer, Swift/shell checks, provenance/link/command scan and protected-file checks |
| simulator.log / simulator-native.log / native-input.log / appearance-test.log | Actual iOS26.4 recording, native tap/text, marker/theme capture, collection and appearance restoration |
| android37-own.log / android-input.log / android-record.json | Actual API37 native input/capture and owned-process cleanup |
| console.log / console-events.log | Authenticated emulator-console gesture acknowledgements; no full TalkBack claim |
| api24-recorder-failure.log / api24-result.json | Actual native encoder failure is rejected and retained in result |
| staged-*.log | Fresh exported-index offline regressions, analysis, formatting and Swift/shell syntax checks; [exact commands/results](../commit-validation.md) |

Inspected native input captures: [iOS](native-input.png), [Android](android-input.png).
Count1 and typed “migration” are visible on iOS; the Android Settings query “display”
and its results/keyboard are visible. These are tooling fixtures, not framework UI.

[Rebuilt retained composition comparison](composition-sheet.png) uses unchanged
historical captures/recipe and continuous4fps extraction of the original short
transition recording. All three extracted transition images equal their archived
frames. Crop/order/labels and visible expanded→fade→compact comparison survive
native resampling; no pixel-parity claim is made for the assembled canvas itself.
The composition commit's successful independent Swift reproduction is reused.
Raw movies, SDK clones, Xcode build trees and full results remain outside Git.

Verify the retained snapshot from a clean checkout's repository root:

```sh
shasum -a 256 -c tool/evidence/verification/checksums.sha256
```

When packaging alongside preserved working edits, export the index instead of
checking those different working bytes (replace the output directory):

```sh
snapshot_dir="$(mktemp -d /tmp/natively-tooling-index.XXXXXX)"
git write-tree > "$snapshot_dir/tree.txt"
git archive --format=tar --output="$snapshot_dir/snapshot.tar" "$(cat "$snapshot_dir/tree.txt")"
tar -xf "$snapshot_dir/snapshot.tar" -C "$snapshot_dir"
(cd "$snapshot_dir" && shasum -a 256 -c tool/evidence/verification/checksums.sha256)
```

`manifest.json` preserves the earlier original-source/oracle/native provenance and
adds packaging annotations. Log normalization removes trailing whitespace only;
the two earlier log digests affected are preserved there. All referenced compact
logs are explicitly included even where the repository ignores `*.log`.

The checksum list covers retained artifacts, tooling sources and `manifest.json`;
it excludes itself. Native raw recordings and oracle candidate directories are
represented by provenance hashes in the JSON manifest, not required by this local
snapshot check. `android-support.log` additionally covers generated-Android report
counts, readiness markers/failures and the actual 120-second timeout/owned-process
termination using fake ADB; no emulator is operated by that test.
