# Chat integration — native-sized Back arrow and independent count

7 November 2026. The approved count is enabled in the normal Chat app. ContactHeader
remains AppBar.title with centerTitle:false on both platforms. The actual previous
route remains Local chat lab. Framework implementation and native probe evidence
are [separate](../app_bar_title_placement_2026-11-07/BACK_INDICATOR_IMPLEMENTATION.md).
This report consolidates final integration evidence without claiming full parity.

## Matched visible comparison

![Before, corrected count, arrow-only, ordinary native](evidence/remaining/back-indicator/back-arrow-final-comparison.png)

Left to right: old Chat small arrow; corrected normal Chat with count; actual
Natively fixture arrow-only; same fixture cleared to ordinary UIKit Back. Each
panel crops the same device region and uses the same scale (440 output pixels
represent 220 logical points). Old/new Chat preserve the same wallpaper/header.
The last two panels independently compare visible arrow size on a white fixture.
Native image bounds are 16.33×23 points; the former base raster was 12.67×17.33.
The 3/4/12 native interaction allocation stays 44×44, with no arbitrary size cap.
The wider 128 count naturally fits at about 48.67×44.

## iPhone XS follow-up, 18 November 2026

The owner's iOS 18.7.11 comparison reproduced the smaller arrow with the
phone's extra-small Dynamic Type setting. The full-screen UIKit reference and
Chat used the same 375 × 812-point viewport and 44 × 44-point Back target.
A fixed crop and tint threshold measured baseline Chat at 27 × 46 physical
pixels and ordinary UIKit at 33 × 56 in that run. After the framework's symbol
configuration change, both measured 32 × 56 in a new matched run. The decorated
arrow's ink sat two physical pixels higher than the ordinary arrow in the
corrected comparison. The phone's text setting was left as found.

The corrected separate Chat build passed native edge cancellation, count-side
long press, genuine `Local chat lab` history selection and count-side tap to
pop. The independent UIKit reference also exposed the same history destination
and the two Back controls had the same accessibility label. The normal-size
and retained count cases above remain the evidence for their respective
settings. The focused source fixture independently compares arrow-only image
dimensions at extra-small text on iOS 26.4 and 27.0. See the
[current checklist](REMAINING_WORK.md) for other runtime and speech limits.

The iPhone XS physical test `testOlderNativeBackReferenceAndChat` passed in
35.598 seconds. The corrected Chat ink occupied physical rows 168–223 and
the ordinary UIKit arrow occupied 170–225. On the iOS 27 simulator and
iPhone 14 Pro Max on iOS 27.2.1, VoiceOver uttered “Back button” in the
recorded Chat traversal. These traversals predate the inherited call icon.

## Fresh actual application evidence

- Final normal Chat navigation driver passes in **75.219 seconds**. Inspected
  [full recording](evidence/remaining/back-indicator/chat-navigation.mp4),
  [overview](evidence/remaining/back-indicator/chat-back-native-arrow-final-sheet.png),
  [dense interactive cancellation frames](evidence/remaining/back-indicator/chat-back-native-arrow-cancel.png)
  and [held-history frames](evidence/remaining/back-indicator/chat-back-native-arrow-held.png).
  Checks include light/dark, larger text, RTL, trailing menu/details return,
  count-side tap/hold, native history Local chat lab, interactive Back cancellation,
  completion and re-entry. The contact title is retained after cancellation.
  Native hold expansion/refraction also occurs in the supplied native recording;
  after-release home captures are not mislabeled as held-menu screenshots.
- External retained fixture passes in **38.194 seconds**: count updates, arrow-only,
  null/default restoration, re-add, plain/composed title and RTL/dark. Debug controls
  are confined to this external acceptance target, never added to normal Chat UI.
- Actual Chat keyboard/history/newest drivers pass **2 tests in 67.813 seconds**
  before the final iOS-only arrow-size change. The older anchor remains y164 on
  opening/reopening; newest composer/message gap remains 19 points with multiline
  input. Full native dismissal/reopening and continued typing are exercised.
  [Inspected recording](evidence/remaining/back-indicator/chat-keyboard.mp4) and
  [sheet](evidence/remaining/back-indicator/chat-back-integrated-keyboard-sheet.png).
  The trace archive is newest-only; the second launch overwrote history trace.
- Android normal build and actual taps/typing/send/immediate further typing pass;
  native Back, keyboard hide, light/dark drafts and round Send paint are inspected
  in [the actual capture sheet](evidence/remaining/back-indicator/chat-back-android-validation-sheet.png).
  The adb text contains literal %20; it is not described as successfully entered
  spaces or composing-IME input. No Android motion recording is claimed here.
