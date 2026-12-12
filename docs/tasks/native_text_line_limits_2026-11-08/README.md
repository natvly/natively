# Native text paragraphs and line limits

## Current approved implementation — 8 November 2026

Sections A and C of the [accepted contract](TEXT_CONTRACT_DECISION.md) are
implemented on Android and iOS. Text/Text.rich now share inherited defaults,
per-font linear/nonlinear scaling, explicit wrapping/newlines, line limits and
all four TextOverflow modes. A retained passive native paragraph separates its
bounded layout/accessibility allocation from native glyph paint. It uses UIKit
TextKit/UITextView or Android TextView/StaticLayout; native systems retain shaping,
line breaking and rendering. TextField, SelectableText, TextWithTrailing and plain
native button/title projections keep their established owners.

The [complete pinned API audit](TEXT_API_AUDIT.md) classifies every Text/Text.rich
constructor parameter and relevant TextStyle, InlineSpan, DefaultTextStyle and
TextScaler property. It records named remaining typography, locale, accessibility,
selection and attributed-style work. **The whole Flutter Text surface is not
complete.** Missing fields are not declared impossible merely because they are
absent. No additional unapproved contract is implemented.

Flutter API verified: complete pinned constructor/property inventory plus oracle
fixtures for admitted paragraph/default/scaling semantics. Flutter baseline:
3.47.2 / Dart3.13.2, d3b14c876900e553bc736ca19295fc09e3853e8e. Intentional deviations:
native glyph/line metrics and native ellipsis placement, documented bounded native
style/span surface, full native accessibility text despite visual truncation.

## Owners and corrections

Existing abstractions inspected:
- Text/ResolvedText, inherited environment/default styles and attributed runs.
- Existing intrinsic measurement/cache and configured paragraph request kind6.
- Native text resolvers, UITextView/TextKit and Android TextView/StaticLayout.
- Native leaf factory/validation, passive AppBar subtree admission, button/plain
  title projections, SelectableText and editable control owners.

Reason a new abstraction is necessary: visible overflow and text-only fade need
a bounded allocation independent from native glyph paint. The approved internal
NativeParagraph leaf contains one passive native text child and optional native
mask. It adds no Dart renderer, service, structural layout system or transport.

Ownership analysis:
- Dart owns immutable configuration, inheritance, constraints and cache identity.
- Natively owns the retained leaf allocation/paint relationship and validation.
- UIKit/Android own glyph shaping, line breaking, paint and native accessibility.

Platform requirement being satisfied: native glyph paint may overflow or be masked
without enlarging touch/accessibility allocation. Existing whole-text-control
clipping could not express both. No editing, scrolling or keyboard ownership
changes are involved.

Owning production code:

- [ResolvedText](../../../packages/natively_widgets/lib/src/resolved_text.dart)
  resolves inheritance, scaling and canonical text configuration.
- [NativeParagraphLayoutNode](../../../packages/natively_layout/lib/src/native_paragraph_layout_node.dart)
  uses the existing intrinsic measurement and parent constraints.
- [UIKit paragraph](../../../native/ios/Sources/NativelyIos/NativelyTextControls.swift)
  and [Android paragraph](../../../native/android/src/main/kotlin/com/natively/android/NativelyParagraph.kt)
  own retained passive paint, bounded accessibility and native overflow mapping.
- [iOS publication](../../../native/ios/Sources/NativelyIos/NativelyIosHost.swift)
  preserves rich attributes when applying native font/color updates.

The existing NATM/NATR v25 kind6 canonical-v2 record carries clip0/fade1/ellipsis2/
visible3. Capability text_paragraph_options_version is 2; nonclip requires2 and
clip still accepts1. Old v1/v2 and v24 kind5 records remain unchanged. ADR-0012 was
amended before implementation under the owner's explicit A/C approvals.

Acceptance found and corrected actual defects: UIKit font/color setters erased
rich-run attributes; first TextKit access could replace an already-configured
container; ordinary paragraph properties leaked into native AppBar projections;
passive text views exposed scroll indicators; Android rounded zero-font metrics
to a one-pixel line. Dedicated regressions cover these boundaries. The public
facade now exports the admitted defaults/scaler/overflow APIs. Stale Flex/FFI test
fixtures were migrated to the existing paragraph measurement contract, preserving
independent expected layout values and concurrent image-capability fields.

## Fresh verification

- 119 focused Text, rich/default/maxLines, button/AppBar and wire Dart tests pass.
- 611 additional layout/cache/FFI, lazy-list, trailing-layout, menu and Chat tests
  pass. These suites overlap other earlier runs and are not repository-wide
  acceptance. The 1,000-message check constructs17 initially, mounts9 and retains7;
  row preparation is1 before a real message change and2 afterward. This measures
  preparation/construction, not real scrolling performance.
- Eight focused iOS native tests pass, plus one additional wrapped RTL line-bound
  diagnostic passes. Eleven Android native/Robolectric tests pass. These include
  retained root/child identity, rich styles, all modes, native metrics, clearing,
  bounded accessibility and native zero-font behavior.
