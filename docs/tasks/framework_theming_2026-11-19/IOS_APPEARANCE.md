# iOS appearance follow-up

19–20 November 2026. Scoped to the existing iOS host environment and native
AppBar appearance mapping. Status-bar investigation required no additional
production change. Concurrent navigation work owns origin-header visibility
during detached Search.

## Changes and ownership

The host now observes `UITraitUserInterfaceStyle` on the same root UIView
whose traits `sampleEnvironment` reads (iOS 17+). A controller's earlier
trait callback can still see the root view's old value. The existing event
path now receives the root's changed value without requiring incidental
layout, keyboard activity, or polling. Reset/root replacement unregisters
the observation. The existing older-runtime callbacks remain; iOS 16 was
not exercised in this follow-up.

The retained AppBar adopts declared brightness only for a complete semantic
ColorScheme. Explicit/projected title colors retain precedence. Clearing a
scheme or showing an unthemed/accent-only route restores unspecified native
appearance. The page, navigation controller and window are not overridden.
An attempted default foreground override for accent-only themes was withdrawn:
it produced white text on an ordinary light native page because accent-only
ThemeData does not declare that page's surface. Background-only declarations
do not admit a new inferred contrast policy either.

Existing abstractions inspected:
- `NativelyIosHost.sampleEnvironment`, environment observation and reset.
- Runner controller trait/layout callbacks and the existing environment event.
- `NativelyThemePalette`, route AppBar attributes and `applyChrome`.
- Detached Search tab containment and the route's Search chrome ownership.

Reason a new abstraction is necessary:
- None. Existing environment observation and route appearance owners suffice.

Ownership analysis:
- Dart owns ThemeMode, ThemeData and the inherited public theme.
- Natively owns sampling/publishing host environment and mapping declared
  semantic roles onto retained native controls.
- Native platform owns trait propagation, dynamic colors, native Search,
  keyboard and presentation transitions.

Platform requirement being satisfied:
- Observe the traits actually used by the environment sample, after they
  change; scope appearance overrides to the control whose surface is mapped.

Why existing ownership is insufficient:
- Controller notification timing did not guarantee updated root-view traits.
  AppBar brightness alone cannot establish an undeclared ancestor surface.

## Evidence

On the approved existing iPhone 17, iOS 26.4
(`8D536F6A-00FF-469D-A1C6-6E1C9BA6D858`), a diagnostic fixture recorded
controller/window dark traits while the root remained light at the callback,
and the inverse on return. That fixture sometimes recovered during later
layout; it does not establish that every system transition previously failed.

`testRootAppearancePublishesFromViewWithoutIncidentalLayout` failed before
the change with a dark root and stale light host snapshot, then passed after
the change. It changes root traits without a layout pass and also checks reset
unregisters the observer.

`testAppBarSchemeAndAccentAppearanceApplyAndClear` verifies full-scheme style,
legacy defaults, explicit foreground precedence, clearing, return and retained
bar/item identity. Its explicit `willShow` invocation tests appearance
callbacks, not a real gesture or publication transaction. The two focused
native tests passed with zero failures.

The final Chat-based scratch fixture, without diagnostic polling or Runner
logging, passed four XCTest cases: ordinary system light/dark/light; active
Search system light/dark/light with legacy and full schemes; and explicit
dark/light ordinary AppBar with both scheme choices. Search retained `garden`,
accepted another character and returned through native Close. Visual inspection
confirmed readable legacy black title on native white and semantic light title
on the full-scheme dark surface under a light system. This is scoped runtime
evidence, not older-iOS or complete framework acceptance.

The ordinary explicit-mode check also passed under a dark system. Legacy
accent-only retained a readable light title on native dark even for explicit
app light; a full light scheme adopted its semantic light surface/dark title.
The initial scratch mode button read a global value without owning rebuild
state, so system-dark to explicit-dark left its label stale despite identical
effective theme. Making that disposable QA control Stateful fixed the test
harness; no framework rebuild contract was changed to force redundant updates.

## Status-bar investigation, not acceptance

