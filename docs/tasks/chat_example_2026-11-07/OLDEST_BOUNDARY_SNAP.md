# Oldest/top-boundary snap — actual Chat reproduction

8 November 2026. **Approved correction implemented; rebuilt short/long Chat
full-dismissal and owner-held reversal checks pass.** This is part
of the original Chat goal. Newest/bottom-boundary checks do not resolve it.
The native sizing proposal and probe evidence live with the
[framework scroll owner](../native_scroll_viewport_anchoring_2026-11-07/ACTIVE_OVERSCROLL_DECISION.md).

## Exact starting position and gesture

The owner's 46.823-second comparison recording was inspected before production
changes, including a full-range sheet and dense final-sequence frames:
`/Users/binemmanuel/Downloads/ScreenRecording_11-07-2026 21-25-36_1.MP4`.
Its Chat and reference segments have different content lengths and positions;
they are not treated as equal-offset geometry measurements.

The fresh actual Chat capture was then verified before asking for manual input:
keyboard open, native physical offset **0 at the oldest/top boundary**, Yesterday
and “Have you seen the new garden beds?” below the header. The owner put a finger
on that first message and dragged **downward** beyond the oldest/top boundary
while dismissing the keyboard. This capture includes two partial downward
motions/reversals and a final full dismissal. No newest/bottom-boundary gesture is
substituted for this sequence. The earlier misidentified preparation and captures
remain excluded from this defect's acceptance.

![Verified starting screen](evidence/oldest-boundary-before/chat-snap-current.png)

[Actual before recording](evidence/oldest-boundary-before/application-before.mp4)
retains all 52.537 seconds at reduced resolution. The original movie hash, lossless
geometry/writer traces, observer sources and inspected frame sheets are recorded
in the [new evidence ledger](evidence/oldest-boundary-before/PROVENANCE.json).
The dense sheet extracts movie seconds 30–35 at four frames/second; its labels are
relative to that five-second extraction. Historical ledgers/checksums are intact.

## Geometry and offset writer

Chat viewport initially 440×557; content height 643.67; physical y0. The native
editor touch allocation is [48,559,296,48], keyboard guide y609. The editor address
`0x104bd4e00`, “Snap trace draft”, selection {16,0} and focus survive the partial
motions; the same editor/draft survive the final hide. These are native touch
bounds, not the input's painted pill height.

During the first downward finger drag the native offset becomes −15, −22, −37
and then −48.67. At the first viewport expansion to height561, UIKit's
UIScrollView frame setter changes **−48.67→0 while tracking and dragging**.
Further expansions repeat the reset. The first partial expansion reaches658;
reversal returns the viewport toward557 and moves the physical position to64.67,
then86.67. A second partial drag repeats negative overscroll/reset. The final drag
reaches approximately−143 before resize; final hidden viewport is870 and offset0.

The writer stack is UIKit's `_adjustContentOffsetIfNecessary` under `setFrame`,
called from Natively's native frame commit. These private symbol names identify
observed diagnostic stacks only; production and probe code call no private API.
Ninety-nine active frame-associated writes are present. The content extent stays
643.67 and all seven conversation rows are materialized. There is no lazy prepared
window correction, explicit jumpTo or Dart relative offset command during the
manual gesture. The fault is the resize's incidental native clamp, not a replayed
Dart command or a composer detachment.

The trace clocks differ: geometry time is relative to observer start; writer time
is absolute CACurrentMediaTime; the movie began later. Correlation uses the shared
ordered geometry/gesture changes. No exact common timestamp origin is claimed.
The first active reset's writer timestamp is270641.999827; its matching geometry
sequence is around355 seconds after observer start.

## Independent native comparison

Plain UIKit frame, bounds/center and bottom-inset variants reproduce the reset.
Both short 643.67 and long 1062 content reset at the oldest/top boundary. A separate
same-call live-position hypothesis avoids it and then lets UIKit settle its own
bounce on release. Its inspected 72.548-second recording is a disposable native
probe, **not an after capture of corrected Chat**. Exact mappings, exclusions,
measurements and the requested bounded contract clarification are in the linked
framework decision.

That investigation preceded production edits. The owner subsequently approved
the bounded active-resize correction; the following application evidence is fresh
after its implementation, rather than acceptance inferred from the native probe.

## Correction and actual after evidence

The existing iOS NativelyScrollView frame/bounds owner now reads the live physical
position immediately before an eligible synchronous height change and preserves
that position if the size setter clamps it. Eligibility requires actual tracking
and dragging, negative top overscroll, vertical reverse scrolling, unchanged
mapping/content/insets and no explicit keyed correction or command. Nested
allocation uses the existing host-mapping suppression. Nothing is retained beyond
the call; UIKit still owns finger movement, release, bounce and deceleration.
The composer, focus consumer, keyboard geometry, Dart offsets and Android source
are unchanged by this correction.

Three new native regressions first produced 97 assertion failures across two
tests. The same three plus six existing reader/interaction tests pass: nine tests,
zero failures. Their [framework source/log ledger](../native_scroll_viewport_anchoring_2026-11-07/evidence/active-resize-implementation/PROVENANCE.json)
is separate from application acceptance.

