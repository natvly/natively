# Native circular progress and passive AppBar: implementation and acceptance

Historical base-slice evidence. The [variant and compatibility report](../native_circular_progress_options_2026-11-03/README.md) supersedes this report's UIKit numeric/styling rejection contract and adds flat/wavy and medium/large.

**3 November 2026 — approved slice implemented; experimental acceptance remains incomplete.**

The owner approved [ADR-0046](../../adr/0046-native-circular-progress-and-passive-appbar-actions.md)'s API,
native mappings, independent capabilities, property schema, v20/v21 and passive
status semantics. The implementation is present and focused checks pass as listed
below. This report does **not** admit full progress support, commit readiness or
Phase15 completion. No staging, commits, pushes or physical-device operations.

## Implementation inventory

| Owner | Change |
| --- | --- |
| `natively_widgets` | Public immutable `CircularProgressIndicator`; private native leaf; existing Padding outside ConstrainedBox. Generic passive AppBar action projection/status summary extends the existing private subtree adapter. No public host, special AppBar spinner or new AppBar parameter. |
| `natively_native_model` | Registered passive progress leaf traits, shared by ordinary and hosted composition. No children/events on the progress leaf. |
| `natively_layout` | Typed progress intrinsic request/result validation; existing service/cache/context extended. Value, color and semantics excluded from metric keys only after independent native invariance comparisons. Mode/stroke/gap/bounds/context remain metric inputs. |
| `natively_ffi` / `natively` | Independent capability discovery, canonical v20 kind4/v21 kind3 encoding/decoding, whole-response validation before cache insertion; existing service/publication paths. Old records retained. Mutation ABI remains8. |
| Android host | MDC1.14 Expressive circular native control, clamped determinate/indeterminate mapping, current themed style clearing, actual floating AX range. Existing detached measurement and MaterialToolbar passive action slots/menu projection reused. |
| iOS host | UIKit medium activity indicator, pre-effect numeric/Android-style rejection, current default color clearing. Existing slots/bar items/UIAction menu projection reused. Attachment/layout/host geometry and window visibility notifications govern native start/stop. |
| Examples/tests | Separate `circular_progress_main.dart`; hand-authored wire fixtures; Dart/cache/capability tests; independent UIKit/MDC references; actual application input/TalkBack/VM lifecycle tests. No protected project/source rewrite. |

### Existing abstractions inspected

- `NativeControl` / Element / layout node and platform-neutral `NativeNode` traits.
- Typed intrinsic measurement service, configured-control context, serial/resource
  identity, cache, FFI transport and native detached factories.
- `_AppBarSlotElement`, private subtree hosts, preferred/allocation publication,
  native `NativelySubtreeSlot` / Android slot, existing semantic item carriers.
- Native AppBar projection, configured buttons, native overflow menus, search,
  navigation, native registry cleanup and framework reload/restart.

Reason a new abstraction is necessary:

- A new **native leaf type and typed metric request** distinguish circular native
  progress from text/buttons and provide explicit independent capability and
  platform validation. Existing controls cannot express this drawing contract.
- No additional host, transport, cache, publication layer, interaction coordinator,
  scheduler, ticker or AppBar-specific progress abstraction was introduced.

### Ownership analysis

- **Dart owns:** immutable current value/style/semantic intent; keyed Element/State;
  ordinary structural layout, constraints/padding and semantic status composition.
- **Natively owns:** validated platform mapping, retained native identity, intrinsic
  request/cache/transport, association/publication, cleanup and native visibility
  start/stop integration at existing callbacks.
- **Native platform owns:** drawing, animation timing, native fitting information,
  toolbar capacity/allocation, overflow presentation, input and accessibility tree.

Platform requirement being satisfied: MDC's existing drawable attachment/window/
View lifecycle and UIKit activity start/stop/attachment/window visibility. A hidden
window does not detach its children; UIKit's documented hidden/visible notification
is consumed directly, with no observation loop. Search/navigation do not give Dart
animation ownership. Covered Android presenters can remain natively attached and
shown; route coverage is not invented as View visibility.

Why existing ownership is insufficient: the framework had no registered circular
native leaf or typed intrinsic request and expressly prohibited passive action
items. Existing structural/hosting/measurement/runtime owners remain sufficient;
ADR-0046 adds only their scoped mapping/client and passive projection.

## Public contract and examples

```dart
const CircularProgressIndicator(semanticsLabel: 'Loading documents');

AppBar(
  title: const Text('Documents'),
  actions: const [
    CircularProgressIndicator(semanticsLabel: 'Syncing documents'),
  ],
);
```

The same passive native leaf can appear in an existing leading or compact title
subtree. Compose meaningful Text with a decorative `semanticsLabel: ''` spinner
when Text supplies the status; use dedicated widget classes for extracted subtrees.
A wholly unlabelled passive action rejects with guidance instead of an empty row.
Keep essential status in ordinary body content while search hides chrome.

