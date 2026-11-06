# Approved iOS17.2 environment attempt — 5 November 2026

**Blocked on runtime availability. P1 unresolved; NOT COMMIT-READY.**

The owner explicitly replied **“Approve iOS17.2 runtime and one simulator”** to
this chat's bounded request. That allowed an official17.2 runtime download/install,
one iPhone15 simulator and this isolated comparison with installed Xcode27.1.
The approved request explicitly said to stop if the runtime was unavailable or
incompatible; it excluded another Xcode installation and physical devices.

Fresh selected toolchain: `/Applications/Xcode.app/Contents/Developer`,
Xcode27.1/27A9275; host macOS27.0.1/26A434. Local `xcodebuild -help` documents
`-downloadPlatform` with `-buildVersion`. The actual authorized command was:

```sh
xcodebuild -downloadPlatform iOS -buildVersion 17.2 \
  -exportPath /Users/binemmanuel/.codex/tmp/natively-menu-ios172-provision-20261105/download
```

It returned **exit70**, with the exact [output](download.log.txt):

```text
Finding content...
iOS 17.2 is not available for download.
```

[Machine-readable result](result.json) records the command, approval, exit status,
log timestamp, retained preparation hashes, toolchain and before/after inventory
comparison. No runtime image was downloaded/imported. No simulator was created,
cloned, booted or operated. The same27 simulator IDs and the same installed runtime
IDs remain. No newer-runtime substitute, physical operation, alternate downloader,
additional Xcode or repeated candidate probe was used.

This is a concrete **availability failure through the installed Xcode download
tool**, not a demonstrated binary incompatibility, a claim that17.2 is unavailable
everywhere, or a native-menu test failure. There is no older-runtime result for
root icons/check state, callback authority, disabled AX/input, lifecycle, anchors
or submenus. All such rows in the [prepared matrix](../README.md) remain unverified.
Earlier26.4 failures and generic SDK27.1 compile success remain supplemental only.
No new screenshot, recording or UI assertion was produced.

The exact remaining prerequisite is an actual16–17.3 runtime that can run under
an authorized compatible toolchain/environment. No further environment permission
is inferred from this approval. No additional access is requested in this report;
any different runtime/toolchain/device provisioning requires its own explicit
owner decision. The reusable eager-root fixture and matched automatic reference
are ready for that environment; production integration is still a separate gate.

Fresh independent checks: fixture manifest/compiled-source verification, accepted
P2/P3 verifier, shell/Ruby syntax and whitespace checks. No source change warrants
another Dart/Android/native build or repetition of five completed overlap checks.
[Preservation inventory](preservation.json) accounts for all pre-existing files,
including the concurrent Android host extraction. Only this task's preparation
README and manifest are deliberately revised; their original bytes/hashes are
retained externally. Production, Counter, sample, Xcode project and concurrent
MenuItemButton work remain untouched. F1 stays rejected, F2 unapproved, N1 pending,
VoiceOver deferred and Phase15 open.
