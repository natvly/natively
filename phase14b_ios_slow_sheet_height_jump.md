# PHASE 14B — iOS SLOW SHEET EXPANSION HEIGHT-JUMP INVESTIGATION

Pause the remaining Phase 14B closeout work temporarily.

The project owner has found a NEW, repeatable sheet-resizing issue that is different from the already-fixed fast-expansion bottom-gap defect.

Investigate and classify this issue before returning to the stale-event matrix.

Do NOT reopen completed publication work.
Do NOT begin Phase 14C.
Do NOT begin Android page-motion work.

---

# 0. OWNER-SUPPLIED REPRODUCTION

The owner is supplying this screen recording with the task:

`ScreenRecording_10-05-2026 06-23-22_1.MP4`

The sheet content is deliberately blue so its geometry is easy to see.

Owner description:

> If I slide the sheet up slowly, I notice a little shrink in the sheet.
> It happens every time I slide up slowly.

Treat the recording as primary reproduction evidence.

Inspect it yourself before editing production code.

---

# 1. WHAT THE RECORDING APPEARS TO SHOW

This is NOT the previously fixed bottom-edge gap.

During a SLOW upward sheet drag:

```text
sheet expands upward
→ continues expanding
→ briefly becomes slightly SHORTER
→ immediately resumes expanding upward
```

The visible discontinuity is repeatable.

Frame analysis of the supplied recording found two particularly clear occurrences.

First occurrence:

```text
~3.815 s:
blue top ≈ y 696 recording px
blue bottom ≈ y 2781

~3.832 s:
blue top ≈ y 726
blue bottom ≈ y 2783
```

So between consecutive ~60 Hz recording frames:

```text
top edge moves DOWN ≈ 30 recording pixels
bottom moves DOWN only ≈ 2 pixels
visible blue height SHRINKS ≈ 28 recording pixels
```

Second occurrence:

```text
~18.391 s:
blue top ≈ y 682
blue bottom ≈ y 2781

~18.407 s:
blue top ≈ y 712
blue bottom ≈ y 2783
```

Again:

```text
top edge moves DOWN ≈ 30 recording pixels
bottom changes only ≈ 2 pixels
visible blue height SHRINKS ≈ 28 recording pixels
```

The two events happen at very similar points during separate slow upward drags.

Do not assume those recording pixels equal UIKit points.

The purpose of these measurements is to identify the exact visual event to investigate.

Call the finding:

`IOS-SHEET-SLOW-EXPANSION-HEIGHT-JUMP`

unless the repository already has a better canonical ID.

---

# 2. THIS IS DISTINCT FROM THE PREVIOUS BOTTOM-GAP DEFECT

The previous defect was:

```text
UIKit route viewport grows
while
Dart content root temporarily retains the previous bottom extent

→ pale strip appears BELOW the blue content
```

That issue already has a production correction and passing focused geometry tests.

This new issue is different:

```text
during a slow upward drag
the visible sheet/content height itself appears to reverse briefly
```

The bottom remains nearly stationary in the supplied recording while the TOP jumps downward.

Therefore:

`maximum bottom gap == 0`

does NOT disprove this new problem.

Do not close this issue by citing the previous zero-bottom-gap tests.

---

# 3. MANDATORY REPOSITORY READING

Before reasoning about or changing anything, follow `AGENTS.md`.

Read the repository's authoritative documentation in the order required by `AGENTS.md`.

At minimum inspect:

- `AGENTS.md`
- `NATIVELY_CONTEXT.md`
- `ARCHITECTURE.md`
- `QUALITY_BAR.md`
- `docs/ROADMAP.md`
- `docs/DOCUMENTATION_MAP.md`
- `docs/RECONCILIATION.md`
- `docs/FFI_ABI.md`
- `docs/NATIVE_HOSTS.md`
- the Phase 14 / Phase 14B task records
- `docs/tasks/phase_14b_scoped_retirement_acceptance.md`
- ADR-0023
- ADR-0024
- ADR-0025
- ADR-0026
- ADR-0027
- ADR-0028
- the current Phase 14 API audit
- the current sheet example source
- all current iOS sheet tests
- the production iOS sheet/navigation implementation

