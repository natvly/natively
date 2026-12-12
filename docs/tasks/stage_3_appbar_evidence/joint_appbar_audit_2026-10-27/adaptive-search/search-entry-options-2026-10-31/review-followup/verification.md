# Packaging and preservation verification — 2026-10-31

Proposal/evidence only. The only task-owned repository edits are the proposed
additive-entry section in ADR-0044, the parent evidence index marking the previous
recommendation historical, and this review-followup evidence directory.
No production source, accepted contract, index entry, commit or push was changed.
The repository already contains extensive uncommitted search work; unchanged Git
path/status alone is not a byte-content audit of every concurrent untracked file.

## Protected files

SHA-256 at task start and final check matched:

- `examples/counter/lib/icon_button.dart`: `80315122abf31347fb9486f10aa207b9b83ad618626fecf098b5b421a8382b39`
- `examples/counter/ios/Runner.xcodeproj/project.pbxproj`: `cd44e4a5524b9c12a4ee318c36577da3efa1efea2fb10227773ea8a2eabb5aa7`

No earlier snapshot was restored over either protected file. Final Git porcelain
path/status is identical to the retained initial status, and the staged index is
empty. Existing unrelated changes, recordings and failed evidence were preserved.

## Disposable setup restoration

The two scratch Android reference source files were restored byte-for-byte to
pre-probe copies, after checking that their current contents were our probe.
The final probe versions are retained under sources/android for reproduction.
Simulator ConnectHardwareKeyboard was originally absent and is absent again.
Android night mode was restored to yes and font scale remains 1.0. Android used
host Metal GPU acceleration, not software graphics. No physical device was used.

## Evidence scope

Fresh native results and explained driver/candidate failures are tabulated in
README.md. Independent native input/fitting does not establish Natively integration,
mandatory keyboard submission, standalone Android Back, VoiceOver/TalkBack or owner
visual acceptance. The iOS 27 onscreen-keyboard gap and iPad test finalization gap
remain explicitly unverified. Older-runtime execution is deferred; Live Dev is
excluded. No broader search or Phase 15 completion claim is made.

All retained files were checked for local-link targets, trailing whitespace, sizes
and types. The compact short movies are derivatives, not raw owner recordings.
Motion source paths in provenance/helper scripts are local-only reproduction inputs,
not repository build dependencies. No derived build directory or xcresult is included.
