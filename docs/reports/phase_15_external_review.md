# Natively Phase 15 Review

> **Status: advisory.** External review written by Claude on 2026-10-20. It is
> input for the owner, not an approved specification. It does not override
> AGENTS.md, task specifications or ADRs, and no architecture change follows
> from it without an ADR.

## Scope

This review covers part of Phase 15, not its code. The source was Claude Code's status summary of `phase/15-theme-adaptive-design`, plus a snapshot of uncommitted changes: the `.gitignore` change, one Phase 15E Android evidence log, the counter README and the AppBar task record (`stage_2_native_app_bar_api_preimplementation.md`). The branch's 23 unpushed commits were not available, so none of the Phase 15 source was read. It builds on an earlier review of `main` as of October 9.

## What Phase 15 changes in the earlier review

Phase 15 moves Natively from a correct core toward something you can build a real screen with. Theming, Scaffold, the floating action button, AppBar, IconButton and Icon close part of the breadth gap flagged on October 9. The AppBar work is validated with a notes-app flow (`app_bar_example.dart`), which is effectively the reference-app approach recommended earlier. Pixel 10 runs and passing Android API 37/36 acceptance also partly answer the concern that Android was less verified than iOS.

Still open from the earlier review:

- General tap and gesture handling (no `GestureDetector`). This means native-backed recognition (UIKit recognizers, Android listeners) delivering semantic events to Dart, not a Flutter-style gesture arena.
- Toggles and sliders (`Switch`, `Slider`, `Checkbox`)
- Layout-affecting animation, deferred by ADR-0007
- A semantics path for composed UI
- Very large native host files (`NativelyIosHost.swift` about 7,750 lines, the Android host about 4,400)

## New findings from this snapshot

### 1. All of Phase 15 lives on one machine

The branch is 23 commits ahead of `main` with no upstream. A disk failure or a bad `git` command would lose weeks of work. Push it as-is, even before it is ready to merge.

### 2. Evidence kept in `/tmp` is already being lost

The October 20 AppBar entry says the original edge-swipe failure logs no longer exist, so the cause cannot be proven. For a project that treats evidence as the standard of acceptance, that is a real gap. Store logs, `.xcresult` bundles and recordings durably: small logs in the repo, the rest as CI artifacts or in a dedicated evidence store.

### 3. The AppBar task record has become a log, not a spec

The record is 1,248 lines. Its first line still says BLOCKED, while later sections show the blocker was resolved. Agents, and you in three months, will trust the header. Keep a short, always-current status block at the top (state, what is accepted, what is left) and move the dated history to a separate file.

### 4. Navigation readiness is accumulating corrections

One AppBar needed changes to preparation ordering, generation minting on re-appearance, the pre-push chrome handoff, and rollback observation built on undocumented iOS 27 timing. Each fix looks sound alone. But `NATIVELY_CONTEXT.md` warns that when one mechanism exists mainly to compensate for another, the earlier abstraction should be questioned. The generation and readiness machinery around navigation preparation deserves that step-back review before Phase 16 builds platform-specific UI on top of it.

## Suggested order

- [ ] Push `phase/15-theme-adaptive-design`.
- [ ] Rewrite the AppBar record's header to match reality, run AppBar acceptance on iOS and Android, and record owner visual acceptance.
- [ ] Commit the `.gitignore` change. Discard the emulator log growth, which is shutdown noise and QEMU hang warnings, not evidence.
- [ ] Before Phase 16, run a short architecture review of navigation preparation and readiness.
- [ ] Decide whether general gesture handling or framework error content comes next. Gestures are the stronger case, since most custom UI cannot be built without them.