Then inspect:

```text
git status --short
git diff --stat
git diff
git diff --cached --stat
git diff --cached
```

Preserve all current staged, unstaged and untracked work.

Do not reset, stash, discard, commit or push without explicit owner permission.

---

# 4. USE THE `human-readable-code` SKILL

Use the repository's `human-readable-code` skill for source changes.

Keep diagnostics, production behavior and acceptance code clearly separated.

---

# 5. AUDIT THE CURRENT BOTTOM-GAP FIX FIRST

Before touching production code, identify the exact current correction for the previous fast-expansion bottom-gap issue.

Repository truth currently describes a mechanism conceptually like:

```text
sheet route view gets a new UIKit layout
viewDidLayoutSubviews
if a live sheet publishes changed metrics
→ existing runtime-frame request
→ Dart consumes current route metrics
→ canonical Dart layout updates content
```

Inspect the actual implementation.

Do not assume this description is exact.

Specifically determine:

```text
when metrics generation changes
when the native runtime-frame event is emitted
when Dart receives it
when Dart lays out the route
when the native content-root frame is committed
whether the same mechanism can run multiple times during an interactive drag
```

This matters because the new slow-drag discontinuity may:

```text
A. predate the bottom-gap correction
B. have been exposed by that correction
C. have been introduced by that correction
D. be unrelated platform-native behavior
```

Do not assume which.

---

# 6. IF PRACTICAL, COMPARE PRE-FIX AND CURRENT BEHAVIOR SAFELY

If repository history/current diff allows the previous sheet geometry behavior to be tested without disturbing the current checkout, compare it.

Do NOT reset or stash the current worktree.

Use something safe such as `git show` or a temporary detached worktree/build only if necessary.

Question:

`Did IOS-SHEET-SLOW-EXPANSION-HEIGHT-JUMP exist before the bottom-gap correction?`

Report one of:

```text
PRE-EXISTING
INTRODUCED BY CURRENT SHEET FIX
UNRESOLVED / cannot establish safely
```

Do not make this comparison a prerequisite if it becomes disproportionately expensive; current production behavior is the primary target.

---

# 7. VERIFY THE PUBLIC UIKIT CONTRACT BEFORE CHANGING MOTION

Read current public Apple documentation relevant to:

- `UISheetPresentationController`
- detents
- `selectedDetentIdentifier`
- presented `UIViewController` sizing
- `UIViewController.viewDidLayoutSubviews`
- `UIView` bounds/frame during interactive presentation changes
- `safeAreaInsets` during sheet resizing

Use public APIs only.

The central platform question is:

> During an interactive slow detent expansion, does UIKit itself ever briefly reduce the presented sheet's viewport height, or is only Natively's content projection reversing?

Do not infer the answer from the video alone.

---

# 8. BUILD A MINIMAL STOCK-UIKIT CONTROL

Before "fixing" the visible motion, build the narrowest disposable stock UIKit comparison that uses the same relevant sheet configuration.

Match, where applicable:

- `.pageSheet`
- same medium/large detents
- same grabber setting
- same `largestUndimmedDetentIdentifier`
- same edge-attached behavior if configured
- same scrolling-expands behavior
- same corner configuration
- same OS/device

Use a native child surface with a clearly visible colour and top/bottom markers.

Drive it with the same kind of SLOW upward drag.

Observe whether stock UIKit exhibits the same brief height reversal.

Classify:

```text
STOCK UIKIT REPRODUCES IT
```

or:

```text
NATIVELY-SPECIFIC
```

or:

```text
CONTROL INCONCLUSIVE
```

If stock UIKit exhibits the same native sheet shrink:

