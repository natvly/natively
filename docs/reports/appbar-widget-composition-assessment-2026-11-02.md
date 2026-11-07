# Broader AppBar composition — initial assessment

Status: informational proposal, not API admission or implementation approval.
Prepared after checkpoint d8bf40b. No framework behavior changed for this assessment.

Follow-up: [target composition scope recorded on 2026-11-03](appbar-widget-composition-scope-2026-11-03.md).
The leading-placement gaps below describe this assessment's historical snapshot;
the follow-up links the subsequent Android leading and overflow corrections.

## Finding

AppBar already accepts Widget-typed leading/title/subtitle and a Widget list for
actions. Its projection nevertheless requires configured-button elements for
leading/actions and plain Text for title/subtitle (app_bar.dart). Removing these
checks alone would leave measurement, native hosting, event routing and overflow
without a contract for the new content.

The useful goal is reusable hosting of supported native-backed widget subtrees,
not a special Avatar exception or another permanent constructor whitelist.
Existing DecoratedBox/DecorationImage and ClipOval provide image and clipping
building blocks; this assessment does not claim an existing CircleAvatar API.

## Slot assessment

| Slot | Direction to assess | Unresolved contract |
| --- | --- | --- |
| Actions | Native custom-view/action-view hosting of bounded composed subtrees, including an avatar or avatar action | Fitting, accessibility and overflow semantics for non-button or multiple-interaction content |
| Leading | Preserve one composed widget and automatic navigation precedence | Android native navigation slot is icon-only; current hosted leading placement defect must not be inherited or hidden |
| Compact title | Optional custom title composition, such as avatar plus name | Native title/subtitle behavior versus custom content, available width, RTL and search coexistence |
| Expanded title | Separate explicit assessment | Do not promise native large-title animation for arbitrary composed content |

UIKit exposes titleView and custom bar item views. Android Toolbar exposes custom
views and menu action views, but a custom START child is not its navigation slot.
The independent repository evidence in ADR-0041 already establishes the leading
ordering issue. The owner declined losing fill/text to use the icon-only slot;
that decision remains binding. Platform hosting APIs are an implementation path,
not proof of complete cross-platform semantics.

## Required proposal before implementation

1. Reuse mounted elements, native descendants, existing layout and reconciliation.
   Define finite constraints supplied to a subtree, its measured extent returned
   to toolbar hosting, and invalidation when content or text scale changes.
2. Dart owns composition and internal structural layout. Natively associates the
   existing subtree with the native slot and validates publication. UIKit/MDC own
   toolbar placement, surface treatment and native interaction. No second renderer.
3. Preserve developer styling; omitted platform-owned properties remain native
   defaults. Do not automatically turn an avatar into a button or add glass.
4. Distinguish decorative content from an actionable avatar. Specify accessible
   names, focus, disabled state, hit targets and overflow. Never silently drop an
   essential action when a custom view is hidden by native overflow.
5. Specify identity, keys, theme changes, async image updates, removal and teardown.
6. Resolve Android leading explicitly, using the existing native evidence first.
   If a different representation is necessary, state the native-default tradeoff
   and seek a scoped ADR decision. Do not revive declined option A automatically.
7. Audit the full touched AppBar surface against the pinned Flutter baseline;
   define runtime fallbacks and capability/transport changes only if necessary.

Acceptance should cover avatar-only, avatar plus text, and a composed interactive
control in each admitted slot, with narrow widths, RTL, large text, light/dark,
search, collapse, overflow and retained updates on both platforms. Independent
native references must establish mappings before integration acceptance.

## Existing abstractions inspected

- AppBar contents mounting and configured-button/title projection.
- UIKit UIBarButtonItem.customView and Android MenuItem.actionView hosting.
- Existing measurement, native event and reconciliation paths.
- DecoratedBox image projection and ClipOval.
- ADR-0041 custom leading investigation and declined alternatives.

Reason a new abstraction is necessary: not established. Extend existing hosting
where possible; a generalized subtree contract still requires design and approval.
No new widget, bridge, coordinator or wire field is proposed as a foregone conclusion.

## Sources

- packages/natively_widgets/lib/src/app_bar.dart
- packages/natively_widgets/lib/src/decorated_box.dart
- packages/natively_widgets/lib/src/clip_widgets.dart
- docs/adr/0041-appbar-leading-and-native-up-navigation.md
- https://developer.apple.com/documentation/uikit/uinavigationitem/titleview
- https://developer.apple.com/documentation/UIKit/customizing-your-app-s-navigation-bar
- https://developer.android.com/reference/androidx/appcompat/widget/Toolbar

This is a code and contract assessment. No new native probes or visual acceptance
were run. The next deliverable is a concrete shared-hosting ADR, including Android
leading feasibility, rather than immediate production support claims.
