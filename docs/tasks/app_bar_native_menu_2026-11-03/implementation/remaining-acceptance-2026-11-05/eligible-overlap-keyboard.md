# Eligible overlap and keyboard continuation — 5 November 2026

Five strict overlap sequences now have real application input. No production
change was needed. The accepted positioning, fitting, backgrounds, R1/R2 and
ordinary disabled-button behavior remain unchanged. N1 is pending/unimplemented;
manual VoiceOver is deferred. Older-runtime execution remains unavailable.

## Actual eligible cross-page requests

The separate generated fixture uses ordinary Router push/pop immediately from
application `onOpen`. Public desktop mouse input reaches UIKit touches, ordinary
button callbacks and `MenuController.open()`. No timing, eligibility or animation
was altered. No retry, replay, hidden anchor or synthetic native activation was
introduced. Diagnostics are logging only in the isolated framework/native copy.
The compact fixture merely brings existing body controls into view.

Times below are epoch seconds. Short cells share prefix `179386`. **Fresh down**
means a new native touch-down strictly after both commit and settlement; it is
not a gesture begun before eligibility. Each callback/display precedes outgoing
completion. Full values and five checked orderings are in
[ordering.json](evidence/eligible-overlap-keyboard/ordering.json).

| Actual sequence | Commit / settle | Fresh down | Current callback | New display | Old completion |
| --- | --- | --- | --- | --- | --- |
|Body live-avatar A→B|1793860183.394906 / 0183.402607|0183.414577|0183.584469|0183.621615|0183.941572|
|Body icon B→A|1793860215.905939 / 0215.914410|0215.931949|0216.067442|0216.096747|0216.591502|
|AppBar avatar A→B|1793860904.510746 / 0904.518030|0904.866338|0905.034023|0905.065780|0905.185720|
|AppBar avatar B→A|1793861822.318266 / 1822.328247|1822.756025|1822.906529|1822.938570|1822.991992|
|AppBar icon→B body live-avatar|1793862026.000689 / 2026.007883|2026.344891|2026.512369|2026.544570|2026.685926|

Dismissal starts respectively at 0182.744362, 0215.407833, 0904.005568,
1821.808531 and 2025.498280. Logs retain public touch phases, current native
dispatch/engine/root eligibility, route commit/settlement, owner/config/button
identity, application callback, observation and completion. See the five named
[trace files](evidence/eligible-overlap-keyboard/). This demonstrates a reachable
ordinary navigation interval; no native-reference claim of impossibility is made.
The earlier pre-eligibility contacts remain failed coverage attempts.

Continuous contacts sometimes select a newly opened row and then explicitly
reopen. These selections remain in the logs. The table deliberately identifies
the subsequent fresh eligible contact whose new presentation spans old completion.
The agent executed the final AppBar/cross-kind attempts through public desktop
input; user participation is not a remaining prerequisite.

On push, old A closes only its controller and B remains true. On return, B is
disposed before its native completion; no callback is delivered to the disposed
Dart declaration. Retained A controls survive return. Specific independent checks:

- AppBar return: A button `0x109415880` displays config `0x11a751f80` at
  1822.938570. B completion1822.991992 and A's older config completion1823.896229
  do not close it. A remains open until explicit selection1867.575954 (current
  callback once, count7→8), its own completion1868.762169 and onClose1868.762873.
- AppBar push: B survives A completion and older B config completion0906.023708;
  explicit selection0933.907855 fires once. A onClose observes B still true.
- Body return: retained A button `0x109416300` displays config `0x11a792e00`;
  selection0242.305817 fires once after B completion. Body push selection
  0201.254652 fires once after old A completion.
- Cross-kind: A icon closes at2026.686548 while B live-avatar remains true;
  B's current selection2026.714362 fires once after A completion.

No old completion closes the newer menu, changes its controller or invokes a
stale selection. Existing deterministic held-completion R2 tests remain useful
regressions, separate from this actual application evidence.

![Actual menus held beyond older completions](evidence/eligible-overlap-keyboard/ios-overlap-sheet.png)