STOP before adding compensating motion.

Document the platform behavior and report it for owner review.

Natively must not fight an authentic UIKit interactive sheet motion merely to make its visual trace monotonic.

---

# 9. DISTINGUISH ALL RELEVANT SURFACES

The previous bottom-gap investigation mostly compared the route viewport with the Dart content root.

That is not sufficient for this issue.

During a real slow drag, observe separately:

```text
A. UIKit presentation/container surface
B. presented route UIViewController.view
C. Natively route-content root UIView
D. blue-painted Dart content bounds
E. safe-area region
F. any clipping/masking surface that defines the visible sheet shape
```

Do not treat all of these as "the sheet".

We need to know WHICH surface shrinks.

---

# 10. TEST-ONLY FRAME-BY-FRAME GEOMETRY OBSERVATION

Use the existing real-touch XCUITest infrastructure.

Do not use a programmatic detent animation as the primary proof.

The supplied issue specifically occurs during a slow finger-driven upward drag.

For every eligible observed frame/layout callback during the drag, capture at least:

```text
timestamp

sheet/presentation container:
    minY
    maxY
    height

route view:
    minY
    maxY
    height

content root:
    minY in window
    maxY in window
    height

blue painted surface:
    minY/maxY if distinct from content root

route safeAreaInsets:
    top
    bottom

route metrics generation

latest Dart-consumed viewport size / generation if inspectable

latest committed content-root frame

selectedDetentIdentifier if publicly meaningful at that moment
```

Also record native object identities to prove no recreation occurs.

This instrumentation must be TEST-ONLY.

No production display-link loop.

---

# 11. USE A REAL SLOW DRAG

Use an input path already proven to reach UIKit, preferably the current XCUITest sheet harness.

The gesture must be intentionally slow enough to reproduce the owner's symptom.

Do several repetitions.

Conceptually:

```text
medium position
slow upward drag through the region where the recording jumps
continue toward large position
```

Do not hardcode arbitrary coordinates without inspecting the actual device geometry.

Verify UIKit actually changes the sheet height.

An undelivered or non-moving drag is not evidence.

---

# 12. DETECT THE REVERSAL DIRECTLY

The key acceptance signal is NOT just bottom-gap equality.

During a continuously upward finger drag, examine consecutive native samples.

Identify whether there is a sequence such as:

```text
height[n]   > height[n-1]
height[n+1] < height[n]     ← reverse / shrink
height[n+2] > height[n+1]
```

or equivalently:

```text
minY moves upward
then suddenly moves downward
then resumes upward
```

Measure its size in UIKit points.

Distinguish normal subpixel/rounding noise from the visible discontinuity.

Do not choose a huge arbitrary threshold that makes the test pass.

Use device scale / expected rounding to justify the tolerance.

The supplied recording's visible event is roughly 30 recording pixels, so it should be far larger than one-pixel raster rounding.

---

# 13. CORRELATE THE REVERSAL WITH CALLBACKS / METRICS

If the shrink reproduces, identify what occurs in the same interval.

Examples to inspect:

```text
viewDidLayoutSubviews
metrics generation increment
safe-area change
runtime-frame request
Dart layout
native mutation commit
content-root SetFrame
detent state change
route view layout
presentation container layout
```

The goal is to answer:

> What changed immediately before the top edge reverses?

Do not add logging everywhere.

Use narrow test-only timestamped probes.

---

# 14. PARTICULARLY AUDIT SAFE AREA

The visible jump appears repeatable at nearly the same expansion point.

Check whether, at that point:

```text
safeAreaInsets.top changes
safeAreaInsets.bottom changes
route viewport dimensions change discontinuously
Dart MediaQuery/viewPadding changes
content constraints change
a temporary keyboard/system inset appears
a detent-related inset changes
```

A safe-area or viewport-generation update can legitimately trigger layout, but it must not create a Natively-only backwards geometry discontinuity unless that is what UIKit itself does.