A UIKit-only full containment probe reproduced white status glyphs against
forced-light Search under a dark window. Setting Search's
`modalPresentationCapturesStatusBarAppearance` alone did not fix that chain.
Forwarding custom-container status ownership alone also failed; forwarding
the outer navigation controller to its visible controller as well produced
readable black glyphs. This is evidence about containment, not approval for
unconditional production forwarding. Ordinary standalone tab panes do not
own the Dart body and cannot become its status-style authority by default.

That earlier probe was unmatched to the current application containment.
The latest Chat-based fixture, rebuilt with the current origin-header hiding,
does not reproduce the contrast failure on iPhone in either system setting,
with explicit dark/light and both legacy/full schemes. Current regular portrait
iPad also shows readable native glyphs. No status-bar forwarding was added.
This evidence does not isolate header hiding as the sole cause of recovery.

The coordinator held the [candidate proposal](STATUS_BAR_PROPOSAL.md), directing
that architecture be reopened only for a reproducible visible failure. No
public `systemOverlayStyle` API is admitted by this investigation. The finding
is closed as **not reproduced on the current tested builds**, not as universal
status-bar acceptance. Compact iPad, multiple windows, interactive cancellation
and older runtimes were not accepted by this follow-up.

The diagnostic stock matrices exercised inverse/default appearance, ordinary
route, active Search, Close, push and sheet for baseline and conditional native
forwarding. Neither matrix established a visible benefit from the candidate.
They are supporting investigation, not production conformance evidence.

Current compact evidence (left to right: legacy dark/light, full scheme dark/light):

- [iPhone, system dark](ios_appearance_evidence/iphone-system-dark.jpg)
- [iPhone, system light](ios_appearance_evidence/iphone-system-light.jpg)
- [Ordinary page, system dark](ios_appearance_evidence/ordinary-system-dark.jpg)
- [iPad, system dark](ios_appearance_evidence/ipad-system-dark.jpg)
- [iPad, system light](ios_appearance_evidence/ipad-system-light.jpg)

The current-build confirmation comprised two focused native tests and nine
successful UI test executions: four initial runtime cases, one ordinary
dark-system case, and four Search appearance runs across the two devices and
two system settings. Both devices used iOS 26.4. The iPad was the approved
existing mini (A17 Pro), `7B8D573C-E4FE-4DCF-B551-9BF7009AEC3C`.
Failed fixture-selector runs and a zero-test Xcode result are excluded.

## Cleanup and remaining scope

Raw result bundles, screenshots/recordings and disposable fixture/UI/native
build directories were removed after compact evidence was exported. No
Instruments trace was created. Probe apps and the dedicated test runner were
uninstalled from both devices. No probe/test loop remained. The iPad's light
appearance was restored and it was shut down; the iPhone returned to light
appearance and its previously installed ordinary Chat app was launched. That
handoff launch is not a new build acceptance claim.

Deferred: older-iOS observer validation and broader theme/control acceptance;
compact-iPad, multi-window and transition-specific status evidence if a current
visible failure reopens the finding.

Not admitted: a new status-overlay public API, unconditional controller-chain
forwarding, or inferred foreground policy for arbitrary legacy backgrounds.

Flutter API verified: no new public API; existing ThemeData/ColorScheme audit
and classifications remain applicable.

Flutter baseline: Flutter 3.47.2, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`.

Intentional deviations: native UIKit appearance and interaction ownership;
accent-only themes do not imply a full page palette. Status-bar styling remains
deferred to its window/environment owner, as recorded in API_FIDELITY.md.

## References

- [Apple trait registration](https://developer.apple.com/documentation/uikit/uitraitchangeobservable-67e94/registerfortraitchanges(_:handler:))
- [Apple view appearance scope](https://developer.apple.com/documentation/uikit/uiview/overrideuserinterfacestyle)
- [Apple container status-bar owner](https://developer.apple.com/documentation/uikit/uiviewcontroller/childforstatusbarstyle)
- [ADR-0054 appearance scope](../../adr/0054-semantic-native-color-schemes.md#ios-appbar-appearance-scope)