Android-only determinate/styling example:

```dart
CircularProgressIndicator(
  value: uploadedBytes / totalBytes,
  color: const Color(0xff6750a4),
  backgroundColor: const Color(0xffe8def8),
  strokeWidth: 3,
  trackGap: 2,
  semanticsLabel: 'Uploading documents',
  padding: const EdgeInsets.all(8),
);
```

Do not send numeric `value`, `backgroundColor`, `strokeWidth` or `trackGap` to
UIKit. Errors name the unsupported mapping and advise omission/textual progress.
Omitting styling retains native defaults; replacing an explicit field with null
restores current themed defaults on the compatible retained control. UIKit uses
medium indeterminate activity; numeric status belongs in ordinary Text. Android
finite values clamp to[0,1], visual max10000; accessibility keeps the unquantized
value. NaN/infinity and invalid native pixel geometry reject.

Flutter API verified: complete unnamed15/adaptive14 constructor inventories,
inherited fields/relevant properties and complete AppBar34-entry audit.

Flutter baseline: **3.47.2, Dart3.13.2**, revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`; progress source SHA256
`3227834938a84fcf50ba2f3989231d18a0fdf65d31775abe3ea98e6cf8f46daf`.

Intentional deviations: native appearance/size/default padding/colors/animation;
UIKit indeterminate-only mapping and Android-only style fields; finite values;
Android native visual quantization; native AX tree/percentage strings; empty label
makes a leaf decorative (Flutter retains a numeric semantic value); native explicit
semantic values may be textual (the pinned Flutter progressBar role validates a
number); no Flutter State subtype, painter generation, phase/controller or adaptive
constructor contract. See the [complete repeated audit](api-audit.md).

**Deferred:** a separately audited native progress-theme subsystem only.
**Not admitted:** linear progress, UIKit numeric circular rendering, adaptive
constructor, valueColor/controller, strokeAlign/strokeCap, year2023, Flutter
animation duration/constants/superclass/subtype promises. No silent ignored fields.

## Fresh validation

All counts are scoped point-in-time results from this implementation run.

| Evidence | Result / scope |
| --- | --- |
| Dart FFI | 146 passing: canonical v20/v21, malformed/reserved/context/unsupported capability/host cases; existing records and full-response validation. |
| Dart widgets | 1119 passing full widget suite; focused circular5 passing after final test correction. Pre-effect consumer/measurement rejection, value clamp/clear/identity, wrappers, passive summary/capability. |
| Dart layout / native model | 307 / 48 passing, including cache consistency and passive traits. No structural layout/reconciliation algorithm change. |
| Dart analysis | Clean focused production/fixture analysis. |
| Android native JVM | 12 passing (progress5, wire3, neighboring subtree4), Robolectric SDK34. Hand-authored v20/v21 records; native defaults, rapid mode changes, AX range, metric invariance, independent MDC fitting and toolbar allocation. This is not API34 device execution. |
| iOS native | 12 passing on iOS26.4 and27, explicit existing destinations and no clones. Progress6 + neighboring subtree6; UIKit comparisons, defaults/clearing/light-dark-light, native visibility, no-animation detached controls, independent wire rejection/pre-effect state. |
| Flutter oracle | 2 passing pinned tests: clamping/default numeric semantics/explicit numeric override, empty label, keyed State/removal, directional padding outside constraints and parent-bound authority. Flutter painting is not used as native metric evidence. |
| Android actual application | Passing native pointer/mode/clamp/style/clear/theme/identity/RTL/text-scale/menu/status-update/current callbacks/disabled state/removal/navigation/search test. Settled drawable visibility is checked across overflow/navigation/search; actual native indeterminate pixels change over250ms. |
| Android TalkBack | Actual touch exploration/swipes reach readable disabled status; double tap does not activate. Accessibility settings restored. |
| iOS actual application | Passing XCUI native pointer/keyboard, readable disabled AX rows, styles/theme/RTL/text-scale/status snapshot/reopen/current callbacks/enabled/removal/navigation/search. A separate native inspection passes settled animation-state checks across overflow/navigation/search/removal/reinsertion. Full VoiceOver is separate and open. |
| VM service | Actual Flutter Zero hot reload retains the native control; hot restart replaces/releases it, on Android and iOS. These are not simulated setState tests. |
| Builds | Android application/instrumentation, iOS simulator application, macOS production native build passed. macOS progress remains capability0. Full macOS test discovery has a pre-existing unconditional UIKit import in AppBarSubtitleTests; no macOS unit pass claimed. |

Compact results are in [evidence](evidence/). Reproduction source is in the
repository tests and [reference](reference/). Retained native comparison tests
construct ordinary UIKit/MDC controls independently; expected geometry is not
computed from Natively's factory. Temp build paths and exact destinations appear
in evidence. No new simulator/emulator/clone was created.

### Fitting and visuals actually inspected

- UIKit medium reference and candidate have equal intrinsic drawing extent;
  matching **UIView-wrapped** native AppBar references establish allocation. UIKit
  can treat a bare UIActivityIndicatorView differently from a generic UIView
  customView (iOS27: bare20pt height versus wrapper36pt allocation). The leaf keeps
  its intrinsic extent inside the native slot, without replacing platform geometry.
- Independent MDC controls agree for exact/at-most/unbounded offers0/1/12/48/200;
  native toolbar comparison additionally varies width0/1/100/260/440, scale1/2,
  direction and independently obtained compact native bar height.
- Pinned oracle establishes padding/constraint order separately from native fitting.
  UIKit tests exercise native content categories, narrow bars and RTL. Detached
  measurements never animate. No magic fallback extent is added for small bounds.
- Inspected the retained side-by-side [MDC](evidence/visuals/native-reference-mdc.png)
  and [UIKit](evidence/visuals/native-reference-uikit.png) pixels. Shape, size and
  default appearance agree within the independent native comparisons; no broad
  pixel-identical Flutter claim.
- Inspected application light/dark/restored light, large text, search and disabled
  overflow on both platforms. Reopened UIKit menu displays Step2; already-open
  menu remains Step1 while body advances to Step2. Android open row advances.
- Large compact title text plus spinner **does clip** under insufficient native
  width. The fixture's non-flex Row exceeds its finite offer; body status remains
  readable. Retained large-text/overflow images disclose this. ADR-0045 permits
  finite title text clipping and the accepted allocation→Dart refit interval;
  this is not evidence that arbitrary title content always fits. No font shrinking,
  arbitrary geometry or suppressed screenshot conceals the limitation. Broader
  persistent-clipping acceptance for arbitrary compositions is not claimed.

### Overflow and accessibility findings

Passive inline content has no backing button/recognizer/target/action. Native
menus show disabled textual summaries, never a fake enabled item or spinner image.
Android's disabled menu container still advertises `isClickable`/ACTION_CLICK and
`performAction` can return true. Its item is disabled with no callback: pointer,
keyboard focus/activation attempts, direct AX activation and actual TalkBack double
tap leave the application activation count unchanged. The readable text descendant
is nonclickable. This native AX metadata is disclosed, not rewritten or claimed
absent. Neighbor Save fires once, then uses the updated callback (+10) after rebuild;
disabled state remains effective.

UIKit XCUI exposes the readable status as a disabled native row. Pointer/Return
attempts leave count unchanged. Actual VoiceOver traversal/activation remains
unverified: [Apple states VoiceOver is unavailable in Simulator](https://developer.apple.com/documentation/accessibility/performing-accessibility-testing-for-your-app),
and physical device operation was not authorized. No exact native VoiceOver
failure has been established, so no substitute mapping or bounded API decision is
invented. **Before final admission, perform owner-authorized physical VoiceOver
traversal, updates and activation. If disabled rows are skipped/unreadable, return
that exact failure for an owner decision about this passive mapping.**

## Reused evidence and remaining acceptance

Reused accepted ADR-0045 evidence covers generic subtree identity/publication,
transient refit clipping, native image/button allocation, action snapshot ownership,
and existing hosting/navigation/search boundaries. Progress-specific pixels, input,
wire/cache, current defaults, status rows and VM checks above are fresh. Older
avatar/device evidence is **not** relabelled as fresh progress acceptance.

Remaining gaps:

1. Physical VoiceOver traversal, announcement/update behavior and activation on
   UIKit disabled status rows; no physical-device authorization.
2. Fresh progress execution on supported iOS16–25 and Android24–35 devices. Existing
   approved devices provide26.4/27 and API36; no new devices/clones were created.
3. Transient animation/refit-frame observations during native search/overflow/
   navigation transitions. Settled native visibility observations, actual input,
   removal and VM checks do not prove every intermediate animation frame.
4. No executable application-level Live Dev consumer; FFI and shared canonical
   intent are tested. General composition/Phase15 acceptance remains open.

The verdict is **implementation candidate validated in the listed scopes, with
acceptance incomplete**. Keep both capabilities independent and this surface
experimental. No claim of complete progress support or Phase15 completion.

## Preservation and coordination

Worked in the owner's current repository; no branch/worktree copy/staging/commit/
push. Coordinated around tooling migration; its files/manifests/evidence were not
modified by this task. Owner's `icon_button.dart` and Xcode project edits remain
untouched. Unrelated/concurrent edits are preserved. Tests use existing approved
emulator-5554 and simulators21D1D23A…/394B2939… with explicit IDs and
`-parallel-testing-enabled NO`. No physical-device operations or Python scripts.