---

# 15. PARTICULARLY AUDIT THE PREVIOUS RUNTIME-FRAME CORRECTION

If the reversal correlates with:

```text
viewDidLayoutSubviews
→ new metrics generation
→ runtime-frame event
→ Dart layout
→ native SetFrame
```

determine whether the Dart correction is applying geometry based on an intermediate/stale viewport.

Do NOT immediately solve this by:

```text
sending more runtime-frame callbacks
flushing Dart recursively inside UIKit layout
calling layout repeatedly until values match
waiting N frames
adding a timer
using presentation-layer geometry as Dart authority
```

First establish the actual stale/incorrect owner.

---

# 16. DO NOT FIGHT THE PLATFORM

UIKit must remain owner of:

```text
sheet gesture
detent transition
interactive spring/rubber-band behavior
presentation controller geometry
terminal dismissal lifecycle
```

Dart remains owner of:

```text
Natively structural child layout
```

The native host may report current platform viewport/environment facts and schedule existing framework work.

It must not become a competing layout or animation engine.

---

# 17. FORBIDDEN FIXES

Do not:

- manually animate the blue root to hide the jump;
- translate/scale the content root opposite UIKit;
- freeze the sheet during Dart layout;
- change the user's finger progress;
- disable spring/rubber-band behavior;
- replace `UISheetPresentationController`;
- introduce a custom pan recognizer;
- snap to detents manually;
- poll geometry every display frame in production;
- infer correctness from screenshots/pixels in production;
- oversize content beyond its canonical bounds;
- add fake safe-area padding;
- delay UIKit layout until Dart responds;
- force synchronous recursive framework commits from UIKit callbacks;
- add publication transactions to sheet resizing.

---

# 18. IF THE DEFECT IS NATIVELY-SPECIFIC

Identify the smallest existing ownership seam responsible.

A valid correction should preferably reuse:

```text
current route metrics
current environment propagation
existing runtime-frame scheduling
canonical Dart layout
canonical native frame commit
```

rather than adding a new system.

Before implementing, state internally:

```text
ROOT CAUSE:
OWNER THAT HAD STALE/INCORRECT STATE:
PUBLIC PLATFORM FACT USED:
MINIMUM CORRECTION:
```

Then make only that correction.

---

# 19. IF THE DEFECT IS PLATFORM-NATIVE

If the stock UIKit control shows the same brief shrink under the same slow drag:

do NOT "correct" it in Natively.

Record:

```text
IOS-SHEET-SLOW-EXPANSION-HEIGHT-JUMP
→ PLATFORM-NATIVE for tested configuration
```

with the exact device/OS and control evidence.

Explain whether Natively matches it.

Stop this task there unless the repository has an explicit requirement to override UIKit, which would require architecture review.

---

# 20. REGRESSION REQUIREMENTS

Whether the result is a code correction or platform classification, preserve the previously fixed bottom-gap behavior.

Run the existing relevant controls:

```text
fast upward expansion
slow upward expansion
slow downward contraction
repeat expansion/contraction
sheet remains actionable
ordinary Pop/dismissal settles once
```

Verify:

```text
no bottom content/viewport gap
no new top-edge discontinuity caused by Natively
safe-area behavior remains correct
same sheet native objects remain in use
no route recreation
no extra Navigator transaction
no publication operation caused by resizing
```

---

# 21. PHYSICAL DEVICE IS IMPORTANT FOR THIS FINDING

The owner noticed this visually and the supplied recording comes from an actual device interaction.

After a Simulator diagnosis/fix, use the connected iPhone 14 Pro Max if available and unlocked.

Use the existing signing arrangement and keep-awake acceptance mechanism.

On the physical phone perform:

```text
slow upward drag
repeat several times
fast upward drag control
slow contraction
slow upward expansion again
```

Capture geometry evidence where technically possible.

Also record whether the OWNER visually confirms that the little shrink is gone.

