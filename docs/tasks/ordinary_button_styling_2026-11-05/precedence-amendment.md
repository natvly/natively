# Ordinary-button content styling — bounded approval proposal

Status: C1 approved by the owner, 5 November 2026, explicit reply “Approve C1”
to the approval question linking this document. Implementation/acceptance are
recorded separately; approval alone is not passing evidence.

## Decision C1

Amend ADR-0038's accepted 25 October shared-iOS-style precedence, item 3,
only for projected content typography and colors. Currently it explicitly says
shared ButtonStyle/theme do not style a control with IOSButtonStyle, including
when a platform field is null. That rule explains why an explicit shared
textStyle is discarded before either measurement or drawing.

For TextButton/TextButton.icon and other existing native-title/image buttons
using the same resolver, allow ButtonStyle.textStyle, foregroundColor and
iconColor (local before component theme, resolved against current WidgetStates)
to supply content styling even with IOSButtonStyle. Keep the existing isolation
for shared geometry/background/overlay and other fields. Do not change composed
avatar projection restrictions or system-bar-item mapping.

Precedence, highest first:

- Title typography: explicit child Text.style field, resolved ButtonStyle.textStyle,
  existing inherited/default text metrics. IOSButtonStyle has no font property.
- Title color: explicit IOSButtonStyle.foregroundColor, explicit child/run color,
  resolved ButtonStyle.foregroundColor, textStyle/inherited/native color.
- Image color: explicit IOSButtonStyle.foregroundColor, explicit Icon.color,
  resolved ButtonStyle.iconColor, resolved ButtonStyle.foregroundColor, native tint.
- Existing explicit native state-color overrides retain their priority during
  native interaction. Native disabled/highlight transformations remain native.
- Clearing an override recomputes the next source; clearing all shared content
  fields restores existing content/native resolution. No saved previous default.

No constructor, field, ABI, capability, measurement format, native presenter,
renderer, lifecycle mechanism or MenuItemButton contract changes. The existing
immutable configured-button input continues to drive both fitting and drawing.
The separate legacy UIButton image-tint defect is a correction to already-admitted
foreground inheritance and does not depend on C1.

## Required proof

Pinned Flutter oracle for shared style construction, states and content precedence;
Dart projection/request/clearing tests; independent UIKit construction, fitting,
rendered tint and retained-update tests; separate application fixture and actual
input for body and both AppBar slots. Preserve menu, toolbar background/fitting,
contrast and supplemental search grouping/avatar-to-icon corrections.

Existing abstractions inspected: TextButton.styleFrom, _ButtonConfiguration.resolve,
projected Text/Icon Elements, configured measurement context/cache, shared native
configure/updateButton and UIKit Configuration/title-attributes/image setters.
Reason a new abstraction is necessary: none.

Ownership analysis: Dart owns explicit content intent, current callbacks and outer
constraints; Natively resolves/validates one input for measurement and live updates;
UIKit/Android own control fitting, drawing and interaction. Existing ownership is
sufficient; the compatibility precedence rule is the boundary needing approval.
