# NavigationBar production review

## Source and requirement inventory

The exact source links below were retained in the project's NavigationBar
preimplementation and release records. The linked native APIs and pinned
Flutter source are the authority for the implementation checks. Design
guidance describes behavior to assess, and the release matrix distinguishes
evidence from admission.

| Source | Applicable requirement and native owner | Natively path and evidence |
| --- | --- | --- |
| [Apple Tab Bars HIG](https://developer.apple.com/design/human-interface-guidelines/tab-bars) | Persistent top-level navigation, clear labels, independent retained sections, familiar tab icons, badges for updates, named native Search, and adaptation on iPad. Apple generally recommends avoiding disabled tabs as an app design choice. | Standalone NavigationBar keeps the app's sibling body independent. Paired NavigationShell retains child roots and route stacks. UIKit names and presents native tabs. Compact switches, retained content and paired Search are in the [release checks](phase_15_navigation_bar_release_checks.md). This turn also tests native disabled controls. Adaptive grouped tabs are a separate decision below. |
| [Apple Materials HIG](https://developer.apple.com/design/human-interface-guidelines/materials) | UIKit supplies Liquid Glass chrome, with native legibility, contrast and cross-appearance rendering. | Both iOS paths keep the stock surface and system appearance. Semantic app tint continues through the shared palette. No Android appearance override replaces it. |
| [WWDC25 UIKit adoption](https://developer.apple.com/videos/play/wwdc2025/284/) | Floating tabs, UIKit scroll-edge treatment, optional scroll minimization and bottom accessories, and iPad tab/sidebar adaptivity. | Compact floating chrome and native content scroll edges reuse the UIKit controller. The release matrix tracks options for the remaining native features. |
| [UITabBar](https://developer.apple.com/documentation/uikit/uitabbar), [selectedItem](https://developer.apple.com/documentation/uikit/uitabbar/selecteditem), [UITabBarDelegate](https://developer.apple.com/documentation/uikit/uitabbardelegate) | UIKit selects the independent bar's items. Its delegate sends user intents and silent assignment changes programmatic selection. | Existing standalone adapter keeps native immediate selection, disabled state and application-owned body. Stock and app device checks cover retained selection and reselect. |
| [UITabBarController](https://developer.apple.com/documentation/uikit/uitabbarcontroller), [controller preselection](https://developer.apple.com/documentation/uikit/uitabbarcontrollerdelegate/tabbarcontroller(_:shouldselect:)), [tab preselection](https://developer.apple.com/documentation/uikit/uitabbarcontrollerdelegate/tabbarcontroller(_:shouldselecttab:)) | UIKit contains child controllers and queries the delegate for user selection. | Dart accepts or vetoes through its callback. UIKit performs the applied selection and transitions. Existing Phase 14 owners continue handling Back and retention. |
| [UITab](https://developer.apple.com/documentation/uikit/uitab), [UITabBarItem](https://developer.apple.com/documentation/uikit/uitabbaritem), [UISearchTab](https://developer.apple.com/documentation/uikit/uisearchtab), [automatic Search](https://developer.apple.com/documentation/uikit/uisearchtab/automaticallyactivatessearch) | Public identifiers, images, selected images, disabled state, badge values and a controller-owned Search role. | UIKit item handles remain stable on compatible updates. Older controller paths use UITabBarItem. iOS 26.0 uses its existing committed selected-image projection on the Search configuration. Older iOS and Android use the ordinary Search destination. |
| [Safe-area insets](https://developer.apple.com/documentation/uikit/uiview/safeareainsets), [route appearance](https://developer.apple.com/documentation/uikit/uiviewcontroller/viewisappearing(_:)), [scene activation](https://developer.apple.com/documentation/uikit/uiscene/didactivatenotification) | Measure the visible native presentation. Native viewport attachment and activation govern first-mount geometry. | Existing scene/viewport publication and Search dismissal logic provide real route geometry. See the [Search evidence](phase_15_navigation_bar_release_checks.md#paired-search-implementation-checks). |
| [UIKit transition coordinator](https://developer.apple.com/documentation/uikit/uiviewcontroller/transitioncoordinator), [presented controller](https://developer.apple.com/documentation/uikit/uiviewcontroller/presentedviewcontroller) | UIKit owns interactive navigation and presentations. | Prior matched held, cancelled and completed root-pop checks show native outcomes for both bar modes. [Interactive Back evidence](indexed_stack_2026-11-19/branch-appbars.md#root-push-and-interactive-back) |
| [Apple accessibility testing](https://developer.apple.com/documentation/accessibility/performing-accessibility-testing-for-your-app) | Check names, focus, selection and real assistive technology. | XCTest exposes titles, selected state and activation outcomes. Its disabled reporting and spoken badge semantics have separate limits. |
| [Google Material 3 navigation bar](https://m3.material.io/components/navigation-bar/overview), [pinned MDC 1.14.0 guide](https://github.com/material-components/material-components-android/blob/1.14.0/docs/components/BottomNavigation.md), [NavigationBarView API](https://developer.android.com/reference/com/google/android/material/navigation/NavigationBarView) | A shorter Expressive row, adaptive inline labels, native item states, label modes, ripple, indicator, tint, elevation, native badges, and accessibility names. | Android uses the existing BottomNavigationView and Expressive resources in both modes. App commitment controls selection. This turn tests label modes, availability and scoped appearance. Earlier compact and wide evidence is retained in the [Android follow-up](phase_15_android_standalone_chrome_followup.md). |
| [Compose ShortNavigationBar](https://developer.android.com/reference/kotlin/androidx/compose/material3/ShortNavigationBar.composable) | Alternative native Android toolkit with adaptive Expressive navigation. | The pinned Views component already owns the admitted mapping. No second renderer or dependency is needed. |
| [Android edge-to-edge](https://developer.android.com/develop/ui/views/layout/edge-to-edge) | System gestures overlay the bar surface, while selection targets avoid the unsafe strip. | App-owned standalone layout reserves its effective local inset once inside the native bar. Paired MDC retains its window listener. [Stock light and dark comparison](phase_15_android_standalone_chrome_followup.md#bottom-edge) |
| [Pinned native item tooltip](https://github.com/material-components/material-components-android/blob/1.14.0/lib/java/com/google/android/material/navigation/NavigationBarItemView.java), [Android native badges](https://developer.android.com/reference/com/google/android/material/badge/BadgeDrawable) | MDC applies item titles as default tooltips and supports numberless, numeric and text badges. | Android passes tooltip declarations to the actual native item and clears the empty form after Material initializes it. String, dot and removal use the existing native item badges. |

## Complete pinned Flutter API audit

Flutter 3.47.2 and Dart 3.13.2 were verified at framework revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`. Every baseline bar property is
also a constructor parameter except inherited Widget behavior. The Flutter
shape is a baseline only where the native mapping is stated. [NavigationBar
and NavigationDestination source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/navigation_bar.dart)

| Flutter field | Pinned default | Natively classification |
| --- | --- | --- |
| `key` | Null | Admitted ordinary Widget identity. Paired branch keys and selection retain their established contract. |
| `destinations` | Required list of at least two | Admitted two through five valid destination declarations. Arbitrary Widget slots and additional desktop/overflow labels need another native mapping. |
| `selectedIndex` | 0 | Admitted. Standalone UIKit owns immediate user selection. Android and the paired controller use app commitment. |
| `onDestinationSelected` | Null | Admitted. A tap or reselect emits one intent when enabled. Programmatic assignment emits none. |
| `animationDuration` | Effective 500 ms | Outside admission. UIKit and MDC own the activation motion. No per-transition native duration option with matching semantics was identified. |
| `backgroundColor` | Theme, then Material 3 surfaceContainer | Admitted Android tint using the retained MDC view. App palette and current native appearance provide defaults. UIKit keeps its system surface. |
| `elevation` | Theme, then Material 3 3 dp | Admitted as native Android elevation. UIKit keeps native depth and material. |
| `shadowColor` | Theme, then transparent | Deferred to native bar appearance review. Android API 28 exposes outline shadow colors, with an older-runtime default and distinct native shadow semantics. UIKit exposes a bar appearance separator/shadow for older designs, while glass owns the new shadow. |
| `surfaceTintColor` | Theme, then transparent in Material 3 | Outside admission. Flutter's explicit elevation tint overlay has no equivalent per-bar UIKit mapping. Android MaterialShapeDrawable uses its theme elevation overlay. |
| `indicatorColor` | Theme, then Material 3 secondaryContainer | Admitted Android active indicator color. UIKit keeps the system selection surface. |
| `indicatorShape` | Theme, then Material 3 StadiumBorder | Deferred to native indicator geometry. MDC accepts a ShapeAppearanceModel. UIKit's selection indicator image is a replacement surface, and the full Flutter ShapeBorder family has no verified Natively mapping. |
| `height` | Theme, then 80 | Admitted standalone Android preferred content height, respecting Material's measured minimum and parent constraints. Paired geometry and UIKit retain their existing native policies. |
| `labelBehavior` | Theme, then alwaysShow | Admitted Android alwaysShow, alwaysHide and onlyShowSelected. Null preserves MDC automatic behavior. UIKit preserves native label policy and accessibility names. |
| `overlayColor` | Theme, then InkWell's Material state colors | Deferred to native Android interaction appearance. MDC provides a ripple ColorStateList. UIKit owns focus, press and accent treatment. |
| `labelTextStyle` | Theme, then Material 3 labelMedium with onSurface (selected), onSurfaceVariant (ordinary) or onSurfaceVariant at 38% (disabled) | Deferred to native typography. MDC accepts active/inactive resource styles and color states. Arbitrary Dart font metrics and per-state fitting require a defined mapping. |
| `labelPadding` | Theme, then 4 logical pixels of top padding | Outside admission. MDC bar paddings and icon spacing configure different native geometry. UIKit controls its label placement. |
| `maintainBottomViewPadding` | False | Admitted standalone Android using local MediaQuery.viewPadding when requested. Effective local padding remains the default. Paired and UIKit viewports keep native keyboard/inset policy. |

| Flutter destination field | Pinned default | Natively classification |
| --- | --- | --- |
| `key` | Null | Admitted ordinary Widget declaration. Native item identity follows the retained slot. |
| `icon` | Required Widget | Admitted default-styled adaptive Material font glyph and SF Symbol. Arbitrary composed widgets, independent per-item icon metrics and non-native rendering are outside the admitted form. |
| `selectedIcon` | Null reuses the ordinary icon | Admitted with the same native constraints, including iOS 26.0 committed-image fallback and UIKit's reserved Search role appearance. |
| `label` | Required String | Admitted nonempty label for native title and accessible name. |
| `tooltip` | Null uses label, empty suppresses | Admitted Android with the pinned distinctions. UIKit retains current native behavior and naming. |
| `enabled` | True | Admitted in both modes, including the ordinary Search fallback. User attempts are gated. Programmatic selection and the active branch remain valid when disabled. |

Flutter's `NavigationBarTheme` takes `key`, required `data` and required
`child`, exposes `data`, and offers `of`, `wrap` and inherited update
notification. Natively admits these contracts for the scoped subset.
All pinned `NavigationBarThemeData` fields default to null. Its `height`,
`backgroundColor`, `elevation`, `indicatorColor` and `labelBehavior` are
admitted as above. `shadowColor`, `surfaceTintColor`, `indicatorShape`,
`labelTextStyle`, `overlayColor` and `labelPadding` follow the corresponding
decisions above. `iconTheme` is deferred to native icon appearance. MDC has
bar-level size and stateful tint. The pinned Material 3 default is 24 logical
pixels with onSecondaryContainer when selected, onSurfaceVariant otherwise,
and onSurfaceVariant at 38% when disabled. Arbitrary per-state size and iOS
item layout require a defined native boundary. Admitted data supports value
equality, hashing and `copyWith`. Flutter's interpolated theme `lerp` and
diagnostic properties are outside this native appearance slice.
[Pinned theme source](https://github.com/flutter/flutter/blob/d3b14c876900e553bc736ca19295fc09e3853e8e/packages/flutter/lib/src/material/navigation_bar_theme.dart)

Flutter does not declare a NavigationDestination badge property. It can
compose the Flutter Badge widget in its arbitrary icon slot. Native tab
badges use existing native item overlays. The admitted Natively extension
maps null to removal, an empty string to a dot and all other strings to
native text, including the distinction between `'4'` and `'04'`. This also
applies to the genuine UIKit Search item. UIKit owns its clipping and the
tested accessibility title remains “Search”.

## Remaining release decisions

| Behavior | Native owner and available path | Acceptance and decision |
| --- | --- | --- |
| iPhone minimize on scroll | iOS 26+ UITabBarController `tabBarMinimizeBehavior`. Possible paired-only option can reuse the controller's scroll owner. | Current paired mode pins visibility. An optional mapping needs approval for paired viewport guarantees, verified native scroll attachment and iOS 16–25 default behavior. Standalone has no native route scroll owner. |
| Bottom accessory | iOS 26+ `UITabAccessory` and `bottomAccessory`. UIKit adapts the accessory inline as the tab bar minimizes. | A distinct paired UIKit content slot needs ownership, attachment, focus, metrics and version fallback approval. Android has no corresponding slot on the existing BottomNavigationView. |
| iPad tab/sidebar adaptation | UIKit UITabBarController automatic placement, UITabGroup and UITab placement. | Native placement on iPad needs direct device evidence. Group declaration, user customization, visibility and reassociation are separate branch identity decisions. |
| Adaptive Android geometry | Material Expressive resource width and the retained BottomNavigationView. Window-size-class rail/drawer swaps use another native container. | Compact/expanded item presentation is an existing release requirement. Switching to another component and destination model is outside this bar's declaration. |
| Accessibility and input | Native selectors own focus and event dispatch. App controls own branch state. | Real taps, reselect, disabled states and accessibility-tree evidence are recorded below. Spoken VoiceOver/TalkBack, native keyboard actions and older-runtime confirmation remain distinct release gates. |
| Route retention and Back | Existing native navigation, UIKit gestures and AndroidX Back. | Prior matched Back evidence applies to unchanged navigation ownership. Recheck retained state and callback order after chrome changes. |

## Implementation ownership

Existing abstractions inspected include the standalone native control and
configured measurement, the paired tab shell, their UIKit and Material
adapters, the inherited control theme pattern, and the negotiated host
capability lookup. The public scoped theme expresses bar defaults without
changing the application palette. No new native view type, transport,
mutation opcode, or selection coordinator is needed.

Dart owns declarations, selected branch commitment, and local standalone
Android inset inputs. Natively validates and projects the declaration,
retains native item identity, and forwards user intent. UIKit and Material
own item layout, immediate standalone UIKit selection, native labels and
tooltips, press behavior, badges and their accessibility presentation. An
active route's accessibility and Back belong to the native presentation
owner. Native route and chrome events continue to arrive through the
existing pipeline.

## Verification on the approved devices

| Area | Evidence |
| --- | --- |
| Dart suites | 1,817 tests across natively_widgets, natively and natively_ffi. Tests cover inset precedence, measurement/wire negotiation, retained identity, paired Search capability and disabled-intent rejection. |
| Native host | 80 SwiftPM tests. Two iOS 26.4 UIKit host tests verified strict options decoding and preserved native bar item, selected state and callback count through badge updates and removal. Focused Android Robolectric tests exercised malformed options, Material label/tooltip restoration, styling and badge identity. |
| iPhone 17e, iOS 26.4 | Standalone and paired real taps, reselection, disabled-current retention, disabled-inactive rejection, programmatic selection, retained content, and physical RTL reversal/restoration. UIKit reported the selected disabled item enabled in XCTest, including stock. Accessibility title and native activation were inspected independently. |
| Genuine UIKit Search | Stock compact Search painted dot, count and text. UIKit clipped the dot in the magnifier. The delivered app displayed `New` and cleared it on the existing item. The native tree title remained “Search”. Disabled Search emitted no intent and left the keyboard closed. Re-enabled Search opened the native keyboard and typing `tea` produced the configured result. RTL moved its frame origin from x307 to x21 without changing the title. |
| Android API 37, Pixel 9 Pro Fold | Real Material label modes and disabled selection in both modes. The selected destination retained badge dot, `4`, `04` and clearing with zero destination callbacks. The native tree used “First tab, New notification”, “First tab, 4”, “First tab, 04” and “First tab” respectively. |
| Android appearance and layout | Both Material modes restored current colors on clearing. Sampled bottom-surface colors were `#F3EDF7` light, `#156052` scoped, `#733427` explicit through dark changes and `#211F26` after clearing in dark. Standalone height shifted the observed target to y1879–2035 from y1918–2074. The same tested paired customization preserved its target range. |
| Android direction | In both isolated routes, the first item moved from x519–1038 to x1038–1557 in RTL and back on restoration. A physical RTL tap selected the second pane with one intent, and physical LTR selection returned to the first with two total. |
| Android tooltips | Physical long presses showed “Open first section” for custom text and “First tab” when restored to the title fallback. An empty tooltip produced no popup in either mode. |
| Android keyboard | Standalone Shift-Tab focused the second Material destination, and Enter selected it with one callback. The real IME opened and Back dismissed it with both standalone padding settings. The editor retained its entered text. Independent Dart geometry verifies the local inset value used in each mode. |

### Android covered-route comparison

A normal push placed the paired route above the standalone route with
its root counter at 1. UiAutomation with touch exploration confirmed
that the active native controls took accessibility focus. The default
tree excluded the covered counter and a stale normal node rejected
focus and click. With Android's opt-in flag to include non-important
views, the old node still appeared and gained accessibility focus.
Its click returned success at the Android API boundary but did not
increment the covered counter. Back restored count 1 and an actual
accessibility click incremented it to 2. Stock AndroidX
`replace().addToBackStack()` excluded its old counter even with the flag
enabled. [Android accessibility flag documentation](https://developer.android.com/reference/android/accessibilityservice/AccessibilityServiceInfo#FLAG_INCLUDE_NOT_IMPORTANT_VIEWS)
[AndroidX transaction guidance](https://developer.android.com/guide/fragments/transactions)

Two alternatives were tested in disposable builds. Overriding the route
container's accessibility-child enumeration hid fresh raw queries. A
cached raw node still took native accessibility focus and returned success
from the Android click API. Future queries and actions therefore require
separate checks. Android resolves an action's target by view ID and checks
the real view and ancestor visibility.
[Android action dispatch source](https://github.com/aosp-mirror/platform_frameworks_base/blob/master/core/java/android/view/AccessibilityInteractionController.java)
[ViewGroup accessibility API](https://developer.android.com/reference/android/view/ViewGroup#addChildrenForAccessibility(java.util.ArrayList%3Candroid.view.View%3E))

Adding plain Fragment hide/show eliminated settled raw reachability and
restored focus, action, and retained state on Back. The production forward
frame test passed on the baseline and failed on this candidate. AndroidX
Fragment 1.9.1 pairs the standard open transition with an outgoing fade
when a hide operation exists. The fade ends while the incoming effect is
still scaling to full coverage. This candidate also passed the maintained
predictive Back callback and state test. Forward drawing remains a
separate requirement. [Fragment transaction API](https://developer.android.com/reference/androidx/fragment/app/FragmentTransaction)
[Existing forward-drawing contract](phase_14_navigation.md)

A second scratch hide/show used the public Fragment animator hook for a
stationary predecessor, deriving the no-op duration from the paired
stock AndroidX animator. The incoming and outgoing foreground transitions
kept their native resources. In the geometry-aware forward test, eight
pre-draw samples observed an actual drawable predecessor until the
incoming view was opaque, at unit scale, covering the full viewport, and
natively resumed. The predecessor was hidden in both sampled post-resume
frames. A PixelCopy sample independently read the predecessor color
`#E2A463` and then the incoming white. Actual predictive cancellation and
completion each exposed the same predecessor at alpha and scale 1 during
the held gesture. Cancellation returned it to hidden, and completion
restored the same native Home control. Settled raw and cached nodes both
rejected focus and click, and Back restored focus and accepted a semantic
click at the original retained counter value. [Fragment animator hook](https://developer.android.com/reference/androidx/fragment/app/Fragment#onCreateAnimator(int,boolean,int))

These were architecture probes. Phase 14 previously recorded that the
outgoing page stays drawable “while covered”. The acceptance record
explains the requirement in terms of the postponed or entering page and
specifies the real presenter must remain drawable during the transition.
Admission of narrower visibility for a settled opaque page requires an
explicit ADR clarification. Translucent presentations preserve their
drawable predecessor throughout their active presentation.
[Phase 14 ordinary navigation gate](phase_14_navigation.md)
[Forward traversal and translucent presenter evidence](phase_14b_scoped_retirement_acceptance.md)

The same geometry-aware regression rejected plain hide. Two partial
coverage frames showed the predecessor at alpha zero while the incoming
page remained at scales 0.980 and 0.999. The stationary candidate also passed
a root-to-two-page staged reconciliation. Both opaque predecessors were
absent from the raw tree, cached actions failed, and successive Android Back
actions restored the intermediate page and the original focused counter.
The same full-screen modal and Material sheet test passed on the baseline
and the stationary candidate. Each preserved the real shown presenter at
alpha 1 and Back restored the retained counter. The intentionally broken build and layout fixtures initially stalled
before rollback on the baseline and on the visibility candidate.
Directly delivering the correlated failure to the native owner restored
the same resumed, visible presenter but left the Dart operation pending.

### Routed preparation rollback

The shared Dart recovery predicate required identical entry wrappers.
Normal Router reconciliation builds a new wrapper for a retained route
with the same lifetime and presentation IDs. On both ordinary and paired
fixtures the old predicate rejected that wrapper at generation 1 before
creating a native failure command. The approved correction compares its
lifetime and presentation IDs. Topology, kind, generation, active-phase
and duplicate checks remain in the existing predicate.

In the corrected ordinary and paired fixtures this produced one
correlated failure request per failed push. AndroidX removed the prepared
entry and reported the retained presenter. Dart consumed the rolled-back
outcome and sent the command-only acknowledgement. The ordinary route
restored its counter at 1, accepted accessibility focus and a semantic
click to 2, then accepted a healthy push and system Back. In the paired
fixture, two failed root pushes left the actual selected Settings detail
and its retained counter in place. The restored action and subsequent
healthy root push and Back passed. The new Dart cases cover a rebuilt
matching presenter, a different presenter, duplicate failure, an old
presentation and a retry without metrics. These results exercise the
corrected identity predicate and the baseline Fragment visibility.

### Verification of the adopted Android route change

The owner approved the opaque-settlement clarification in
[ADR-0023](../adr/0023-native-navigation-and-routing.md#settled-opaque-android-predecessors--owner-approved-19-november-2026).
On Fold API 37, the production tree passed the real forward traversal,
fresh and cached accessibility actions, real predictive cancel/commit,
staged two-page reconciliation, and both ordinary and paired preparation
rollback. The fresh/cached accessibility and predictive page tests passed
with the system animator duration set to zero. They used the same retained
native presenter and the real AndroidX Back owner. Full-screen modal
native Back, Material sheet presenter identity, and Material sheet drag
also passed. The Material sheet predictive-cancellation harness failed
at the same cancellation assertion with and without this route change.
Sheet predictive cancellation remains open in this environment.

## Scope of release acceptance

The implemented surface is experimental. The release record covers
paired and standalone mode and minimization, native Search in both
compositions, regular and narrow iPad windows, and Android routed
branch retention and Back on API 24 and 37. The iOS narrow-window edge
behavior was compared directly with UIKit. Android API 24 also exercised
directional keyboard activation and Tab traversal in the retained
standalone fixture. Spoken VoiceOver and TalkBack, other keyboard
configurations and broader runtime coverage still have open checks.
[Prior matrix and device scope](phase_15_navigation_bar_release_checks.md)

**Deferred.** Android native shadow, indicator geometry, ripple states,
label typography and icon styling require separate mappings. Grouped
routes, the compact destination subset, UIKit customization and additional
scoped appearance have individual admission decisions. Mounted branch
insertion, reorder and router-driven switching remain separate work.
[Apple and Material API inventory](phase_15_ios_navigation_bar_api_proposal_2026-11-20.md)

**Outside admission.** Arbitrary destination widgets, Flutter-controlled
motion duration, per-bar Flutter surface-tint overlays, and Flutter label
padding have no admitted mapping. UIKit keeps system labels, titles,
appearance and keyboard geometry.

The admitted iOS 26+ standalone Search launcher keeps the app-owned
IndexedStack and root navigation controller. Earlier iOS, Android and
hosts without that capability use the ordinary app-owned destination.
[Detached Search release checks](phase_15_navigation_bar_release_checks.md#standalone-production-controller-and-sidebar)
