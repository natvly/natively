# Integrated acknowledged-focus validation

7 November 2026. Production correction applied through the existing owners.
[Framework contract and tests](../interactive_keyboard_geometry_2026-11-07/ACKNOWLEDGED_FOCUS.md).
This is actual Natively application evidence, not the earlier independent UIKit
probe or withdrawn microtask candidate. The original Chat goal is still open.

## Later viewport integration

The focus correction remains unchanged. [Fresh viewport validation](VIEWPORT_ANCHORING_VALIDATION.md)
adds matched message anchoring and owner-held history reversal evidence. The earlier
focus/composer passes below do not by themselves establish idle message anchoring.
Later runs restore the approved title-placement probe foreground, rather than Counter.

## Fresh actual application checks

Only approved iOS 27 394B2939-328F-412D-9199-74C45E9164E6 and Android emulator-5554
were operated. No device was created/cloned or physical device used.
After validation, the iOS target was returned to the existing Counter application
and its settled screen was inspected. Android's original dark appearance was
restored. Normal Chat builds remain installed; no disposable test entry remains.

| Run | Result and scope |
| --- | --- |
| iOS newest | 20.016-second pass: native key q requests existing unfocus during its edit callback; hidden keyboard, real reopen tap and continued typing retain the complete multiline draft. |
| iOS older reader | 32.474-second pass of the same sequence with newest messages offscreen. |
| iOS integrated | 72.904-second pass: opening, full native interactive hide, reopening, attachment return, 1.6× text, actual older history, incoming/prepend/theme, history opening/hide/reopen. Reader anchor 251.3333333333336→251.33333333333337. |
| Android | Driver passes native q commit dismissal, reopen, multiline/continued typing, dark→light draft retention and native Back hide/reopen. Actual recording and captures inspected. |
| Normal app | Rebuilt lib/main.dart on both platforms, reinstalled and opened without the disposable entry. iOS open test passes in 3.806 seconds; both normal screen captures inspected. |

[Evidence ledger](evidence/remaining/acknowledged-focus/PROVENANCE.json) preserves
exact source snapshots, logs, originals' hashes, lossless compressed traces, derived
recordings and captures. Derived movies are explicitly trimmed/reencoded; historical
hashes are not replaced. The disposable entry only locates the retained editor and
calls its existing unfocus on a real native q key. It forwards the original
materialization result without changing consumer ordering or geometry. The native
observer is read-only test instrumentation, never production polling.

The [trace summary](evidence/remaining/acknowledged-focus/trace-summary.json) records
the exact sample filter. Newest has 6,306 settled visible samples, older 1,951 and
integrated 2,349. Every recorded keyboard-guide presentation→editor gap is 2 points;
editor→viewport gap is 2 within floating-point error. Each run retains one native
editor address. Counts include idle samples and do not measure frame rate/latency.
Recording motion frames were inspected in addition to trace calculations. Native
model endpoints still precede visible keyboard movement; presentation layers now
move together. The intentional real reopen tap can move the selection; complete
draft retention does not claim the cursor ignores a user's tap.

The original 58-point trace was end-following. The separate real +49-point reader
jump/duplicate date defect was fixed in LazyViewport. Fresh integrated results
confirm the prior correction; [READER_POSITION.md](READER_POSITION.md) preserves
both findings rather than erasing the initial report.

## Before/after and retained design

Before: [historical integrated findings](../interactive_keyboard_geometry_2026-11-07/INTEGRATED_FINDINGS.md)
show the editor at its endpoint while the visible guide was moving. After:
[newest motion](evidence/remaining/acknowledged-focus/newest-motion.png),
[older motion](evidence/remaining/acknowledged-focus/older-motion.png),
[integrated recording](evidence/remaining/acknowledged-focus/integrated-recording.mp4).
[Android recording](evidence/remaining/acknowledged-focus/android-recording.mp4)
shows the native edit/dismiss/reopen sequence in both themes.

Normal [iOS dark](evidence/remaining/acknowledged-focus/normal-ios-dark.png),
[iOS light](evidence/remaining/acknowledged-focus/normal-ios-light.png) and
[Android light](evidence/remaining/acknowledged-focus/normal-android-light-settled.png)
retain compact composer, inside sticker, circular microphone/send, plain plus/camera,
wallpaper variants, tails and inline timestamps/ticks. Fresh inspected [light before/reference/after crops](evidence/remaining/acknowledged-focus/composer-comparison.png)
and [dark reference/after crops](evidence/remaining/acknowledged-focus/composer-comparison-dark.png)
use equivalent logical scale. Input paint is approximately 30 points on iOS /29
on Android, microphone 32, targets 48; these reuse the native sizing measurements,
not new pixel-derived geometry assertions. Native camera/plus glyph strokes still
differ between Material and SF Symbols; the common licensed sticker is unchanged.
Earlier measured paint/interaction sizes remain in
[native sizing validation](../native_control_sizing_2026-11-07/VALIDATION.md).
No normal UI debugging controls were added. Current owner/concurrent call-icon
configuration was left untouched by the focus implementation.

## Reused evidence and limitations

Title integration: 73.089-second light/dark/1.6×/RTL/body-narrow run and 17.457-second
native interactive Back cancellation run; [title evidence](../app_bar_title_placement_2026-11-07/evidence/integrated-title/PROVENANCE.json).
Prior Android/iOS narrow 280-unit body captures, boundary targets, selection,
rapid-send, suffix clearing, lazy history, asset packaging and native sizing checks
are reused only within their recorded scope. A 280-unit body does not prove a
280-unit native navigation bar. Current runtime evidence is iOS 27/approved Android,
not all deployment versions.

The owner-performed held reversals at newest and older-history positions are now inspected and pass
within their recorded scope: retained draft/selection/native editor, focus through
cancellation and exact 2-point presentation gaps.
[Manual application acceptance](MANUAL_KEYBOARD_ACCEPTANCE.md) preserves the new
recordings and traces. The history gesture intentionally scrolls the list; unchanged
reader anchors are established by separate incoming/prepend checks. Earlier
straight-drag automation and independent UIKit partial releases are not relabeled
as cancellation evidence. No marked-text samples occurred in these Latin-input traces;
real composing IME and VoiceOver/TalkBack acceptance are not claimed. Android UI
captures do not expose a stable native address. Count/history remains a separate
explicit design limitation in FRAMEWORK_GAPS.md.

Excluded failures are retained: first iOS attempt lacked the visible software
keyboard and never reached q; an earlier Android binary snapshot requested a bold
Material font face and failed before Chat opened. The current source already had
the platform-specific weight correction; rebuilding passed without editing that
concurrent call configuration. Neither failed run counts as acceptance.