Compact recordings: [body push](evidence/eligible-overlap-keyboard/body-push.mp4),
[AppBar push](evidence/eligible-overlap-keyboard/appbar-push.mp4),
[icon to live avatar](evidence/eligible-overlap-keyboard/icon-to-avatar.mp4).
The strict final AppBar return has native input/lifecycle traces and an inspected
held-open screenshot, but no recording of that final attempt. Recordings establish
visible interaction; the timestamp traces establish exact subsecond ordering.
Simulator recordings are variable-frame-rate change captures. Compact clips begin
at the first available frame in their selected interval; they are not an
independent wall-clock timing measurement. Full originals remain indexed externally.

## Keyboard: compare delivered input, not assumed keys

Android comparison uses the same official Material3 1.5.0-beta02 Expressive
popup/group/item/checkable components in an independent Activity and the actual
Dart application. Both have a 48dp native trigger at window frame (0,939)–(144,1083),
density 3, dark native scheme, matching labels and disabled row. The independent
probe has different page chrome, ellipsis orientation and no submenu chevron;
this is an input comparison, not a new appearance-parity claim. It does not call
Natively's presenter or install a key handler. Its checked state is local probe
state and resets when its popup composition is disposed; the application owns
its persistent checked state separately.

| Real adb input | Natively application | Independent official Compose reference | Classification |
| --- | --- | --- | --- |
|Up/Tab supplemental attempt|Late captures were still the reference Activity, so excluded from Natively coverage|Up/Tab move native focus and skip disabled row|Fixture-target error; no Natively conclusion|
|Down, Space on Checked|Focus moves; callback count0→1, menu closes|Focus moves; one checked callback|Verified native focus/activation|
|Enter after selection|Restored trigger opens root|Same|Verified restoration/activation|
|Right on focused More|No child entry|No child entry|Native behavior in tested conditions; Enter is the tested alternative|
|Enter More, then Down and Enter in child|Child opens; current nested callback count1→2 once; closes|Same; one nested callback|Verified submenu selection|
|Left in child|Child stays open|Same|No arrow-return promise; native Back returns|
|Back in child|Child closes, parent stays|Same|Verified native submenu return|
|Escape at root|Dismisses, no selection|Same|Verified native dismissal|

The focus traversal skips the disabled row. The checked application row is still
checked on reopening. Initial key batches before child focus readiness did not
select; the corrected sequence observes settled native hierarchy between gestures.
This changes only test input, not production timing. No callback-loss defect was
established. Raw key commands, hierarchy captures and individual screenshots are
external artifacts, hashed in the manifest. Another UiAutomation session and its
settings were untouched.

![Natively directional focus and checked action](evidence/eligible-overlap-keyboard/android-keyboard-first-sheet.png)

The late `natively-up` / `natively-tab` files are mislabeled: their retained
hierarchies prove NativePositionReferenceActivity was still resumed. Their
[comparison sheet](evidence/eligible-overlap-keyboard/excluded-mislabeled-up-tab-sheet.png) is excluded from acceptance; the raw files remain externally
indexed. Earlier Natively Down/Space/submenu/Back/Escape/restoration captures
prove MainActivity resumed. A final read-only check found Counter now resumed
on Android; no further input was sent.


![Independent official Compose Right versus Enter](evidence/eligible-overlap-keyboard/reference-sheet.png)

On iOS26.4 the identical public XCTest sequence ran against Natively's real body
menu, an independent controlled UIButton/UIMenu and an independent automatic
primary-menu UIButton. A UITextField sentinel verifies Left/Right editing
(`abcd`→`abXcd`). Public UIWindow event diagnostics record Down81, Up82, Left80,
Right79, Space44 and Tab43 in all three. Under unchanged simulator settings,
these yield no menu focus/highlight/activation; UIFocusSystem reports no focused
item. Pointer opening/submenu entry/outside dismissal work in all three.
Tab/Space after dismissal does not reopen. This is a matched native/input-condition
observation, not proof that UIKit lacks hardware-keyboard support generally.

