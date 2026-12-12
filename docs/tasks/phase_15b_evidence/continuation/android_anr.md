# Android responsiveness follow-up — 2026-10-09

**Unresolved; no production correction or acceptance pass claimed.** The owner
reported that the public Scaffold flow works, but subsequently displays
“Counter isn't responding”. This is distinct from the remaining sheet geometry
checkpoint. Target remains the owner-selected Pixel 10 Pro / API 37,
`emulator-5554`; installed shared `lib/scaffold_demo.dart`, debug build.

## Direct evidence

- [Android ANR report and main-thread stack](android-anr-report.txt): PID 2160,
  22:49:10.442+0100, foreground, **15,083 ms FocusEvent delivery timeout**.
  CPU pressure `some avg10=86.29`; main lifetime scheduler accounting records
  9.78 seconds executing and 25.92 seconds runnable waiting. The native PC is
  `[anon:dart-code]`, state `R`; the Java `nativePollOnce` frame alone does not
  establish that Dart was idle, nor identify a Natively function or deadlock.
- [Normal launch excerpts](android-anr-normal-launch-excerpts.txt), without
  instrumentation or recording: **28,765 ms**;
  Android recorded a subsequent **13,532 ms** focus/touch-mode delivery delay.
  A separate [cold launch](natively-anr-cold-launch.txt) took **36,067 ms**.
- [40-second scheduler capture](natively-anr-cold-launch.pftrace), processed with
  official Perfetto trace processor v58.2:
  [thread CPU totals](natively-anr-cold-top-threads.csv),
  [main-thread states](natively-anr-cold-main-states.csv). App PID 4640 main
  executes 7.125 seconds and waits runnable 13.002 seconds (`R` + `R+`).
  System UI main waits runnable 11.315 seconds; system_server main waits
  21.052 seconds. Emulator graphics-composer binder thread executes 30.564
  seconds. These totals describe the captured interval, not exclusive timing
  attribution for the earlier ANR. The trace ends shortly before Activity
  creation completes, so it does not cover the later focus delivery timeout.
  [Trace error/loss check](android-anr-trace-stats.csv) returned no nonzero error,
  lost-event or overrun counters for the queried categories.
- [System excerpts](android-anr-system-excerpts.txt) show repeated UWB HAL
  aborts trying to open absent `/dev/uwb0`, system-wide missed frames and slow
  system/binder operations during launch. UWB crashes are a verified emulator
  fault; their causal contribution to the ANR is not isolated.

Android's [ANR diagnosis guidance](https://developer.android.com/topic/performance/anrs/diagnose-and-fix-anrs)
recognizes both app main-thread work and system scheduling problems as possible
causes. Current evidence establishes substantial system contention. It does not
prove an emulator-only cause or justify changing Scaffold/native interaction
ownership. No broad acceptance programme, dependency upgrade, ABI change,
threading change or new scheduler was attempted.

## Ownership and stopping condition

Existing abstractions inspected: `RuntimeAdapter` / `RuntimeSession`, existing
Android host UI-thread/event dispatcher contract and the public demo runner.
Reason a new abstraction is necessary: **none established**.

Dart owns application/framework work; Natively defers/coalesces commits through
the existing runtime adapter; Android owns the UI Looper, focus delivery and
system scheduling. Current evidence does not establish that these existing
owners are insufficient. A responsiveness fix must identify a specific blocking
operation or reproduce recovery from a verified emulator fault before claiming
resolution. Preserve the existing navigation and native interaction contracts.

A data-preserving guest restart of the second emulator was requested through adb
to check recovery. It reconnected, but the bounded check still found boot
animation running and `sys.boot_completed` empty. Counter was not running.
[Post-restart excerpts](android-anr-post-reboot-excerpts.txt) reproduce the UWB
service abort before launching Counter, independently establishing an emulator
fault. Restart did **not** establish recovery or an ANR fix. No AVD wipe,
snapshot deletion, GPU/SDK/dependency change or host-emulator termination was
performed. The emulator remains open. A stable emulator and focused public-demo
recheck are still required; no full keyboard/sheet pass is inferred.

## Subsequent bounded API 36 follow-up — 2026-10-09

The later [responsiveness and sheet record](android_final/README.md) preserves
these historical findings. At its initial check API 37 reported boot complete,
but repeated UWB HAL aborts continued without Counter and system load remained
high. It was not selected for acceptance. A subsequent device inventory contained
only API 36; the follow-up did not terminate API 37 or modify its configuration.
The earlier statement that API 37 remained open describes the earlier snapshot.

Existing Pixel 9 Pro / API 36 was verified as `emulator-5556`, boot complete,
1280×2856 at DPR 3, with unchanged hardware-keyboard IME setting 0. The real
shared Dart Scaffold demo was launched through the Natively CLI. Before
instrumentation, ordinary controls, real keyboard focus/typing, scrolling away
and returning, and keyboard hide were responsive. Captured normal-interaction
logs contain no ANR or fatal exception. No ANR appeared in the three subsequent
selected sheet runs either. No freeze occurred to warrant a new freeze trace.

This is **non-reproduction on a responsive target**, not a diagnosed or permanent
ANR fix. No responsible blocking operation or exclusive emulator/framework cause
was established; no responsiveness production correction was made. Sheet
acceptance remains independently blocked by measured visible-slot placement and
post-hide layout failures. Do not reinterpret these failures as ANR evidence or
claim a passing overall sheet test from its retained editing/return assertions.
