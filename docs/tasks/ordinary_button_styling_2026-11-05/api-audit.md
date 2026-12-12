# Bounded API-fidelity recheck — ordinary-button content

Flutter API verified: TextButton/TextButton.icon, their inherited public members,
TextButton.styleFrom and ButtonStyle; relevant Text/Icon precedence and style state
resolution. Flutter baseline: 3.47.2 / Dart 3.13.2,
`d3b14c876900e553bc736ca19295fc09e3853e8e`.

The complete inventory is reused, rather than expanding admission:
[hashed pinned source inventory](../stage_2_text_button_evidence/checks/flutter-api-audit.json),
[complete family/method inventory](../stage_2_button_variants_appbar_dependency_review.md#relevant-methods-and-transitive-style-surface),
and the current [25-field/29-argument classifications](../../API_FIDELITY.md#approved-expansion-verification-boundary).
Historical first-slice classifications in those evidence files are superseded by
the current API_FIDELITY expansion; they are not claims of present omissions.

| Full baseline surface | Current classification |
|---|---|
| TextButton's 12 constructor entries; TextButton.icon's 13 entries | Admitted experimentally through the existing native content grammar, events, focus, states, constraints and clipping. No new entry. |
| enabled | Admitted existing callback semantics; disabled controls do not open a menu. No nativeMenu ordinary-button extension. |
| tooltip; deprecated base iconAlignment | Tooltip deferred to tooltip subsystem; ignored deprecated base field not admitted. The .icon constructor's iconAlignment remains admitted. |
| createState, defaultStyleOf, themeStyleOf, allOrNull, defaultColor, scaledPadding, ButtonStyleButton rendering facade | Not admitted as Flutter implementation facade; Natively Elements/native controls remain owners. |
| ButtonStyle admitted 17 | textStyle, foregroundColor, backgroundColor, overlayColor, padding, minimumSize, fixedSize, maximumSize, alignment, iconColor, iconSize, iconAlignment, side, shape (iOS only), visualDensity, tapTargetSize, enableFeedback. |
| ButtonStyle deferred 2 | mouseCursor (native pointer subsystem), elevation (native elevated-button profile). |
| ButtonStyle not admitted 6 | shadowColor, surfaceTintColor, animationDuration, splashFactory, backgroundBuilder, foregroundBuilder. |
| styleFrom admitted 20 | foregroundColor, backgroundColor, disabledForegroundColor, disabledBackgroundColor, overlayColor, textStyle, padding, minimumSize, fixedSize, maximumSize, alignment, iconColor, disabledIconColor, iconSize, iconAlignment, side, shape (iOS only), visualDensity, tapTargetSize, enableFeedback. |
| styleFrom deferred 3 | enabledMouseCursor, disabledMouseCursor, elevation; named native subsystems above. |
| styleFrom not admitted 6 | shadowColor, surfaceTintColor, animationDuration, splashFactory, backgroundBuilder, foregroundBuilder. |
| ButtonStyle fields/copyWith/merge/equality/hash | Existing admitted fields retained; lerp/Flutter diagnostics deferred to animation/value/diagnostic subsystem. |

IOSButtonStyle is an existing Natively extension, not a Flutter constructor.
It has no invented typography property. Its complete existing field inventory
remains in ADR-0038; C1 changes only precedence for three already-admitted shared
content properties. Native state colors retain priority during native feedback.
Geometry/background/interaction isolation, composed-avatar restrictions and
all availability mappings remain unchanged.

The fresh [oracle](oracle/test/content_test.dart) checks optional styleFrom fields,
font/color state resolution and actual rendered plain/icon TextButton content
through retained updates, child overrides, independent icon colors, disabled
state, clearing and real tester activation. It uses zero Flutter style-animation
duration to isolate settled semantics: the initial retained test encountered a
pinned Flutter TextStyle inherit interpolation assertion, retained in the logs.
No native animation duration or framework contract is changed.

Intentional deviations: UIKit/Material own native typography defaults, fitting,
shape, drawing and feedback; no Flutter-painted Material equivalence. C1's
platform configuration precedence is explicitly Natively-specific. Omitted
native typography/default colors are not assigned Flutter defaults. Menu row
styling is outside this correction. Full Phase 15 acceptance is not claimed.
