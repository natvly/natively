# Framework work supporting Chat acceptance

B/T/K and reusable supplementary AppBar capabilities remain approved. The owner
subsequently rejected using supplementary leading for the Chat contact header and
rejected leadingOverflow. Chat now supplies only AppBar.title with centerTitle:false.
[Title placement investigation](../app_bar_title_placement_2026-11-07/) owns the
approved and implemented replacement mapping and its acceptance limits. Organization does not reopen
existing approvals or complete the original Chat goal.

| Former label | Framework owner and contract | Chat acceptance |
| --- | --- | --- |
| H | [AppBar supplementary content](../app_bar_supplementary_content_2026-11-07/README.md) | Reusable supplementary/back-title capability retained; rejected as the Chat title mapping. |
| B | [Stretchable image decoration](../stretchable_image_decoration_2026-11-07/README.md) | Natural bubble corners/tails and theme/direction artwork. |
| T | [Trailing text layout](../trailing_text_layout_2026-11-07/README.md) | Inline time/ticks at the final native text line. |
| K | [Interactive keyboard geometry](../interactive_keyboard_geometry_2026-11-07/README.md) | Composer/viewport follow native drag and cancellation. |

[Approval and relocation provenance](../app_bar_supplementary_content_2026-11-07/APPROVALS.md)
retain the original decisions and historical evidence. Framework probes are not Chat
integration passes. The [remaining-work checklist](REMAINING_WORK.md), visual comparisons,
[reader-position result](READER_POSITION.md) and consolidated [report](REPORT.md) stay here.

## Historical responsive header acceptance — superseded for Chat

The following earlier presentation is retained as decision history. The latest
owner instruction requires establishing AppBar.title placement first; do not
implement it through a leading or leadingOverflow slot.

**Approved presentation:** keep the reference's
supplementary contact beside back at ordinary sizes. When its complete native
content cannot fit the bar allocation, move the full avatar/name/status together
to an expanding leading row immediately below the native bar, using the existing
Scaffold body/Column/contact widgets. Back and call/menu remain native bar controls;
the expanded row participates in ordinary layout and reserves viewport space.
Do not reduce text scale, clip the status, enlarge the native bar or change
keyboard/scroll owners. This is the owner-approved example presentation choice, not a new framework API or a claim of reference parity at
accessibility extremes. The layout must select based on measured
available fitting, not a guessed font width or a hard-coded keyboard dimension.
If that fitting information cannot be delivered through the existing subtree
owner, present that exact additional boundary before implementing it.

## Bubble artwork acceptance

Use original local light/dark incoming/outgoing artwork with explicit directional
variants. Reserve the tail in content padding and preserve natural short/long/quoted
bubble sizes. The [stretchable-decoration contract](../stretchable_image_decoration_2026-11-07/README.md)
owns the reusable image behavior; Chat owns palette, shape and reference comparison.
Neither wallpaper variant is regenerated or overwritten.

[Relocation validation and fresh implementation checks](../app_bar_supplementary_content_2026-11-07/RELOCATION_VALIDATION.md)
record byte integrity separately from screen acceptance.

[Native scroll viewport anchoring](../native_scroll_viewport_anchoring_2026-11-07/README.md)
owns the approved and implemented idle reverse-resize amendment.
[Implementation and regressions](../native_scroll_viewport_anchoring_2026-11-07/IMPLEMENTATION.md)
record the native owners, fractional-correction producer and broader test failures. It does not reopen the approved focus/handoff contracts. Chat-specific
message-motion acceptance is [recorded here](VIEWPORT_ANCHORING_VALIDATION.md).

[Native Back indicator text and original-size symbol](../app_bar_title_placement_2026-11-07/BACK_INDICATOR_IMPLEMENTATION.md)
owns the approved optional iOS style contract and native correction. Chat owns
[actual integration acceptance](BACK_INDICATOR_VALIDATION.md); earlier count probes
remain historical evidence with unchanged provenance.

## Native text and menu continuation

[Native paragraph configuration and overflow](../native_text_line_limits_2026-11-08/README.md)
owns the approved Text/Text.rich A/C implementation, complete pinned API audit,
independent oracle/native checks and all-mode mounted fixture evidence.
[Native flat-action menu fallback](../native_menu_capability_query_2026-11-08/FALLBACK_DECISION.md)
owns the approved iOS16–17.3 action-sheet branch and its unavailable older-runtime
acceptance. [Chat integration](TEXT_AND_MENU_ACCEPTANCE.md) owns the actual narrow
header, composer/reader preservation, before/after images and current goal status.
