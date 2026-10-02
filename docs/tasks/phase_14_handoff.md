# Phase 14 handoff: protect navigation roots from application mounting

## Status

Project-owner verification on 26 September 2026: the root-mount ownership patch
is applied in the current worktree. The iOS navigation suite passed 10 tests with
zero failures, and the targeted Android host/navigation regression command
reported `BUILD SUCCESSFUL`. These are owner-reported targeted results, not
Phase 14 completion. Preserve the applied patch; do not apply it again.

The preparation record below is historical and is superseded by that verification.

Patch prepared from `natively-phase14-source(2).zip` on 26 September 2026.
No test suite, build, compiler, formatter, simulator or emulator was run during
patch preparation. Runtime and compilation verification are pending with the
project owner. Only source inspection and Git patch/whitespace checks were used.

## Change

The iOS and Android `mountContentRoot` methods checked ordinary logical parentage
but did not consult the registered page adapters' root reservations. Presentation
containers live outside that logical parent map. A direct root-mount request could
therefore detach an active page from its native presentation owner, or claim a
staged/detached exit before navigation had released it. The previous application
root could also be detached in the process.

Both hosts now reject the request using the existing invalid-parent error (-9)
before changing the mounted-root record or either native hierarchy. They query
`ownedRoots` on the existing registered page adapters; there is no new registry,
callback, renderer, dependency, ABI version or public Dart API.

The ordinary valid mount path is unchanged. A released, still-registered node can
be mounted once the existing adapter removes its reservation. This fix does not
change when navigation acknowledges or releases content.

## Files changed

- `native/ios/Sources/NativelyIos/NativelyIosHost.swift`
- `native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt`
- `native/ios/Tests/NativelyIosTests/NavigationPageTests.swift`
- `example/counter/android/app/src/test/kotlin/com/natively/android/NativelyPageNavigationTest.kt`
- `docs/tasks/phase_14_navigation.md`

The production change is 12 added lines across the two hosts. Regression checks
extend the existing production lifecycle tests, rather than adding a disposable
probe. Existing test method counts are unchanged; the assertions within them are
expanded. The task document explicitly records verification as pending.

## Regression assertions added

The existing fixtures now try to mount reserved roots while staged, attached,
committed/covered, and exiting before acknowledgement. Rejection must leave the
page's native parent and original application content untouched and must emit no
navigation events. Android also checks that `mountedContentRoot` stays unchanged.
UIKit's failed-push rollback case and Android's cancelled-back case retain their
reservations. Android's cancelled-back assertions preserve editor text, selection
and focus after a rejected root mount.

After acknowledged release, a positive control mounts the released node normally.
The Android fixture then deletes that mounted node through its existing ABI path.
No previous rollback, back-guard or whole-batch rejection assertion was removed.

## Apply on the project owner's Mac

Save the patch in `~/Projects`, then:

```bash
cd "$HOME/Projects/natively (antigravity)"
git apply --check "$HOME/Projects/natively-phase14-root-mount-ownership.patch"
git apply "$HOME/Projects/natively-phase14-root-mount-ownership.patch"
```

If the check fails, do not force the patch or overwrite the worktree. The patch
was based on the uploaded snapshot, so a failure may mean newer local edits need
to be reconciled.

## Run these tests locally

From the repository root, using the simulator UUID from the owner's successful
run (boot that simulator first if necessary):

```bash
IOS_SIMULATOR_ID="BE4D4887-638A-4E77-953C-390C16B6131A"   tool/test_ios_navigation.sh
```

Android production host/navigation regressions:

```bash
example/counter/android/gradlew -p example/counter/android testDebugUnitTest   --tests com.natively.android.NativelyAndroidHostTest   --tests com.natively.android.NativelyPageNavigationTest   --tests com.natively.android.NativelyRouteFragmentTest   --tests com.natively.android.NativelyNavigationTransactionTest
```

Record the exact results; no passing count is claimed for this patch yet.

## Resume note for Astra

Read the current repository instructions and Phase 14 task specification first.
While your usage was unavailable, a focused host-ownership patch was prepared:
`mountContentRoot` now rejects any root still reserved by a registered page
adapter on both iOS and Android. It reuses `ownedRoots` and the existing -9 error;
no architecture/ABI/public API or gesture ownership changed. Existing UIKit and
Android lifecycle tests contain new reservation/release assertions. The patch
preparer ran no tests or builds. Use the project owner's subsequent test output
as the verification record. Resume the unfinished Phase 14 work from the current
worktree rather than repeating the completed native capability probes.

## Boundaries

This is a protection for the existing explicit application-root mount entry point,
not completion of Navigator/runtime activation, UIKit interactive acceptance,
modal/sheet integration, complete reset/hot restart, or performance qualification.
No public capability or phase status is promoted. No accepted ADR change is needed:
this enforces the existing route-owner and release-before-reuse boundary.

Flutter API verified: no Flutter-like public API touched. The repository's pinned
Flutter/Dart baseline and existing compatibility deviations are unchanged.

## Snapshot identity

Original archive SHA-256: `6629279d0d36949d1d7f3626b5c6ba998c09c11a3c73dd6d3f34e811ccecca74`

The following hashes identify the exact source bytes used for the patch. They do
not imply compilation or runtime verification.

| File | Before SHA-256 | After SHA-256 |
| --- | --- | --- |
| `native/ios/Sources/NativelyIos/NativelyIosHost.swift` | `93350ef4194b8bb23986e2763acf3f3c1f3ec02777ee11a199ddc684e3b1bcd1` | `6c2a18509768bee484355a8b71e3eb180da0dedb7fc82a829620699b4bc18732` |
| `native/android/src/main/kotlin/com/natively/android/NativelyAndroidHost.kt` | `736ef3ef65d50a73cdc62e1e39db2c9032d58ee993647e37e0839aeddf1724d6` | `cf4f5ad23e934480d17a457889b9b90d31e19100b24f0995828e0e6403c95ee7` |
| `native/ios/Tests/NativelyIosTests/NavigationPageTests.swift` | `bfb31f44d2aaadd1f06c6a3c1a9718893e22e552a2904d3e0a063ad7c0389649` | `6ee55a21c858dc7eb0f7459ca2b7eb4d150c70b7493cece553c04661cb95fbd0` |
| `example/counter/android/app/src/test/kotlin/com/natively/android/NativelyPageNavigationTest.kt` | `ffb22989a2177846b8786b6c90386b447c9e96de43ec2859d01e64f6019badd6` | `17741deeaebc5d8a50bc9143dad1fc4538e2db62f40ffdf4059bf9197cead277` |
| `docs/tasks/phase_14_navigation.md` | `37a286232ffaa4678298255101512326cf27e3e382b5effe59a98192a6f15bf6` | `1e3965d4e5103f8b28ba17507c6cd9914601f0cb6051570defbd5b816d3ffb25` |
