# Advertised button mapping regression — 2026-10-23

The iOS host advertised content ABI 10 / mapping 8, but configured mutation
properties admitted only mappings through 7. This rejected ordinary configured
TextButtons and IconButtons before publication. The shared advertised ABI now
also defines the property-validator ceiling and the wire-dispatch ceiling.
Feature minimums are unchanged; mapping 9 and wire 11 remain rejected.

## Audit and guard coverage

Existing abstractions inspected: `NativelyMeasurementHost.buttonConfiguration`,
`barItemConfiguration`, `measureButtons`, `measure`, and the host's mutation
preparation path. No new abstraction was needed: one shared constant and its
derived mapping ceiling suffice. No ownership, rendering or ABI shape changes.

The new mutation test obtains the mapping from the real exported ABI, admits
both text and symbol buttons, then rejects mapping + 1 without committing an
unrelated title update or replacing either native button. The configured-button
and standalone-symbol wire tests use that same exported version and reject its
next mapping and next wire version. These boundary tests guard against future
advertisement/validator drift.

Hosted AppBar items have a separate resource-property contract: they do not
carry buttonMappingVersion. The existing full-suite managed navigation test
`testKeyedAppBarGroupsRetainItemsAndRejectConflictingBatches` exercises actual
bar-item mutations and compares against independent UIKit. The new live fixture
also exercises a hosted symbol action through the current Dart/native path.

Android advertises content ABI 5 / mapping 3 and admits that ceiling. It is
unaffected and unchanged.

## Validation

- iOS 27.0, iPhone 18 Pro Max, 394B2939-328F-412D-9199-74C45E9164E6:
  full suite 142 tests, 1 skipped, 0 failures ([excerpt](ios27.excerpt.log)).
- Dart: natively_widgets 917, natively 108, natively_ffi 104,
  natively_layout 292; all pass. Analysis clean ([excerpt](dart-analysis.excerpt.log)).
- Android host: 204 unit tests pass ([build result](android.excerpt.log)).
- Live iOS 27 counter run using the [disposable fixture](fixture.dart.txt):
  TextButton, IconButton and AppBar action all render with the current host,
  without a mutation rejection. [Screenshot](rendered-ios27.png).
  This is rendering evidence; no tap-interaction claim is made.

The disposable entry point was removed. The user's original example and three
generated/project files were restored byte for byte against SHA-256 backups.
No commits, staging, production Android changes, or phase completion.

## iOS 26.4 validation remains open

Target: 21D1D23A-4F67-45D6-8002-4522F9BC3403, iPhone 17 Pro Max.
The first full-suite attempt stalled before test startup while ordinary process
queries also stalled. Restarting only this simulator restored responsiveness.
The second full-suite attempt started, but its first test
`testBarItemCarriesTheSymbolAsItsOwnKind` never completed during over two minutes
of observation ([startup excerpt](ios26.excerpt.log)). A process sample showed
UIImage creation waiting on UIKit's initial UIScreen configuration and a
synchronous UIKitServices system-service reply ([sample excerpt](ios26-stall.excerpt.log)).
No mutation validator result was reached in that test. This is not a passing
26.4 suite, nor evidence that the mapping correction fails on 26.4.

A separate live counter attempt built successfully in 11.3 seconds but stalled
during launch, without a rendered-screen result. Both owned attempts were
stopped. The same four source/generated files were restored byte for byte again,
and the disposable fixture removed. No simulator was erased or runtime changed.
The 26.4 full-suite and live verification remain open pending diagnosis of this
runtime/test-process startup problem. No production workaround was added.

## OS-aware standalone leaf follow-up

The fixture now has numeric major.minor keys for iOS 27.0 and 26.4. All original
27.0 records are unchanged. A disposable test directly queried UIKit
`UIImage(systemName:withConfiguration:)` with regular weight, independently of
Natively measurement/rendering, on 26.4 (23E244). Its source was removed after
capture. The existing real Dart leaf layout then generated the frame fields;
Dart assertions still use the independent natural sizes, never those frames.
Native tests use the matching OS record, or explicitly skip naming the missing
version. Recorded frames are only consumed by the native rendering test.

Prior cold-start evidence (owner report): on 26.4 the first bar-item test after
a fresh erase was killed after about 38 seconds and Xcode restarted the runner.
It subsequently passed twice in isolation in under 0.1 seconds. This is recorded
as a cold-start stall, not a product defect.

Independent 26.4 natural sizes in points (rounded here only; fixture retains precision):

| Symbol | Point size | Width | Height |
|---|---:|---:|---:|
| square.and.arrow.down | 8 | 9.0000 | 10.6667 |
| square.and.arrow.down | 12 | 13.3333 | 15.0000 |
| square.and.arrow.down | 14 | 15.6667 | 18.0000 |
| square.and.arrow.down | 16 | 18.0000 | 20.3333 |
| square.and.arrow.down | 24 | 27.0000 | 30.6667 |
| square.and.arrow.down | 48 | 53.6667 | 61.3333 |
| checkmark | 8 | 9.0000 | 8.3333 |
| checkmark | 12 | 13.0000 | 11.6667 |
| checkmark | 14 | 15.3333 | 14.0000 |
| checkmark | 16 | 17.6667 | 15.6667 |
| checkmark | 24 | 26.3333 | 23.6667 |
| checkmark | 48 | 52.6667 | 47.0000 |
| arrow.left | 8 | 9.3333 | 7.3333 |
| arrow.left | 12 | 13.6667 | 10.3333 |
| arrow.left | 14 | 16.3333 | 12.6667 |
| arrow.left | 16 | 18.6667 | 14.0000 |
| arrow.left | 24 | 28.0000 | 21.3333 |
| arrow.left | 48 | 55.6667 | 42.3333 |
| arrow.right | 8 | 9.3333 | 7.3333 |
| arrow.right | 12 | 13.6667 | 10.3333 |
| arrow.right | 14 | 16.3333 | 12.6667 |
| arrow.right | 16 | 18.6667 | 14.0000 |
| arrow.right | 24 | 28.0000 | 21.3333 |
| arrow.right | 48 | 55.6667 | 42.3333 |

Validation after OS-aware fixture generation:

- iOS 26.4: focused leaf test passes; full suite 142 tests, 1 skipped, 0 failures.
  [Focused](symbol-leaf26.excerpt.log), [full suite](symbol-full26.excerpt.log).
  The first bar-item test passed in 0.110 s; the cold-start stall did not recur.
- iOS 27.0: focused leaf test passes; full suite 142 tests, 1 skipped, 0 failures.
  [Focused](symbol-leaf27.excerpt.log), [full suite](symbol-full27.excerpt.log).
- natively_widgets: 917 tests pass; dart analyze reports no issues.
- [Independent UIKit oracle capture](symbol-oracle26.excerpt.log).

An initial focused 26.4 invocation ran before frame recording finished and failed
on the missing frame field; it was rerun successfully after generation. No
production behavior was changed. The disposable capture method is removed;
only fixture selection remains in the native test. No XCTestDevices clones
remain. No staging, commits or pushes. The earlier live 26.4 app launch is not
retested by this test-only task.