Rebuilt actual Chat was exercised at the verified oldest/top boundary with its
keyboard already open. Both short light-theme content (643.67 units) and loaded
dark-theme history (1062 units, multiline draft) pass repeated full dismissal,
reopening and ordinary closed-keyboard overscroll. Drivers pass in 36.972 and
61.174 seconds respectively. The full recordings and dense first-drag frames were
inspected. Content continues downward during keyboard descent and returns through
UIKit's bounce after release. The writer traces show the same-call correction:
short first observed resize −160→0→−160; long −159.67→0→−159.67.
The sampled eligible resize positions remain negative instead of resetting to
zero (61 short and 56 long samples). One native editor and the complete draft are
retained in each run. These are full-dismissal checks, not held cancellation.

- [Short actual after recording](evidence/oldest-boundary-after/short-after.mp4),
  44.238 seconds, full movie at 440×956.
- [Loaded-history actual after recording](evidence/oldest-boundary-after/long-after.mp4),
  69.643 seconds, full movie at 440×956.
- [After provenance, traces, driver and checks](evidence/oldest-boundary-after/PROVENANCE.json).

Before/after application widths and content extents match for the short case;
the manual before trajectory and automated after trajectories differ. No exact
frame-by-frame synchronized gesture comparison is claimed. Movie, geometry and
writer clock origins also differ as documented above.

Fresh Android smoke checks inspect the unchanged native immediate-hide-on-drag
behavior, reopen with retained text, dark/light update, native menu, send once and
immediate further typing. The Android screen recorder fell back to 720×1280;
that movie is motion evidence, not a matched-scale visual comparison. Send/further
typing was captured after the movie in its separate screenshot. Earlier idle
reader, composer sizing, touch-target, narrow/larger-text and held history checks
are reused only for their unchanged responsibilities. They do not establish the
new active-resize cancellation behavior.

## Fresh owner-held reversal and independent endpoint regressions

The owner completed the prepared oldest/top-boundary gesture. The inspected actual
Chat recording contains three downward/upward reversal sequences inside one native
tracking interval, observer time 1150.448–1166.732. The viewport changes 557→870→557;
physical offsets range −285.33 to60 as the finger moves. At release it is −53.67,
then UIKit settles to 0 with the keyboard open. Positive movement during the upward
finger motion is not classified as a resize snap. The composer remains attached.
One editor (0x103fd4e00), Snap trace draft, selection {16,0} and native focus survive
all sampled reversals and settling. The same writer analysis finds 164 incidental
resize clamps, all 164 immediately paired with restoration of the live pre-setter
position; no unpaired reset. First pair: −167.33→0→−167.33. These are same-call native
writer observations, not a timed retry policy.

[Inspected held-reversal after excerpt](evidence/oldest-boundary-reversal/held-reversal-after.mp4)
retains the final 45 seconds of the original 1152.755-second movie; the preceding
idle wait is omitted explicitly. First/later dense sheets cover original movie
seconds 1124–1131 at 5 fps and 1131–1141 at 4 fps. Their local time labels start at zero.
The [ledger](evidence/oldest-boundary-reversal/PROVENANCE.json) preserves the original
movie hash/dimensions/duration, exact extraction, complete losslessly compressed
geometry/writer traces, prepared screen, external driver and source provenance.
Clock origins differ; no exactly synchronized before/after finger sequence is claimed.

Separate fresh actual Chat drivers then pass:

- History: 34.726 seconds. Archive note 1 stays at screen y=164 through keyboard
  opening and reopening; multiline draft, native editor, theme update and further
  typing are retained. The gesture legitimately scrolls content while dismissing;
  the idle reopening check uses the resulting position, not a pre-gesture offset.
- Newest: 28.354 seconds. Newest text-to-editor allocation gap stays 19 units through
  keyboard opening and three-line growth. Full dismissal/reopening retains the
  draft and editor. This full-dismissal result is not a newest held-cancellation claim.

[History movie](evidence/oldest-boundary-reversal/history-after.mp4) and
[newest movie](evidence/oldest-boundary-reversal/newest-after.mp4) retain their full
68.658/206.018 seconds, including idle time. Full-range and dense motion sheets were
inspected. Each native trace contains exactly one editor identity. The newest
check's dismissal scrolls toward history; it is not presented as end-following
while a native finger is scrolling away from the end.

The native matrix additionally covers content 557 equal to the initial viewport 557,
short 643.67 and long 1062. All nine focused tests pass again (0.078 seconds execution).
[Framework evidence](../native_scroll_viewport_anchoring_2026-11-07/evidence/active-resize-equal-viewport/PROVENANCE.json)
is stored with its owner. Exact viewport-sized content is native-regression evidence,
not a fabricated Chat conversation capture. Existing historical ledgers are intact;
the new integration ledger records its explicit pre-publication evidence relocation.

The original title-placement probe is restored on the approved iOS simulator;
Android was already restored to Home/night mode. No other device was operated.
The iOS 18 Back-arrow prerequisite and original remaining acceptance stay explicit
in [the consolidated checklist](REMAINING_WORK.md).
