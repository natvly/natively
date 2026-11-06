# Independent UIKit controller probe — not Natively support

2026-11-04. Narrow question: can a **retained visible UIButton** open/close an
ordinary UIMenu programmatically while ordinary activation remains a callback,
and can public UIKit hooks observe its real lifecycle? Also assess the public
iOS 16 UIEditMenuInteraction alternative without custom rendering.

## Provenance / inspected evidence

- Existing approved iOS 26.4 simulator
  `21D1D23A-4F67-45D6-8002-4522F9BC3403` only. No new/clone/physical device.
  The existing iOS 27 simulator had another task's Runner log session and was
  untouched. No Android operation. No device setting was changed.
- Private disposable bundle `com.natively.probe.menucontroller`, compiled directly
  from Swift in `/tmp/natively-menu-controller-probe-20261104/`; no production
  dependency/project/signing changes. Ad-hoc simulator signature only.
- Existing task fixture `dev.natively.menuacceptance` was foregrounded again after
  terminating the private probe. No other chat/session was contacted or operated.
- Actual retained custom UIBarButtonItem UIButton; actual UIMenu/UIActions;
  matching labels, supplied icons, enabled/disabled state and .on check state.
  No generated images, copied menu drawing or animation.

| Source / evidence | Result and interpretation |
| --- | --- |
| `restored-primary.swift.txt`, `button-restored.log`, `button-restored-open.png` | Public performPrimaryAction presents native UIMenu. Restoring showsMenuAsPrimaryAction=false immediately leaves the menu held/open. Ordinary UIControl callback ran once. Repeated close, interrupted opening, removal, reattachment, disabling and final dismissal produce native hooks. The log also contains the preceding failed run; use the second ordinary-activation marker for this variant. |
| `guarded-button.swift.txt`, `guarded-button.log` | Adds a public configuration delegate admission check. Requests outside the temporary permit return nil; authorized open still produces native willDisplay/held=true. This is not a synthetic long-press/keyboard/AX test. The log includes the preceding edit variant before the guarded run's ordinary-activation marker. |
| `restored-primary.swift.txt -edit`, `edit-menu.log`, `edit-menu-open.png` | Public edit-menu present/dismiss hooks work. Native horizontal touch arrangement has no visible supplied icons or check state; disabled Export remains visibly disabled. This does not verify a checked-menu fallback. Tested the alternative component on 26.4, not an iOS 16 runtime. |
| `failed-disable-interaction.swift.txt`, `failed-disable-interaction.log`, `button-open.png` | Disabling contextMenuInteractionEnabled immediately after opening did not preserve presentation: held became false and subsequent requested opens did not present. Reject this mapping. Kept as failed evidence. |
| `guarded-button-open.png` | Capture contains only the initial blank launch surface, not the settled popup; retained as a screenshot timing failure. Do not cite as proof of the guarded menu's appearance. The settled unguarded screenshot and guarded lifecycle log answer separate questions. |

Inspected actual native UIMenu:

![Independent UIButton native menu probe](button-restored-open.png)

Inspected actual alternative, with the same supplied UIAction data:

![Independent UIEditMenuInteraction alternative probe](edit-menu-open.png)

These images show UIKit-selected appearance and arrangement, not a promise to
match Flutter or to force Android/iOS visuals. The doubled check-like glyph in
the first row consists of the supplied checkmark image **and** UIKit's selected
state indicator; it is intentional matching input, not custom row drawing.

## Lifecycle finding

The guarded log includes:

```text
245110.702 ordinary callback 1
245110.717 button willDisplay held=true
245110.771 restored ordinary activation held=true
245112.798 blocked unrequested native menu
245112.798 unrequested configuration check nil=true
245114.933 interrupted close
245114.935 button willEnd held=false
245115.959 button willDisplay held=true
245116.127 button end completion held=true
```

