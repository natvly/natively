# Android extraction prerequisite validation

Reused completed original-graph validation, preserved independently from the menu graph.
The six-private-helper prerequisite patch is unchanged (SHA256
`965e25b94240bdb7a42cc1b6d197ff5335c9b9ae9683799d99b2217bf3a0b56e`).
Source snapshot `bdb208de29c6d4c7f14e64c92583b858e4fc846eaa0a24761723ffb625260c8b`
is HEAD f98b218 plus that extraction only. Native tests: 130 pass; offline APK build:
pass. `applyDecodedMutations`: 11,245 DEX instruction units, 87 registers, classes4.dex.
These measurements belong to the original dependency graph, not the later menu APK.

Retained [commands](commands.md), [test result](test-results.json),
[DEX metrics](dex-metrics.json), [artifact/source provenance](dex-provenance.json),
[graph comparison](graph-comparison.json) and [retrieval manifest](combined-retrieval-manifest.json)
identify the exact inputs and outputs. Earlier failures remain in the historical
candidate-preparation evidence. The original external completion report is retained
verbatim as `original-completion-report.md.txt`; its external-area paths describe
historical provenance, not repository-relative reproduction locations.