- Both unchanged wallpaper variants match source SHA-256 in final iOS app and
  Android APK: [packaging results](evidence/remaining/back-indicator/back-indicator-asset-packaging.json).

Fresh builds use normal lib/main.dart. The iOS target is the approved existing
27 simulator; Android is emulator-5554. No device was created or cloned. The
fixture and normal app share only the approved test identifier; existing other
sessions/devices were not operated. Foregrounds/theme are restored after checks.

## Reused evidence and preserved work

The final arrow change touches only iOS item image composition. Native keyboard
handoff/focus and reverse viewport owners remain unchanged. The earlier matched
idle-history correction, newest/history held reversal, incoming/prepend anchors,
short/long list cases, composer boundary targets, narrow-body/1.6× multiline and
Android motion evidence are explicitly reused within their original scopes:
[viewport acceptance](VIEWPORT_ANCHORING_VALIDATION.md),
[manual keyboard acceptance](MANUAL_KEYBOARD_ACCEPTANCE.md),
[reader position](READER_POSITION.md), [composer sizing](../native_control_sizing_2026-11-07/VALIDATION.md).
Fresh full dismissal does not establish fresh held reversal/cancellation.

The original 58-point movement was at the newest-message end. The separate real
49-point older-reader jump/duplicate separator was corrected in LazyViewport.
The later matched 313-point viewport-resize jump was corrected in the native
reverse owner; unchanged fractional extents no longer emit spurious scroll commands.
No stale-offset replay, guessed keyboard timing or second animator was added.

## Remaining limitations and exact prerequisites

All currently authorized implementation slices have been applied to Chat. The
remaining acceptance requirements are not silently marked passed:

- The iPhone XS follow-up covers iOS 18.7.11. Native visual and transition
  behavior on earlier supported runtimes still requires an existing target.
- Extreme actual native-bar width and full bidirectional text conformance: current
  actual narrow checks constrain the body, not the full native bar. The independent
  280-point native probe is narrower evidence, not full Chat acceptance.
- The inherited call icon still needs fresh spoken VoiceOver and TalkBack
  traversal. The approved Back contract keeps the decorative count silent.
  See [the current checklist](REMAINING_WORK.md) for composing-IME evidence.
- Held Android keyboard reversal was not established; iOS owner-performed newest
  and older-history cancellation recordings are reused, not claimed fresh here.
- Fresh broader native class: 105 tests, one skip, three assertions across two
  failing tests after three obsolete geometry/content fixtures were corrected.
  The three focused fixtures pass; the old 13-assertion/five-test log is preserved.
  [Exact changes and remaining failures](../interactive_keyboard_geometry_2026-11-07/INTEGRATION_FIXTURE_VALIDATION.md)
  are explicit. No isolated baseline establishes prior status; repository-wide
  readiness is withheld.

No new approval is requested for another mechanism. N1 remains pending and
unimplemented. The current owner/concurrent call configuration and protected
Counter/sample/Xcode/signing files remain untouched by this continuation.

## Reproduction, inventory and provenance

Framework commands are in the [implementation report](../app_bar_title_placement_2026-11-07/BACK_INDICATOR_IMPLEMENTATION.md#reproduction-and-evidence).
For actual normal iOS packaging, from examples/chat:

```sh
xcodebuild -workspace ios/Runner.xcworkspace -scheme Runner -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/chat-back-indicator-derived CODE_SIGNING_ALLOWED=NO ONLY_ACTIVE_ARCH=YES ARCHS=arm64 FLUTTER_TARGET=lib/main.dart build
```

The external driver source, retained fixture, read-only observer, Android driver,
actual captures/manifests and build/test logs are in the
[Chat evidence ledger](evidence/remaining/back-indicator/PROVENANCE.json). Exact
original movie hashes are recorded separately from scaled derivatives. Failed
fixture setup/query attempts and a mislabeled passing red run are explicitly
excluded. Historical ledgers/checksums are unchanged. Exact task-owned file
inventory: [BACK_INDICATOR_CHANGED_FILES.txt](BACK_INDICATOR_CHANGED_FILES.txt),
plus the cumulative [Chat inventory](CHANGED_FILES.txt). Shared files can contain
other concurrent changes; these inventories do not claim ownership of entire diffs.

Final housekeeping: restored the iOS title-placement probe foreground and Android
Home/original dark setting. Local report links and all new evidence hashes pass;
19 historical provenance ledgers remain byte-identical. Source/test snapshots
match the tested files. Git whitespace checking reports one trailing blank at the
end of the shared iOS validation file, outside the latest property-validation hunk;
it was left intact rather than rewriting surrounding concurrent work.