- Three pinned Flutter oracle tests pass: the48-case plain/rich wrapping/mode/cap
  matrix, inherited/unbounded/default behavior and18 explicit-newline ellipsis
  cases. Oracle semantics and native glyph metrics are separate evidence.
- Actual mounted overflow fixtures were inspected on both approved targets:
  plain/rich, clip/fade/ellipsis/visible, light/dark, normal/1.6×/RTL, clearing and
  restoring. Six bounded accessible paragraph roots retain full content; their
  passive paint children are not additional accessibility controls.
- Both normal managed Chat builds pass. Actual Android280dp acceptance passes
  light/dark, empty/typed/multiline, RTL/larger text, native taps, send and immediate
  editing. Reader bounds remain[222,469]–[753,640] through incoming/pagination.
  Actual iOS320/280-point native-bar checks exercise light/dark,1.6×/RTL, retained
  draft, actual key taps and mixed-script sending with keyboard still open.
- Formatting and visual readability review completed. Focused analysis has no
  errors/warnings; three existing initializing-formal informational lints remain
  in the unrelated progress-request constructor.

The actual 280-point native bar keeps both contact rows visible. Its first
line-cap capture clips Robin while Online fits at 1.6×/RTL. The final example
explicitly requests native ellipsis on both labels and the theme foreground on
the name, retaining full accessible labels. A fresh final header-only application
run passes at 320/280 points in light and 1.6× RTL/dark; 280 points displays
“Robi…” and “Online”. Final Android light/dark captures at 280dp and system scale
1.6 also pass. Thirty focused tests and final analysis pass after these
example-only declarations; earlier full framework suites are not claimed rerun.
Two final full iOS typing-driver attempts fail before typing on offscreen native
keyboard-key targeting. Earlier actual typing/send/composition evidence is reused;
the final header-only run is not keyboard acceptance.
This does not promise full-name fitting in finite title space. The width fixture narrows the actual native bar, not the
keyboard. The owner removed an extra action between initial and final captures;
that difference is disclosed in Chat acceptance, not attributed to Text alone.

[Reproduction commands](REPRODUCTION.md) separate final and reused runs.
The [framework provenance ledger](evidence/PROVENANCE.json) retains sources,
commands, logs, hashes and failed candidates, including an intrusive diagnostic
capture that is excluded from acceptance. [Chat integration acceptance](../chat_example_2026-11-07/TEXT_AND_MENU_ACCEPTANCE.md)
owns before/after comparisons, application recordings and the consolidated goal.
Older-runtime execution, spoken accessibility, Android held reversal and genuine
Android marked-IME interaction remain unverified. Prior owner-held iOS keyboard
reversal, native Chinese input and reader evidence are explicitly reused.

## Historical initial maxLines slice — superseded where stated above

The following records the original approved slice and its original validation.
Its UILabel/default descriptions are historical, not the current Section A
contract. Original captures and checksums are preserved.

8 November 2026. Owner-approved bounded contract implemented. Focused Flutter,
Dart and both native-platform tests pass. Actual Chat narrow-header acceptance
is recorded separately below; this does not complete the original Chat goal.

## Demonstrated need

The actual Chat native navigation bar was constrained to 280 logical points by
an external public UIViewController containment fixture, with 1.6× text and RTL.
The contact name wraps to two lines; the status disappears below the native bar.
The title remains AppBar.title. No leading-slot or leadingOverflow substitute is
proposed. Evidence: `/tmp/chat-genuine-narrow-20261108.xcresult`, capture
`02DDF01C-BF48-4FD8-96C7-0CC649C8F5FC.png` in its exported attachments.

Existing abstractions inspected:
- Text / Text.rich, native properties, intrinsic layout and update owner.
- IntrinsicLeafLayoutNode / MeasurementRequest.maxLines, existing measurement
  cache, FFI request and both native text-measurement implementations.
- ContactHeader Row/Flexible/Column and the approved native title region.
- Complete Text audit in docs/API_FIDELITY.md; pinned Flutter Text/Text.rich
  constructors at d3b14c876900e553bc736ca19295fc09e3853e8e (Flutter3.47.2).

Reason a new abstraction is necessary: none. The missing public line limit can
extend Text through the existing leaf measurement and display owners. Flex cannot
prevent a native label from wrapping, and arbitrary height clipping or reducing
accessibility text size would conceal the defect.

## Implemented contract

Optional `int? maxLines` is admitted on both Text constructors. Null retains
existing unlimited wrapping; positive signed-32-bit integers cap native lines;
zero, negative and values beyond 2147483647 reject before materialization.
Clearing restores unlimited lines on the same native label and invalidates the
existing measurement key. Use the existing MeasurementRequest.maxLines field and
wire representation; no new transport, view type or text-measurement algorithm.
Native measurement and display must agree for plain/attributed strings, newline,
wrapping, scaled fonts and RTL. Parent constraints still own final allocation.

