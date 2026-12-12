# Configured prominent toolbar background correction — 2026-10-25

## Cause and correction

The owner rejected the dark outer capsule around the prominent configured
TextButton. `sharesBackground = false` separates a bar item from its neighbors;
it does not remove the item's own glass. The configured UIButton already supplies
prominent glass, so the existing projection drew two native backgrounds.

The iOS host now sets `UIBarButtonItem.hidesSharedBackground` for configured
prominentGlass/prominentClearGlass controls. It keeps them in singleton item groups,
because [Apple documents](https://developer.apple.com/documentation/uikit/uibarbuttonitem/hidessharedbackground)
that suppression is ignored in multi-item groups. Clearing prominence resets the
property. System prominent items retain their existing background. Both direct
IOSButtonStyle configuration and the approved text-bearing IOSBarItemStyle mapping
use this same path, with item/control identity retained.

No custom glass, sizing change, capacity allocation, API/ABI change, new state or
interaction mechanism was added. Android and scrolling were not changed.

## Independent regression evidence

Before the correction, the extended existing host test failed six assertions:
the configured controls did not suppress their outer bar background. Expectations
come from the public UIKit property contract, not the Natively resolver. Tests
cover leading/trailing text and image/text, default/explicit fill, direct prominent
and prominent-clear configuration, singleton groups, and clearing without replacing
the item or control. The existing test also covers neighboring system prominence,
menu representation, callback updates and ordinary-item restoration.

| Check rerun for this correction | Result |
| --- | --- |
| Before correction, focused test on iOS 27.0 | 1 test, 6 failures |
| NavigationPageTests, iOS 27.0 | 22 passed, 12.457 s |
| NavigationPageTests, iOS 26.4 | 22 passed, 12.325 s |
| Existing prominent-text real-input flow, iOS 27.0 | 1 passed, 102.048 s |
| Same real-input flow, iOS 26.4 | 1 failed, 56.796 s; details below |

Unchanged Dart/Android paths reuse the scoped passing evidence in the
[two-button report](two-button-followup.md); those suites were not repeated here.
This does not establish a fully green repository or close visual acceptance.

## Ownership and abstractions

Existing abstractions inspected: configured-button factory and input,
prepared bar-item projection, native item groups and existing overflow menu
representation. No new abstraction is necessary; extend that projection.

Dart owns composition, identity, configuration and callback registration.
Natively owns faithful configuration projection. UIKit owns placement,
background rendering, press feedback and overflow. The platform requirement is
one native background for one configured prominent control. Existing ownership
is sufficient; the missing native suppression setting caused the defect.

Flutter API verified: the existing complete audit against pinned Flutter 3.47.2
is reused. No Flutter-like public API changed. Intentional deviations remain the
approved iOS configuration extension and native overflow's menu presentation.

## Artifact and scope boundaries

Raw build/test bundles are local only under
`/tmp/natively-outer-background-20261025/`, not included in Git. Retained excerpts
contain only outcomes; build chatter is omitted. The source manifest identifies
the dirty-checkout source/driver used, rather than claiming HEAD alone was tested.
The owner example changed independently during this run and was preserved, not
restored over. No physical-device operations, staging, commits or pushes.

The earlier unexplained iOS 26.4 extra activation remains recorded in the prior
report; this background correction does not claim to resolve it. Broader hosting
acceptance, older runtime checks and Phase 15 remain open.

## Rendered result and remaining input failure

The iOS 27 screenshot shows image-and-text leading and trailing controls with one
native green capsule each, beside the unchanged system prominent action.
The iOS 26.4 text-only screenshot likewise has no dark outer capsule. These are
representative visual checks, not owner acceptance or exhaustive pixel coverage.

- [iOS 27 image/text, explicit fill](outer-background27-image-fill.png)
- [iOS 26.4 text-only, explicit fill](outer-background264-text-fill.png)

The iOS 27 driver completed both label forms, fills/foreground, plain/restored,
disabled and RTL phases. On iOS 26.4, the text-only five appearance phases reached
5/5/5 activations; the subsequent disable/re-enable and RTL section failed:
expected 6/6/6, observed 5/5/6, with Lead and Add still disabled in the captured
hierarchy. The driver did not reach the image/text portion on that runtime.
This observation does not establish whether the second toggle was delivered,
whether native state restoration failed, or another cause. No callback or
state-handling fix is claimed here. The background assertions passed for both
label forms on both runtimes; complete 26.4 input acceptance remains open.

Retained outcomes: [before](outer-background-before27.excerpt.log),
[native 27](outer-background-native27.excerpt.log),
[native 26.4](outer-background-native264.excerpt.log),
[input 27](outer-background-input27.excerpt.log),
[input 26.4](outer-background-input264.excerpt.log),
[26.4 observed state](outer-background-input264-observation.txt),
[source manifest](outer-background-source-manifest.txt).

## Scope inventory

This correction adds only `hidesSharedBackground` projection for configured
prominent appearances and includes that property in singleton grouping, plus
assertions in the existing navigation-host test. All other dirty host/test hunks
precede this correction. ADR-0038, SUPPORTED_SURFACE, this report, its compact
artifacts, the evidence index and task checkpoint document this correction.
The earlier two-button report is annotated to prevent its old captures from
being mistaken for accepted single-background evidence. No fixture or driver
change was made for this correction. No XCTestDevices clones remain.

## Superseding semantic toolbar correction

[Native toolbar appearance and interaction](toolbar-context-followup.md) supersedes
this background-suppression mapping for semantic text-bearing
`IOSBarItemStyle.prominent` requests. Explicit configured prominent factories retain
the mapping above. The failed iOS 26.4 run remains historical evidence; subsequent
passing runs do not establish its cause.
