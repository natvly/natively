# Original Chat and navigation acceptance

Updated 18 November 2026. This checklist governs current status for the original
Chat reference and the related native navigation interactions. [Original report](REPORT.md),
[framework work](FRAMEWORK_WORK.md), the [regression continuation](CONTINUATION_VALIDATION.md)
and their linked recordings preserve the corresponding procedures and historical evidence.
The original goal stays open.

## Current checklist

| Requirement | Status and evidence |
| --- | --- |
| Composer stays above the keyboard after returning to Chat | **Corrected and observed on all four Back paths on iPhone 14 Pro Max.** The settled composer was hittable at y535 with the keyboard at y629 after toolbar Back and after a completed edge swipe from either Stickers or Attachments. The next real keystroke inserted at the retained caret in each path. The baseline from Stickers left it at y848 and unreachable. See the device runs and their automation limits below. |
| Clipboard C ABI, both approved iOS runtimes | **Passed fresh.** The existing testClipboardCAbiFunctions passed on 26.4 in the package runner after the owner tapped Allow. On 27.0 the app-less runner skipped after UIKit denied the read. The identical source passed in a foreground application-hosted XCTest run using the actual Natively Swift package and the normal pasteboard path. No prompt appeared in that app-hosted run. The source, skip condition and assertions were unchanged. |
| Draft, selection, focus, editor identity and native composition | **Verified for the recorded paths.** Reuse iOS genuine Chinese marked text and owner-held interaction evidence. Fresh Android Gboard Japanese 12-key input produced a marked span at 0, selection at 3, and cleared the span when committed while Gboard remained on the same Chat editor. Broader physical-device interaction remains open below. [Focus and identity](ACKNOWLEDGED_FOCUS_VALIDATION.md) · [Prior application results](CONTINUATION_VALIDATION.md) |
| Keyboard drag, reversal and cancellation at newest and while reading older messages | **Fresh physical full drag and reopen.** On the iPhone 14 Pro Max, the composer moved from y535 to y848 on full release, then returned to y535 with the same draft after reopening. Reuse owner-held iOS 27 captures with exact two-point gaps and retained editor, draft, focus and selection, plus the matched replay eliminating the 313-point idle shift. Fresh Android same-pointer reversal kept the native keyboard dismissed and the same editor. See the device and owner recording sections for the physical reversal scope. [Newest and history recordings](MANUAL_KEYBOARD_ACCEPTANCE.md) · [Matched motion trace](VIEWPORT_ANCHORING_VALIDATION.md) |
| Oldest boundary with keyboard open | **Fresh physical pull and release.** At the actual oldest row, UIKit kept a negative offset during resize while tracking, and the first row returned to y159 on dismissal. The draft remained. Reuse three inspected owner-held cycles and 164 paired restorations with focus, selection and draft retained. This is a separate interaction from the intermittent Chats-list scrollbar snap. [Exact before/after and gesture](OLDEST_BOUNDARY_SNAP.md) |
| Long-history reader anchoring | **Two reader defects corrected and verified in the running apps.** The enlarged-text reader held its position through prepend and incoming on both the physical iPhone and Android. Reuse the earlier 251.33-point iOS and 280-unit Android prepend/incoming/theme evidence at its recorded positions. The earlier 58-point capture was at the end. The archived +49-point jump and duplicate date were separate, previously corrected defects. [Reader recordings](READER_POSITION.md) |
| Newest-message visibility through keyboard and composer changes | **Android history-dependent loss corrected.** Matched normal-app runs and the native regression identify the Android prepared-range rounding defect. The fixed API 37 run retained the whole bubble with a 13.95 dp gap through focus, composer wrapping, both route returns, dismissal and reopening. On iOS 26.4, all four Back paths passed on a repeated run, with a 14-point gap before Send. A preceding run visibly left the software keyboard closed after Back. Intermittent iOS keyboard restoration remains open. [Focused evidence](CONTINUATION_VALIDATION.md#newest-message-viewport-follow-up--18-november-2026) |
| Rapid Back, revealed-page first tap, cancellation and routed push | **Physical successive Back, first menu tap, cancellation and post-sheet pushes observed.** The Counter driver passed successive Back and the first menu tap. The owner's ordinary-use export contains two acknowledged sheet dismissals followed by successful same-root pushes. In Chat, reversing the native Attachments edge gesture kept the route and the later Back returned to the same draft and insertion point. The exact first tap UIKit delivers before Dart acknowledgement remains open on hardware. Native and Dart fixtures cover this ordering. [Native ownership and accepted addendum](../../adr/0023-native-navigation-and-routing.md#addendum-the-page-a-native-transition-reveals--2026-11-17) · [Prior coverage](CONTINUATION_VALIDATION.md) |
| Visible older-iOS Back arrow, decorative count, touch and history | **Corrected and verified on iPhone XS, iOS 18.7.11.** At the phone's extra-small text setting, the baseline Chat chevron measured 27 × 46 physical pixels. Corrected Chat and ordinary UIKit both measured 32 × 56 in the matched run. Both hit targets were 44 × 44 points. The corrected count-side tap popped Chat, long press exposed `Local chat lab`, and an edge reversal cancelled Back. Reuse the iOS 27 evidence covering other counts, retained updates, arrow-only, clearing, RTL and enlarged text. [Matched reference and exact evidence](BACK_INDICATOR_VALIDATION.md) |
| Spoken accessibility | **VoiceOver and TalkBack verified in the prior Chat build.** VoiceOver on the iPhone 14 Pro Max and iOS 27 simulator announced Back, the contact and status, the focused editor with its draft and insertion point, call and chat options, Attachments, Stickers, Camera, Voice message, Send message and two menu actions. TalkBack on Android API 37 announced Navigate up, the contact and status, the editor, Attachments, Stickers, Camera, Voice message, Send message, call and chat options, the three menu commands, and native dismissal. Fresh spoken verification with the inherited toolbar icons remains open. [Existing tree evidence](TEXT_AND_MENU_ACCEPTANCE.md#remaining-concrete-acceptance-limits) |
| Older menu fallback and runtime fitting | **Older runtime checks open.** The approved flat native action-sheet fallback is implemented and covered by fixtures. On subtree capability 2, the Chat fixture uses an ordinary native phone trigger with the same menu and actions. An approved existing iOS 16–17.3 target is needed to verify native presentation, action/cancellation, menu updates/retirement, labels, fitting, appearance and RTL. [Native menu](../native_menu_capability_query_2026-11-08/README.md) · [Composed icon compatibility](COMPOSED_ICON_INHERITANCE_PROPOSAL.md#older-host-compatibility) |
| Reusable terminal inline content | **Proposal only.** Chat uses its existing private terminal footer layout. Reusable inline composition needs native placement and accessibility acceptance before public admission. [Native probes and Flutter API audit](INLINE_WIDGET_COMPOSITION_PROPOSAL.md) |
| Intermittent Chats-list scrollbar snap | **Persistent recording and export verified on the iPhone.** Earlier physical logs captured two snaps after prepared-range writes with tracking true and dragging false. The later 5,722-update log and the fresh ordinary-use capture did not show that signature. The underlying intermittent symptom remains open. A recurrence is unnecessary to accept recorder delivery. [Offset setter evidence](CONTINUATION_VALIDATION.md#preserved-behavior-and-evidence-limits) |
| Full reference surface and integration | **Implemented and verified at the linked boundaries.** Reuse standalone app, licensed artwork, light/dark wallpaper, native composer targets and insets, app-bar title beside Back, narrow 320/280-point native bar with 1.6× RTL fitting and full AX labels, current call configuration, tail geometry, natural wrapping and inline time/delivery, lazy chronological history with end following and duplicate-date protection. Reuse normal/multiline/send/call/menu, light/dark and narrow actual-app captures. Final older-runtime, spoken and physical acceptance remain in their own rows. [Reference and rationale](REPORT.md) · [Text, menu, 280-point and example evidence](TEXT_AND_MENU_ACCEPTANCE.md) · [Layout/interaction requirements](FRAMEWORK_GAPS.md) |
| Pinned Text/Text.rich baseline and N1 | **Audit complete.** The approved paragraph slice remains implemented. Locale, remaining typography/strut/height, attributed-style and accessibility work are classified in the audit. Selection and arbitrary Paint/WidgetSpan have separate admission requirements. N1 remains pending and unimplemented. These classifications convey the audited scope. [Audit and baseline](../native_text_line_limits_2026-11-08/TEXT_API_AUDIT.md) · [Framework decision](FRAMEWORK_WORK.md) |

## Fresh acceptance evidence

Source base 9f350b51281cc9c653cc0cdccbe5786542a6c394 with the corrected local
working tree. The scratch builds use the source directly and leave the
examples and Xcode projects in the repository intact. Evidence extracts are
in `/tmp/natively-acceptance.YVgZbT/` and `/tmp/natively-chat-return.1YGkFF/`.

| Device, runtime and identity | Procedure and evidence |
| --- | --- |
| iPhone 17 Pro Max simulator, iOS 26.4, 21D1D23A-4F67-45D6-8002-4522F9BC3403. Package XCTest binary SHA-256 ba33f8bf59830955210971202255861f40129a6e0bd45632571da6a6ef19204b. | Serial Xcode test-without-building selected the single stock C ABI clipboard test on the existing target. The owner tapped Allow in UIKit. 1 passed, 0 failed, 0 skipped. clipboard-26.4.summary.json. |
| iPhone 18 Pro Max simulator, iOS 27.0, 394B2939-328F-412D-9199-74C45E9164E6. Hosted XCTest binary SHA-256 6a49b98876b6e6eef6b1022e59d9f64a4e9f75f578d5ac95712ae8f2ef4d0245. | App-less XCTest returned PBErrorDomain 13 and skipped. Compiled the original test source directly into a minimal foreground app-hosted XCTest target, linked the actual Swift package and ran the same test on the same approved simulator. 1 passed, 0 failed, 0 skipped. clipboard-27.0.summary.json and clipboard-27.0-hosted.summary.json. |
| Pixel 9 Pro Fold emulator, Android API 37, emulator-5556. Chat dev.natively.example.chat, APK SHA-256 36c18b9cc2b7dbb553c397b6b32224c3347323fb62bb8cbdfc6586425cd5417f. | Opened Garden Chat and tapped the actual Gboard Japanese 12-key kana keys. Android InputMethodManager reported the same Chat editor fingerprint 2277377 at selection 3,3 before and after commit. The marked span had start 0 and length 3. The committed span was -1 with keyboard still shown. Then kept pointer 7 down throughout a downward native list drag and reversal. The IME closed on the downward drag and stayed hidden during reversal and release, with the same editor fingerprint and selection. android-ime-marked.txt, android-ime-committed.txt and android-held-reversal.txt. |
| iPhone 14 Pro Max, iOS 27.2.1, 00008120-000C4CA61168C01E. Signed Counter/Chats release built from examples/counter/lib/icon_button.dart, executable SHA-256 8a1b2126ac0537e2152d5825cce92e275301e99d3c5ad6bf85c5cdcc734a54b8. | Installed in place, launched, and had the owner use the list and Task options. The real-device export recorded live tracking and dragging, scroll offset and geometry, nine drag starts/ends, two menu opens, three native sheet presentations/dismissals and page transitions. Two native sheet settlements were followed by successful same-root pushes about 60 ms and 38 ms later. Relaunch and re-export preserved the exact 59,280-byte prefix and added a second session, for 60,133 bytes total with zero dropped records. iphone-scroll-evidence.txt and the two app-container exports. |
| iPhone 17 Pro Max simulator, iOS 26.4, 21D1D23A-4F67-45D6-8002-4522F9BC3403. Writer fixture executable SHA-256 522a7f574f96d2935d3811ba3268608142a6ba7b30f749d7491f0e594c63c073. | The actual opt-in Swift writer received 1,500 events with both files near their caps. It rotated once, retained the new previous file of 1,048,560 bytes, appended a current file of 45,778 bytes, kept 1,024 event records and reported 476 dropped. Both simulated files stayed within 1 MiB and the fixture passed 1/1. diagnostics-storage.summary.json and diagnostics-storage-run.log. |
| iPhone 14 Pro Max, iOS 27.2.1 (24B156), 00008120-000C4CA61168C01E. Separate signed Chat bundle dev.natively.example.chat.acceptance. Baseline executable SHA-256 ff3aa0ffeb9b8f5c330cb99110a26e7d5d86cefdd40190edf59c42ab38e4a55c. First correction executable SHA-256 77bbb625f8d8e5a0092fea4cb2a6ebb34af43985962c4befe492d7b6221a64b6. | Physical XCTest and native numeric log. Enlarged text to 1.6× in Chat's Development tools, scrolled to older messages and established the reader at y400.67 with the newest row outside the viewport. Before the correction, the logical history below offset zero increased from 1,068.33 to 1,912 points without an offset correction, and the tracked row left the accessibility viewport. After the first correction the same row remained visible at y567.67, a 167-point shift. The native log recorded a 676.67-point write where the unchanged visual anchor required 843.67. android-reader-baseline-evidence.txt is a separate platform run. |
| Same iPhone and separate Chat bundle with final reader correction. Executable SHA-256 bc2c478f5cff59a8f9a55d7429c6ef67abad12e4625b4f2c6a95ff1a00fef37a. Dart AOT SHA-256 d9b92a33d7aecf38e04a7635e246fbb5f0f7b15b4d16d71f3f0fe8807a1ee2c2. | At 1.6× text, the independently observed reader row stayed at y400.67 through prepend and incoming. Single uninterrupted pointer paths reversed the keyboard drag at the newest and oldest positions. In both cases the composer returned to y535, and the next keystroke inserted next to the caret inside the draft. A native edge reversal on Attachments cancelled Back and kept that page. The toolbar Back then kept the original draft. physical-ui-reader-and-history.log and physical-ui-touch.log. |
| Same iPhone and final reader build, before composer correction. | Focused the Garden Chat composer with older history loaded, entered a short draft, then opened Stickers. Returned once via toolbar Back and once via a completed continuous edge swipe. Both cases measured the visible keyboard at y629 before and after. The composer moved from y535 to y848 and failed hit testing after return, with the draft present. Two of two focused tests failed. physical-ui-composer-before.log. |
| Same physical iPhone and separate Chat bundle, first correction build above. | Newest keyboard fully dismissed and reopened with composer y535 → 848 → 535. Attachments and the native Back button retained the draft. At the oldest row, before show and after dismissal the first archive row's top was y159. During an actual held downward drag, viewport setters temporarily clamped the native offset as the viewport grew 533 → 536 → 538 and the existing same-call restore restored -70.67 and -71.33 points while UIKit was tracking. On release the offset settled to zero and the draft remained. The oldest test passed 1/1. A separate straight edge-drag attempt started an interactive navigation transition but failed its post-release assertion before the native transition outcome was captured. physical-ui-fixed.log, physical-ui-third.summary.json and the physical Chat TSV exports. |
| Same iPhone and separate Chat bundle, retained-route environment refresh. Executable SHA-256 `ccaabfde6f60c31e8ba237a15b1e6a2be262852299a2f12e3fc4ccf46dc47b01`. | On each of the four Back paths the settled keyboard and editor retained their frames, the editor was hittable and the next key reached the interior insertion point. A second touch selected the first word. Typing replaced it and Send presented the edited draft as a message, cleared the editor and left the keyboard visible. The run reported four failures because it had expected a collapsed caret after the second touch. A subsequent tap beyond the text placed the caret at the end on the observed toolbar and Attachments paths, and an exact visible-bubble query after sending that variant timed out. Interactive attempts sometimes expired while UIKit was still transitioning. The newer reader pass measured y400.67 before prepend, after prepend and after incoming. `confirmed-14.log`, `accepted-14.log` and `composer-verified.log`. |
| Pixel 9 Pro Fold, API 37, emulator-5556. Final Chat APK SHA-256 b160e7622cf20bd292e76580182043a978acdda4887f8f3339e83f2c687165bf. | Two actual input swipes put the newest row outside the list viewport. Used the running Chat native menu and Development tools for prepend and incoming. The tracked reader stayed at [83,997,909,1216] before prepend, after prepend and after incoming. android-reader-final-evidence.txt. |
| Pixel 9 Pro Fold, API 37, emulator-5556. APK 36c18b9cc2b7dbb553c397b6b32224c3347323fb62bb8cbdfc6586425cd5417f. | Enabled installed TalkBack, navigated Chat with the real service and captured the emulator's own audio stream. Compact local transcripts contain “Edit box”, “Attachments double tap to activate” and “Sheet, dismiss sheet”. TalkBack settings were restored. talkback-first-transcript.txt, talkback-spoken-transcript.txt and talkback-adb-transcript.txt. |
| iPhone 18 Pro Max simulator, iOS 27.0, 394B2939-328F-412D-9199-74C45E9164E6. | The public XCTest VoiceOver service returned utterances from the running app and eleven control/title/menu checks plus the filled editor passed. The editor output included its text-field role, draft and insertion point. The service was restored to its original setting. `voiceover-asserted.log`. |
| iPhone 14 Pro Max, iOS 27.2.1, same separate Chat build as the composer check. | Eleven control/title/menu utterance assertions matched in the first run. Direct touch on the filled editor returned the keyboard announcement or left focus on Send. Moving VoiceOver backward from Send through Stickers reached the editor and spoke “Text field Is editing VoiceOver draft Character mode insertion point at end.” That focused test passed and verified VoiceOver was off at the end. `voiceover-physical.log` and `voiceover-editor-navigation-physical.log`. |
| iPhone XS, iOS 18.7.11, separate signed Chat build. Executable SHA-256 `076c9b4f20306b9d14e18d038df96ef33a12306aac5a38d3098266966a3449aa`. | The matched UIKit and Chat driver passed on hardware before and after the size correction. The corrected driver also verified history selection, cancellation and count-side tap. A preceding install without the separate identifier updated the regular Chat app in place on the XS. The actual corrected comparison used the separate acceptance app. `xs-back-fullscreen.log`, `xs-back-qa.log` and `xs-back-pixel-comparison.txt`. |

### Owner recording on 18 November

The owner provided a 40.48-second, 1290 × 2796 recording,
`ScreenRecording_11-18-2026 12-04-43_1.MP4`, SHA-256
`c5599136d3847fd705546a06317d177bf179d867979f9e37fe4bc378132fc419`.
Around 9 seconds, as the native Back transition from Stickers finishes,
the keyboard becomes visible and the composer disappears behind it. The
keyboard remains visible and the message list can still scroll. The
recording also shows further navigation through Stickers, Attachments
and Development tools. It is silent. Build identity, finger contacts
and precise input times are unavailable.

### Composer restoration across UIKit Back

UIKit owns the docked keyboard and movement of route views. The hidden
keyboard observer uses the docked guide's vertical boundary and the host
root's horizontal bounds. The host converts the result into the current
route and computes the overlap in the same window. Docked keyboard geometry
stayed stale after some native Back transitions because a retained route
could finish its horizontal movement without another layout or guide
callback. Anchoring the observer alone still reproduced that failure.

The existing navigation delegate now refreshes the retained route's
environment in UIKit's `didShow` callback. Route authority, same-window
validation and snapshot deduplication stay with the existing publisher.
Dart consumes the resulting view inset through the existing route metrics
path and lays out the same editor. No keyboard or navigation ownership,
public API, or event encoding changed.

The focused native regression moves the retained route fully out of the
keyboard's horizontal bounds and then puts it back without a layout pass.
The restored route publishes the independent 200-point overlap exactly once.
The retained-route test passed on iOS 26.4 and 27.0. Removing only `didShow`'s
environment refresh in a disposable copy suppressed the expected publication
and left the last inset at zero. `native-final-26.log`,
`native-confirmed-27.log` and `native-red-26.log`.

### Reader correction and validation

In the current chronological, end-following list, zero can be a reader
position when the content is taller than the viewport. The existing keyed
remap rejected zero. Once that exclusion was fixed, variable row
measurements exposed a second defect: prepended estimated rows intersected
the viewport inside leading padding, and the layout chose a new first
visible index instead of measuring from the retained reader's key.

The lazy viewport now accepts zero only for an already-overflowing forward
end-following list. It retains the selected key for the relative
measurement correction in the same layout. The regression for the second
defect emitted 296 points before the refinement and 368 afterward, matching
the independently specified four 92-point rows. The tests also cover ordinary
top anchoring and a fitting conversation that still follows its end.

The final working tree passed 42 focused widget tests and 27 focused Chat,
mutation minimality and scroll integration tests. Dart analysis of the
changed Dart files reported no issues. The existing complete native and
Dart/FFI suite evidence below is reused.

## Reused and superseded

- The scoped November 18 suite ran 302 selected on each iOS simulator with 301
  passed and the single clipboard skip. Both clipboard skips have a later fresh
  narrow pass above. Android 317 host tests and 136 Dart/FFI tests passed. The
  eight earlier failures and their existing corrections are traced in the
  [regression continuation](CONTINUATION_VALIDATION.md#reported-failures-and-verification).
  The historical 105-test report predates this run. Suite selection and scope
  limits continue to apply, including to concurrent Image evidence.
- The initial wrapped-name/missing-status and the pre-ellipsis captures remain
  historical. Use the actual 280 and 320-point native-bar captures for current
  enlarged/RTL fitting. The archived offscreen-key attempts do not supply a
  fresh typing pass. The already inspected iOS composing and motion recordings
  cover their recorded interactions. [Current rendered evidence](TEXT_AND_MENU_ACCEPTANCE.md)
- The approved native flat menu fallback replaced the historical route-page
  substitute. Its platform admission and fixture evidence remain valid. The
  live early-iOS check stays open. [Menu decision](../native_menu_capability_query_2026-11-08/README.md)
- The original Chat navigation checks and the November 17 addendum remain open
  at the stated physical boundary. The owner accepted the earlier Phase 14
  framework milestone, including the owner-approved deferral of production-domain
  iOS Universal Link association. [Phase 14 disposition](../phase_14_navigation.md#project-owner-phase-14-completion--8-october-2026)

## Ownership and change inventory

Existing abstractions inspected include NativelyScrollView and its animator,
the existing native navigation transaction/delegates, and the existing host
menu lifecycle. The recorder is necessary to correlate these existing callbacks
across ordinary user sessions. It adds no public API, dependency, channel or
native ownership change. Dart owns scroll commands and logical navigation.
Natively owns geometry mapping and accounting for its existing native writes.
UIKit owns gestures, offsets during interaction, presentation, menu lifecycle
and the actual platform transitions. The recorder observes those owners using
numeric snapshots. Formatting and writes run on a utility queue.

- NativelyScrolling.swift adds opt-in logging to indicator-backed scrolls
  and an app-container recorder with two rolling 1 MiB segments and a bounded
  pending buffer. Samples are limited to 20 Hz per scroll in ordinary motion.
  Large discontinuities and named Natively writes can leave additional records.
- NativelyPageNavigation.swift adds page, sheet dismissal/presentation,
  settlement and fault records at the existing native boundaries. It also
  refreshes the visible route's environment at `didShow` and preserves the
  ordinary UIKit Back symbol's minimum size with a decorative count.
- NativelyEnvironmentEvents.swift anchors the docked keyboard observer to
  the root horizontally and keeps the guide as the vertical source.
- NavigationPageTests.swift covers restored overlap and duplicate suppression
  when the retained route settles without another layout callback. The Back
  fixture compares the decorated arrow with independent UIKit at small text.
- NativelyIosHost.swift adds menu presentation/end records at the current
  lifecycle callbacks.
- lazy_viewport.dart extends the existing keyed list remap and the existing
  measured-extent relative correction. Dart owns keyed reader selection and
  layout. Natively maps relative geometry updates through the existing
  channel. UIKit and Android retain native scroll and gesture ownership.
  The earlier correction lost the reader at zero and then selected a
  different row during the measure pass. Keeping the existing selected key
  through that layout fixes both without a new public API or mutation.
- list_view_keeps_end_visible_test.dart adds four focused regression cases
  with fixed and measured rows.
- This checklist and the index in [REPORT.md](REPORT.md) record current status.
  Earlier fixes, example sources, Xcode project configuration, signing
  settings, and unrelated working-tree changes belong to the owner or earlier
  work. The release opt-in and Chat signing overrides live in temporary build
  settings. The clipboard and writer fixture projects live outside the repo.

The diagnostic files contain generated session identifiers and uptime/wall
time, scroll instance numbers, numeric geometry/state and fixed event names.
The schema only accepts numeric values and fixed event names. Files use
app-container protection and the directory is excluded from backup.
The worker flushes on a one-second cadence with timer leeway. An abrupt quit
can lose the pending batch. Export both available segments together before
opening another long scrolling session after an incident.

On the paired Mac, this command exports the app's diagnostic directory only.

```sh
xcrun devicectl device copy from \
  --device 00008120-000C4CA61168C01E \
  --domain-type appDataContainer \
  --domain-identifier com.natively.example.counter \
  --source 'Library/Application Support/NativelyScrollDiagnostics' \
  --destination "$PWD/NativelyScrollDiagnostics-export"
```

## Remaining owner participation

- Current iPhone 14 Pro Max, iOS 27.2.1. The instrumented Counter/Chats is
  installed and its on-device logging is verified. The separate Chat test app
  dev.natively.example.chat.acceptance is installed with executable SHA-256
  ccaabfde6f60c31e8ba237a15b1e6a2be262852299a2f12e3fc4ccf46dc47b01.
  iOS rejected the in-place Chat upgrade because the installed app was signed
  by another development team. The separate bundle preserves that app's data.
  Use the reported starting positions in the motion recordings for the remaining
  exact physical checks.
- The early flat-menu fallback needs access to an existing, approved iOS
  16–17.3 target. No such target is currently available. This stays open.