Do not claim owner visual sign-off merely because geometry tests pass.

---

# 22. KEEP THE OLD AND NEW SHEET FINDINGS SEPARATE

Documentation must distinguish:

`IOS-SHEET-FAST-EXPANSION-BOTTOM-GAP`

from:

`IOS-SHEET-SLOW-EXPANSION-HEIGHT-JUMP`

The first had:

```text
viewport ahead of Dart content root
→ exposed bottom strip
```

The second currently has:

```text
brief visible overall-height reversal during slow upward drag
→ cause unknown
```

Do not merge their evidence.

---

# 23. DO NOT CONTINUE THE STALE-EVENT CLOSEOUT YET

This task ends after the slow-sheet issue is:

```text
FIXED + VERIFIED
```

or:

```text
PROVED PLATFORM-NATIVE
```

or:

```text
STOPPED WITH A PRECISE UNRESOLVED PLATFORM/ARCHITECTURE FINDING
```

Do not use remaining context/time to start:

```text
stale focus events
stale overlay events
stale Back events
Android page-forward motion
Phase 14C
```

Those come afterwards.

---

# 24. GATE E REMAINS ACCEPTED

This sheet-resize investigation does not reopen Gate E unless it demonstrates a real regression in the already accepted publication path.

Do not repeat Gate-E publication tests without a dependency reason.

---

# 25. DOCUMENTATION UPDATE

Update the current Phase 14B acceptance record with a concise new section for:

`IOS-SHEET-SLOW-EXPANSION-HEIGHT-JUMP`

Record:

```text
owner recording
two repeatable visible occurrences
stock UIKit result
native surface that actually reverses
measured UIKit-point magnitude
callback/metrics correlation
root cause
fix or platform classification
Simulator result
physical-device result
owner visual sign-off status
```

Do not erase the historical recording evidence.

---

# 26. FINAL REPORT

Return one concise but complete report containing:

1. confirmation the supplied recording was inspected;
2. measured recording discontinuity;
3. current worktree status;
4. previous bottom-gap fix identified;
5. whether the issue existed before that fix, if established;
6. public UIKit contract reviewed;
7. stock UIKit control result;
8. exact slow-drag input method;
9. number of reproduced slow drags;
10. which native surface shrank;
11. sheet container frame trace;
12. route view frame trace;
13. content-root frame trace;
14. safe-area trace;
15. metrics-generation trace;
16. Dart-layout/native-commit correlation;
17. measured shrink in UIKit points;
18. root cause;
19. whether it is Natively-specific or platform-native;
20. production correction, if any;
21. confirmation UIKit still owns sheet motion;
22. fast-expansion bottom-gap regression result;
23. slow-expansion regression result;
24. contraction result;
25. repeated-drag result;
26. sheet actionability / Pop result;
27. Simulator result;
28. physical-device result;
29. owner visual sign-off status;
30. temporary diagnostics removed;
31. static analysis/build result;
32. `git diff --check`;
33. updated acceptance-record location;
34. confirmation Gate E remains accepted;
35. confirmation remaining Phase 14B closeout work was not started;
36. confirmation Phase 14C was not started;
37. confirmation Android page-forward motion was not started.

If a Natively-specific defect is fixed and verified, end exactly with:

```text
IOS-SHEET-SLOW-EXPANSION-HEIGHT-JUMP is fixed on the current worktree for the exercised configurations; the previously fixed bottom-gap behavior remains passing.
```

If the same behavior is confirmed as genuine stock UIKit motion, end exactly with:

```text
IOS-SHEET-SLOW-EXPANSION-HEIGHT-JUMP matches stock UIKit on the exercised configuration; no Natively motion override was added.
```

If the cause remains unresolved, end exactly with:

```text
IOS-SHEET-SLOW-EXPANSION-HEIGHT-JUMP remains open; no platform-fighting workaround was added.
```

STOP after this investigation.
