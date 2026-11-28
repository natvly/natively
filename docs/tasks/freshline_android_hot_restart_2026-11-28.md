# FreshLine Android hot restart

## ART compiler warning

The FreshLine APK from the owner's build directory contained the reported
16,563-unit `NativelyAndroidHost.applyDecodedMutations`. Rebuilding the
same vendored source and app reproduced that DEX size and the runtime
warning. The current framework also exceeded ART's 16,383-unit cutoff.
ART measures 16-bit DEX code units and skips compilation at that cutoff.
[ART compiler source](https://android.googlesource.com/platform/art/+/master/compiler/compiler.cc)

| Debug APK | Before | After | After headroom |
| --- | ---: | ---: | ---: |
| Natively framework in Counter | 16,536 | 13,736 | 2,647 |
| FreshLine with vendored SDK | 16,563 | 13,617 | 2,766 |

Scanned every DEX file using Build Tools 36.0.0 `dexdump`. The fixed
builds contained 3,586 and 3,527 Natively Android methods respectively.
None reached ART's cutoff. The extracted image validation, hosted-subtree
update and configured-button update measured 887, 985 and 1,126 units in
both fixed builds. `applyProperty` stayed at 6,914 units. ART reported a
5,260 KB compiler allocation before and 5,258 KB after on its JIT worker.
The message reports compiler allocation. The recorded frame data does
not establish it as the source of the stalls.

The existing host still owns all transaction phases. Image validation
receives the same prospective state, returns the same first error, and
runs before detached preparation and live effects. The two moved
commit steps keep their positions relative to control creation, Search
association, property publication, focus dispatch and the previous
button property table. The `validateOnly` exit still precedes all
live updates. No new cache, queue, state container, public API or
ABI field was needed. Existing `prepareDetachedControls`,
`applyCommittedCommands` and the hosted item helpers were inspected
to retain the established separation. Dart owns mutation intent and
layout. Natively owns validation, ordering and native identity.
Android owns the live views and their interactions.

## Onboarding slide overflow

At 1280 × 2856 px (3 px/dp), `MediaQuery.size.height` is 952 dp.
`OnboardingSlides` sets the horizontal PageView height to 60% of
that value. The measured slide Column received a tight 386.7 × 571.2 dp
offer. Its children and fixed spacing use 576 dp, including the 382 dp
artwork, wrapped title and wrapped description. The surrounding vertical
ListView can scroll the PageView as a whole and does not change the
height of the bounded slide. The 4.8 dp overflow reflects the app's
current size choices at this viewport.

The debug diagnostic now gives height guidance for a Column and width
guidance for a Row. An oversized pair of Scaffold bars gets a
Scaffold-specific diagnostic. The layout and overflow geometry are the
same. No applications were edited. The corrected message was verified
through FreshLine's actual `/onboarding` route with the fix in a
disposable SDK.

## Validation

The borrowed existing Pixel 9 Pro Fold ran Android 17/API 37 in compact
phone posture with the matching logical height. Both app variants used
a single captured set of FreshLine application sources. The active app
and its vendored SDK were used read-only.

- All 703 Dart layout, Scaffold, engine and FFI tests passed in an isolated
  source export. The layout analyzer reported no issues.
- The matched native run passed 177 of 179 tests before and after. Both
  runs had the same `largeTitleMenuUsesAttachedChromeAndWindowHostInBothSlots`
  and `appBarNavigationSlotKeepsTrailingItemsAndRoutesNativeClicks` failures.
- The existing asynchronous lazy-range notice is expected on Android.
  The synchronous v1 path is an optional UIKit status-bar scroll-to-top
  capability. [ADR-0043](../adr/0043-synchronous-lazy-layout-preparation.md)

## Frame timing

The app completed each debug restart in the same Android process and
committed `/onboarding` as revision 2. In four repeat runs per variant
without our concurrent build jobs, the baseline logged 15 oversize
warnings and the fixed build logged zero. Their worst completed frames
per restart were 317–1,259 ms and 219–252 ms respectively. A separate
earlier pass overlapped build activity and produced roughly one-second
and longer frames even with the fix. The samples establish that slow
frames persist without the ART warning. They do not measure a reliable
speedup attributable to the extraction.

The slowest frame in the instrumented restart was 256 ms. Perfetto
recorded a 250 ms UI-thread traversal, including a 58 ms native mutation
commit. Two 1,400 × 1,050 bitmap decodes accounted for about 17 ms
inside that commit. The trace establishes where some of the time went.
It does not attribute the remaining traversal cost to a particular
framework operation. The fixed cold debug trace also had a late
276 ms frame with 273 ms in the UI traversal. Android captured the
same kind of late frame before the patch. [Android trace guidance](https://developer.android.com/studio/profile/jank-detection)

The mode comparison used three process-cold starts per APK. The release
pair both included the bridge retention fix below so the measurement
could focus on the mutation-host split. Peak is the longest completed
frame per launch, measured by Android `gfxinfo framestats`. Miss counts
use the platform's per-frame deadline.

| APK pair | Median peak frame before / after | Deadlines missed before / after |
| --- | ---: | ---: |
| Debug | 268 / 284 ms | 19/24 / 18/21 |
| R8 release | 77 / 68 ms | 18/27 / 16/27 |

There was also a 717 ms frame on the first before-release launch.
These are small emulator samples. Multiple applications and emulators
share the host, so the measurements do not establish a causal speedup
or a physical-device frame budget.

## Separate Android release startup regression

R8 removed `NativelyAndroidBridge.getSystemColorSchemes(ByteBuffer)`
from unpatched FreshLine and Counter release APKs. Their generated app
keep files predate that method. FreshLine raised `NoSuchMethodError`
during native library loading. Counter reproduced the reported ART
abort because the following `appBarStatusIconVersion` lookup attempted
to throw with the first exception pending. This occurred before Dart
startup and independently of the oversized debug method.

The SDK's small JNI bridge now declares its own AndroidX `@Keep`
boundary for the names and signatures JNI resolves. The old generated
app rules were used as-is in the positive checks. R8 kept the requested
entries in the rebuilt DEX, and both FreshLine release variants reached
the visible `/onboarding` screen. Counter's unpatched APK failed the
new cold-launch regression. Patched Counter passed by showing its
Dart-built text input screen, including a rebuild at the integrated
animation commit `9c649a48`, which contains the bridge annotation.
The fresh generated project also passed by displaying `Count: 0`.
The normal generated Android test path now
builds the R8 release artifact and requires a Dart-built view in that
package after cold launch. All six CLI source-distribution tests passed,
including the check for the vendored annotation.
[Android JNI keep rules](https://developer.android.com/topic/performance/app-optimization/keep-rule-examples)

No app source, keep file, or active vendor SDK was edited. All APKs
were built from disposable project copies. The framework commits are
local to `phase/15-theme-adaptive-design`.
