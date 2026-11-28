# FreshLine Android page swipes

## Reproduction

The first disposable FreshLine copy used the reported onboarding version
and the SDK with the earlier ART and Flex diagnostics fixes. The API 37 Pixel 9 Pro Fold
emulator ran in compact phone posture at 1280 × 2856 px and 480 dpi. Each run
started a new app process and waited for page 0 to settle. Six real input
swipes traversed pages 0 → 1 → 2 → 1 → 0 → 1 → 2, with the destination title
verified through Android accessibility after each swipe. Each swipe took
470 ms and had a separate 900 ms settling window. Frame timings exclude route
startup and use completed app frames and their Android deadlines from
`gfxinfo framestats`. Perfetto supplied the thread attribution.

## Android mutation validation

Every recurring four-command transaction resized and recolored the two
animated page-indicator dots after a page change. Traces showed 25–30
transactions per gesture. No page-readiness gate delayed the sampled swipes.
The host now builds the same validation shadow in one traversal of its
authoritative platform registry. View membership resolves directly from that
registry and still excludes native menu items. Commands still go through
complete shadow validation, detached preparation and the same live commit.

| Instrumented profile | Before | After registry change |
| --- | ---: | ---: |
| Indicator transactions across six swipes | 169 | 168 |
| Mean shadow-validation time per transaction | 1.472 ms | 0.958 ms |
| Total indicator transaction time across six swipes | 372.1 ms | 310.5 ms |

The retained-frame regression sends two native frames and two fills in the
same batch. It checks that an invalid final fill leaves both existing
controls' geometry and colors intact, and that a valid batch updates both
controls without replacing their views.

## Bundled images

Preparing an adjacent page decoded a bitmap during the first forward swipe
and during the first reverse swipe. With the final SDK, Android decoded both
on the managed asset worker.

| Profile decoder slice | Before, UI thread | After, worker |
| --- | ---: | ---: |
| First forward swipe | 6.60 ms | 5.27 ms |
| First reverse swipe | 6.84 ms | 6.49 ms |

The Image source container, native decoder, load identity, and ready/error
event remain in use. The host admits one worker job at a time and keeps waiting
requests in the existing live source state. Android decodes the bytes. The main
thread checks the view, state, load and source token before delivering the
result. Dart still selects placeholders and lays out the ready image. See
[ADR-0048](../adr/0048-reusable-native-image-composition.md).

All three settled pager viewport crops were pixel-identical before and after.
Two native Continue taps also advanced through the unchanged authored app
from page 0 to page 2. Native regressions cover deferred ready/error delivery,
cancellation on replacement, removal and reset, and synchronous
`DecorationImage.centerSlice` preparation.

## Frame results and limits

| Run | Before, missed deadlines | After, missed deadlines | Worst completed frame before / after |
| --- | ---: | ---: | ---: |
| Reported onboarding, matched profile | 10 / 312 | 3 / 317 | 53.3 / 38.1 ms |
| Reported onboarding, debug | 15 / 285 | 16 / 297 | 261.1 / 145.0 ms |
| Updated onboarding, matched profile | 14 / 268 | 7 / 270 | 111.9 / 41.6 ms |

The final three profile swipes met every recorded deadline. The fixed
profile run still had a 38.1 ms frame on the second forward swipe. The 261 ms
debug outlier was after finger-up, with about 236 ms in the RenderThread
command flush and about 239 ms of UI-thread waiting. The final debug run
still had separate renderer and UI scheduling stalls. A JIT compile of
`applyProperty` overlapped one interval on the ART worker. These samples
show specific framework work removed from the UI thread. They do not
establish a device-independent frame-rate improvement or a cause for the
earlier route-start frame.

FreshLine's active checkout switched to a finger-tracking indicator during
the investigation. A second pair of profile builds used that updated authored
code in a disposable copy. All six swipes reached their intended page, and
the three settled pager crops again matched pixel for pixel. First forward
and first reverse image decodes moved from the UI thread (6.22 and 6.57 ms)
to the asset worker (9.11 and 8.01 ms). The earlier 500 ms indicator's
transaction counts apply to the reported onboarding version.

The final FreshLine debug APK had 12,677 DEX code units in
`applyDecodedMutations`, down from 13,617 in the previously patched APK.
No Natively Android method in that final APK reached the ART instruction
cutoff. The 4.8 dp app content overflow still appears in debug.

Fourteen Dart PageView/Image tests passed. Android host, image and wire
tests passed 167 of 169, with the previously observed AppBar tests
`largeTitleMenuUsesAttachedChromeAndWindowHostInBothSlots` and
`appBarNavigationSlotKeepsTrailingItemsAndRoutesNativeClicks` failing.
All seven native image tests passed. The active FreshLine checkout and
SDK were read-only. The borrowed AVD was restored to its original posture,
display settings and night mode, then shut down without saving a snapshot.
Temporary APKs, captures and traces were discarded.