An old completion can arrive after a newer presentation begins. Do not equate
every dismissal completion with the current controller becoming closed. Match
the actual native configuration locally; do not infer presentation from focus or
blindly replay a Dart boolean. The probe deliberately has no production guards
or proposed wire state machine; it exposes raw native callbacks.

## Reproduce without changing production or creating a device

Build only (no simulator operation), from this directory:

```sh
probe_build="$(mktemp -d /tmp/natively-controller-probe.XXXXXX)"
mkdir -p "$probe_build/ControllerProbe.app"
cp guarded-button.swift.txt "$probe_build/main.swift"
cp Info.plist "$probe_build/ControllerProbe.app/Info.plist"
probe_sdk="$(xcrun --sdk iphonesimulator --show-sdk-path)"
xcrun swiftc -parse-as-library -target arm64-apple-ios17.4-simulator \
  -sdk "$probe_sdk" -framework UIKit "$probe_build/main.swift" \
  -o "$probe_build/ControllerProbe.app/ControllerProbe"
codesign --force --sign - "$probe_build/ControllerProbe.app"
```

For the edit-menu variant substitute `restored-primary.swift.txt` before building
and supply `-edit` at launch. For the failed variant use
`failed-disable-interaction.swift.txt`. Do not launch guarded-button with -edit:
that later source's explicit configuration-check call is button-path-specific.
The probe timeline invokes real public programmatic APIs at fixed intervals;
its timers drive **test requests**, not menu animation or production behavior.

Only with an existing authorized and available simulator, explicitly named:

```sh
probe_device=21D1D23A-4F67-45D6-8002-4522F9BC3403
xcrun simctl install "$probe_device" "$probe_build/ControllerProbe.app"
xcrun simctl launch "$probe_device" com.natively.probe.menucontroller
# Capture between native opening and the 4-second close request:
xcrun simctl io "$probe_device" screenshot "$probe_build/open.png"
# After the 15-second timeline, discover the current container; reinstall may
# change its path. Never reuse an old container path.
probe_data="$(xcrun simctl get_app_container "$probe_device" com.natively.probe.menucontroller data)"
cp "$probe_data/Documents/events.log" "$probe_build/events.log"
```

Use `simctl launch ... com.natively.probe.menucontroller -edit` only for the edit
source. Logs append within an installation; retain run boundaries or remove only
the probe's own old events.log before a new run. One assessment copy attempt
used a pre-reinstall container and failed to find events.log; rediscovering the
container corrected that evidence-collection error. It was not a native menu
failure. The compile emitted a sysroot platform warning with this toolchain;
the resulting simulator binary ran. No inference of old-runtime acceptance.

## Limits

Programmatic UIControl.sendActions invokes the ordinary callback in this test;
it is **not actual application touch input**. No new Dart integration, action
selection, row accessibility, long-press gesture, keyboard/D-pad, VoiceOver,
overflow/hidden anchor, dark/RTL/larger-text or animation comparison acceptance
is claimed. No video was captured; lifecycle logs are not visual motion evidence.
Existing native implementation evidence is retained separately. The public API
availability boundary comes from official documentation/SDK headers, not these
26.4 runs. This probe is evidence only, never production architecture.

## Build-only and documentation checks

All three archived Swift variants compiled successfully with Swift 6.4 / Xcode
27.1 (27A9275), iPhoneSimulator SDK 27.1, target arm64-apple-ios17.4-simulator.
The corresponding `*-compile.log` files retain the sysroot warning. These are
build-only checks, not runs on an iOS 17.4 device.

`failed-format-fixture.dart.txt` preserves the initial documentation test mistake:
a standalone constructor expression was parsed at file scope and failed (exit 65).
Wrapping it as a variable declaration corrected the fixture; the first formatting
check then reported one required formatting change (exit 1). After formatting,
both `proposed-example-*.dart.txt` fixtures pass (exit 0). The proposed APIs are not
implemented, so no analyzer/compile or Flutter conformance claim follows.
