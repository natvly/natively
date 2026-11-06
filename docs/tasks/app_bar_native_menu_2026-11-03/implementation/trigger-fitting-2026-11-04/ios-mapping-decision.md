# Bounded iOS trigger-fitting decision — F1 rejected

Status: **F1 explicitly rejected by the owner on4 November2026. Do not implement
the intermediate edit menu or request approval for this trade-off again.** The
proposal below remains historical decision provenance, not a pending option.
The Android selector correction
and configured-avatar comparisons can proceed independently. Phase15 stays open.

The settled requirement is that MenuAnchor association alone cannot change an
otherwise equivalent IconButton's idle geometry, surface or native identity.
The Oct26 [filled-hosting correction](../../../stage_3_appbar_evidence/button_hosting_2026-10-25/filled-hosting-consistency.md)
resolved contextual appearance before choosing system UIBarButtonItem versus
configured UIButton. The menu selector bypasses it by forcing configured hosting.

## Concrete incompatibility

The approved D1–D4 mapping uses a configured UIButton on iOS17.4+ so an ordinary
Dart callback may authorize public `performPrimaryAction()`. A simple ordinary
AppBar icon instead uses UIKit's system UIBarButtonItem. UIKit exposes no public
programmatic opener on that item. Assigning `item.menu` for automatic native
activation would bypass the ordinary callback's decision to open or decline.
Configured plain/glass UIButton factories also have different native fitting and
painted surfaces from the system toolbar item; they cannot be declared equivalent.

A disposable independent UIKit reference on the two approved simulators compared
the same UIImage in the same toolbar: system item46.667×36pt, legacy UIButton36×28,
configured plain56.667×35.333; glass44×35.333 on27 and36×35.333 on26.4.
Mini/small presets do not restore the system geometry. These are native fitting
observations, not dimensions to force in production. This probe uses an18pt house
symbol to hold content constant; it does not claim those exact widths for Natively's
default ellipsis. Raw sources/results: `/tmp/natively-menu-geometry-20261104/control`,
`probe27-scene-fixed.xcresult`, `probe264.xcresult`.

## Historical rejected amendment (F1)

1. Remove MenuAnchor from representation selection on iOS as on Android. Existing
   content, appearance, sizing and focus requirements alone choose the native host.
2. Keep simple visible icons as the same system UIBarButtonItem, including adding,
   clearing and updating menu association. Use the **existing** public
   UIEditMenuInteraction path on the actual UINavigationBar for these items.
3. Preserve its existing non-inline wrapper submenu. Opening the application rows
   requires an additional native activation, and placement is bar-relative because
   UIKit does not expose the system item's backing View/rect. No private View lookup,
   synthetic tap, transparent overlay, forced size or fabricated anchor rect.
4. Existing configured icon/avatar triggers retain the approved UIButton flat-menu
   path on17.4+ and actual-button UIEditMenuInteraction fallback on16–17.3. Automatic
   overflow retains its current existing native wrapper path. The previous9...12
   background-owner correction and singleton isolation remain unchanged.
5. Same MenuController commands, native lifecycle observations, current selection
   validation, disabled/null-callback semantics, ABI and public declarations. No new
   renderer, coordinator, protocol or synchronization mechanism.

The materially different configured-button alternative is assessed separately in
[F2](ios-configured-button-alternative.md). It changes the ordinary-button mapping
and is not implemented or approved by this historical proposal.

## Historical approval request — rejected, closed

The rejected request was to approve F1's system-item/native edit-menu mapping, including bar-relative placement
and the extra native wrapper activation for otherwise-simple visible icons on
all supported iOS versions. This changes the accepted native presentation mapping
and must be recorded in ADR-0047 before implementation. It does not change Dart API.

## Historical acceptance plan — no authorization to implement F1

Identical icon/avatar pairs, default/plain/filled/explicit glass, leading/actions,
light/dark, RTL and larger text; native frames plus inspected painted surfaces;
association add/update/clear retains compatible item/control identity and background
ownership. Actual pointer opening/selection/dismissal/reopening, enabled/disabled,
current callbacks once, removal and cancellation. Keep existing native evidence;
16–17.3 actual-runtime checks remain unavailable until an existing approved target
is provided. Do not infer their acceptance from newer simulators.