Mapping: UILabel.numberOfLines with native word wrapping on iOS; TextView.maxLines
and native word wrapping on Android. Overflow beyond the admitted line count is
clipped by the native label; this contract does not add TextOverflow, ellipsis,
fade, softWrap, custom text painting or scaling-to-fit. No claim that all Flutter
paragraph behavior is admitted. Existing unsupported audit rows remain explicit.

Example acceptance:

```dart
Text(
  'Robin Oak',
  maxLines: 1,
  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
)
```

Apply one-line limits independently to the contact name and status, keeping the
full strings available to native accessibility. At 280 points and 1.6×, both rows
must remain visible without moving the title or native Back. Wider normal layout
must remain unchanged. If the two scaled line heights themselves cannot fit,
report that separate limit rather than silently shrinking text.

ADR-0012 was amended before production implementation. The complete pinned
Text/Text.rich constructor audit remains in [API_FIDELITY](../../API_FIDELITY.md#text--textrich-constructor-audit-relevant-to-phase-12);
only maxLines changes classification. No other previously unadmitted parameter
is implicitly enabled. The existing request/cache key already includes maxLines.
Changing or clearing it invalidates intrinsic measurement without replacing the
Element or native label. Native label recycling restores unlimited lines.

Plain-Text projections into a native single-line button/AppBar title accept
null/1 and reject a larger cap instead of ignoring it. Rich Text remains a native
attributed label. TextWithTrailing's untruncated paragraph contract rejects a
body maxLines; this amendment does not change final-line attachment semantics.

Ownership analysis:
- Dart owns immutable maxLines and parent constraints.
- Natively owns shared metric identity, validation and native property mapping.
- UIKit/Android own line breaking, glyph shaping, measurement and accessibility.

## Independent semantics and acceptance

Flutter API verified: complete Text/Text.rich parameter/property audit, including
the previously unadmitted maxLines. Flutter baseline: 3.47.2 / Dart 3.13.2,
framework d3b14c876900e553bc736ca19295fc09e3853e8e. The pinned oracle checks plain
and rich Text, default unlimited/clip, 1→2→null, retained RenderParagraph and
nonpositive rejection. Two tests pass. Natively validates before native
materialization; Flutter rejects invalid limits during paragraph construction.

Intentional deviations: native platform glyph/line metrics; null means unlimited
because DefaultTextStyle.maxLines inheritance is not admitted; overflow clips
without adding an overflow parameter. Limits above signed-32-bit reject rather
than narrowing in transport. Native accessibility retains the complete text or
explicit semanticsLabel even when visible content clips. Native accessibility
node assertions are not spoken VoiceOver/TalkBack acceptance.

Fresh checks on 8 November:

- 158 combined Dart tests pass: retained plain/rich Text line changes/clearing,
  invalid values, existing rich text/button/trailing composition, menu and Chat
  identity suites. Initial red run failed because maxLines did not exist.
- Two iOS native tests pass: retained label/default clearing, invalid update
  atomicity, full accessibility content, and 18 independent UILabel fitting
  comparisons (newline/long/mixed RTL × 16/25.6-point font × 1/2/unlimited lines).
- Two Android native tests pass: the equivalent retained property/accessibility
  assertions and 18 independent TextView fitting comparisons. Robolectric is
  native mapping evidence, not actual-device visual acceptance.
- Both ordinary Chat platform builds pass. Actual iOS Chat runs inside an
  external public UIViewController containment fixture. The native navigation
  bar itself measures 320 or 280 points, rather than only narrowing the body.
  The 74.382-second actual application run passes light/dark, 1.6×/RTL,
  both visible labels, continued typing, mixed-direction draft and send checks.
  This fixture's keyboard remains window-wide; it is not a narrow-keyboard proof.

The matched before capture at 280 points/1.6×/RTL wraps the name and loses the
status. After, both labels remain visible; the name visibly clips to “Robin”
without ellipsis. Full accessibility content stays “Robin Oak”. Native Back and
call action remain separate. This is the admitted clipping limit, not a claim
that every contact name fits in full. Extreme scales where the two native line
heights exceed the bar remain bounded by native bar allocation; no text shrinking,
leadingOverflow or relocated title is introduced.

See [framework evidence](evidence/PROVENANCE.json) for oracle/native source,
logs and hashes, and [Chat integration](../chat_example_2026-11-07/TEXT_AND_MENU_ACCEPTANCE.md)
for inspected actual before/after images, motion and fresh versus reused checks.

Reproduce from the repository root:

```sh
dart test packages/natively_widgets/test/text_max_lines_test.dart \
  packages/natively_widgets/test/rich_text_widget_test.dart \
  packages/natively_widgets/test/text_button_projection_test.dart \
  packages/natively_widgets/test/text_with_trailing_test.dart \
  packages/natively_widgets/test/app_bar_native_menu_test.dart \
  test/unit/chat_example_identity_test.dart
```

Native commands and pinned-oracle source are retained with the evidence. Use only
an existing explicitly approved target, with parallel simulator testing disabled.