Crucially, XCTest `.return` did not deliver HID40 and `.escape` did not deliver
HID41. `.enter` delivered control224 + code6/U+0003. Failed Return/Escape attempts
therefore establish neither a Natively defect nor a native inability. Actual
hardware-keyboard navigation, activation, dismissal and focus restoration remain
unverified. No custom key interception or platform behavior replacement is justified.
The three corrected observational tests pass delivery/pointer assertions, **not
full keyboard acceptance**. The first Natively attempt failed because the sentinel
keyboard obscured the trigger; the public Done button fixes that fixture. Its
failed result bundle remains preserved.

A subsequent attempt to use public desktop keyboard input stopped before sending
keys: Device Hub rejected stale actions twice and changed from the task's 26.4
reference to an iOS27 Counter Buttons session. No keys/actions were sent to that
Counter view, no settings were changed, and no other chat was contacted. This
shared-input conflict is separate from the already completed XCTest comparison;
it does not establish a UIKit limitation. The task does not ask the owner to
perform the overlap again.

![Matched key-delivery comparison; no menu row highlighted](evidence/eligible-overlap-keyboard/ios-keyboard-sheet.png)

Primary public contracts reused:
[XCTest typeKey](https://developer.apple.com/documentation/xctest/xcuielement/typekey(_:modifierflags:)),
[UIEvent allPresses](https://developer.apple.com/documentation/uikit/uievent/allpresses),
[Compose PopupProperties](https://developer.android.com/reference/kotlin/androidx/compose/ui/window/PopupProperties),
and the pinned official Material3 source jars already in the artifact manifest.
No new public compatibility promise follows from these driver results.

## Unavailable prerequisites and verdict

The installed inventory has26.4,27.0,27.1 and no16–17.3 target. The owner explicitly
refused providing or downloading older iOS. An existing authorized16–17.3 target
with compatible Xcode is the exact missing prerequisite; no new access request,
device or runtime creation follows. iOS18, modern forced fallback and deployment
compilation cannot close that gate. The declared fallback is not removed,
redefined or invented as a no-op. Manual VoiceOver remains explicitly deferred.
N1 remains pending/unimplemented and separate from successful overlap checks.

No new production defect was found in this continuation. The first packaging
check found all 280 framework/native/protected files unchanged. The
[final check](evidence/eligible-overlap-keyboard/final-preservation.json) still finds
framework/native sources unchanged, but detects a concurrent change to protected
`examples/counter/lib/icon_button.dart`. This chat never wrote that file and does
not restore it. The isolated fixtures retain their own recorded source provenance.
This chat changes only evidence, task-only fixture sources and bounded documentation. Fresh generated iOS overlap
and Android keyboard debug builds pass. Fixture final formatting checks (three files, zero changed) and analysis pass. An initial invalid CLI target, sentinel-focus failure and unnecessary-import
analysis info are retained and corrected. The existing 196 Dart and 137 native
passing regressions are reused because production source is unchanged. No valid
assertion was removed. Earlier release-size/startup/memory evidence is unchanged.

Existing abstractions inspected: MenuController association, native presenters,
UIKit completion owner, button hosts, route action authority and event dispatch.
Reason a new abstraction is necessary: none.
Ownership analysis: Dart supplies intent/current callbacks; Natively validates
association/authority/completion identity; UIKit/Compose own transient presentation,
focus, keys, dismissal and motion. Existing ownership is sufficient.
Flutter API verified: reuse the complete pinned MenuAnchor/MenuController/menu-row
audits; no API changed. Flutter baseline 3.47.2/Dart 3.13.2, framework
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Intentional deviations remain the
approved native observations/snapshots/placement and documented bounded surface.

**Exact overlap is now verified by actual-input evidence; full menu acceptance and Phase15
remain open** for UIKit hardware-keyboard/assistive checks, unavailable older-runtime
execution/direct-opening admission and the separate pending N1 preparation issue.
This report does not claim complete commit-readiness.
