# Ordinary publication refill diagnostics

## Independent reproduction

A bootstrap fixture holds an ordinary native slot in removal OPEN and STAGE.
It then mounts a new `DecoratedBox` into the same Dart slot while withholding
the original removal's DRAWABLE and PUBLISHED proof. The mounted path
reports a native projection failure in the ordinary refill admission check.
An explicit empty frame takes the clean fast path. Marking the projection
dirty again without changing the candidate, slot, or publication makes the
same guard reject twice. Before diagnostic correlation, there was one
report after replacement and a second after that unchanged projection
attempt. The two throws have the same framework origin and different
exception objects. A later keyed candidate is a different attempt and
should have its own primary report.

This fixture proves the repeated-report path independently of Chat. The
short generic message is shared across several guards. It cannot establish
which individual condition failed in the original Chat run.

## Diagnostic ownership

The existing publication owner can identify the admission, its boundary
and current revision, the exact guard input, and the mounted slot and
candidate ancestry. Bootstrap owns delivery through the existing framework
observer. The engine, layout owner, native hosts and wire format do not need
another failure type or retry mechanism.

The managed report is correlated to the exact exception issued by the
publication owner. That admission compares its identity, stage revision,
branches, native roots, failed condition and relevant observed inputs. A
validated projection clears the admission's remembered rejection. An unchanged
attempt still throws internally and cannot publish. A different candidate or
guard gets a primary report even with equal exception text. Direct synchronous
calls retain the thrown error. Reports carry the original throw stack.

The regression forces an unchanged native projection, changes the keyed
candidate, withdraws it to resolve the failure, and reintroduces the first
configuration before completing the original removal. It checks that
duplicates do not notify the observer, direct flush still throws, different
candidates and subsequent failure episodes are reported, and the saved native
projection only advances on publication proof. This slice leaves validation
conditions, native authority and retries in their existing owners.

## Source attribution decision requested

The [managed source-link integration](MANAGED_SOURCE_LINK_INTEGRATION.md)
implements the compatible debug reader and records a controlled replay of the
actual Chat failure on iOS.

The reported Chat expression used the direct `Icon.adaptive` invocation
in `ChatCallIcon.build`. Earlier source inspection placed it at line 21.
The production replay verified `chat_call_icon.dart:22:16` for the source
revision it compiled.
The failure itself occurs later, during native projection after the
application's `build` has returned. A throw-site stack can identify the
validator and any callers on the stack. Widget ancestry can identify the
implicated configured branch. Neither supplies a historical constructor
call location. `Icon.adaptive` is a const constructor, so runtime stack
capture in a constructor cannot generally solve this.

The minimum verified automatic location in an attached debugger would be a
widget class or `build` declaration. The debugger can resolve the actual
class or function object through the VM Service and label its source
position as a declaration. This requires a debug object handoff and a
consumer in the debugger. A class-name search is ambiguous across libraries,
and the declaration cannot establish a constructor call.

### Pinned compiler probe

The pinned Flutter Zero Dart 3.15.0-37.0.dev implements the general SDK
creation-location protocol in addition to its Flutter-specific tracking.
The disposable copy added only `@pragma('track-creation-locations')` to
Natively's base `Widget` and a `CreationLocation.of` read in the rejection
reporter. The application used ordinary const and nonconst
`Icon.adaptive` calls and a reused global instance. No application source
rewriting, annotations or custom compiler were needed. A mock native
transport established an accepted removal while exercising the real Dart
publication validator and managed reporting boundary. This was a
diagnostics probe on `emulator-5556`, with no claim about glyph rendering.

The canonical `natively run` debug launch turned on
`--track-creation-locations`. A normal hot reload recompiled one changed
library. New reports moved the const link from line 453 to 455 and the
nonconst link from line 468 to 470. The reused instance kept line 476 from
before the reload, while its declaration moved to 478. Its position was
recorded when compiled and can refer to an earlier source revision. The
new body retained the same filename and normal constructor syntax.

A compact excerpt from the canonical debug console after that reload
omits the temporary directory prefix:

```text
Natively native projection failed
Bad state: Unopened replacement must refill the original ordinary slot only.
Publication condition: The removal already accepted OPEN. An ordinary refill must be admitted before OPEN.
Native boundary 1, published child 2, publication 1, stage 1
Refill widget creation: Icon at file:///…/device/lib/main.dart:470:15
```

```dart
// Unannotated application source at line 470, column 15 is the start of adaptive.
  return Icon.adaptive(
    key: const ValueKey('call'),
    material: Icons.call_outlined,
    sfSymbol: SFSymbols.phone,
    size: 24,
  );
```

The constructor link identifies which widget supplied the candidate.
The validator throw remains the first frame of the original stack.
Refill and published-child creation are separate roles, including cases
where one condition compares several widgets. A specific app expression
can participate in a framework invariant failure even when that usage is
valid. Keep creation links before long ancestry text because Android's
console can truncate the remainder.

### SDK and launch-mode boundary

Dart 3.12.0's published `dart:developer` has no `CreationLocation`.
Dart 3.13.0's source and the Dart revision pinned by Flutter 3.47.2 both
have the API. The managed executable probe used Dart 3.15.0-37.0.dev.
Natively's package constraints still permit Dart 3.12. A direct API
reference in an ordinary library would require a higher floor.
`bool.fromEnvironment` cannot resolve a missing SDK declaration.
A scratch conditional-import probe selected the legacy import with and
without a custom `-D` key in the pinned CLI, so that approach does not
provide a version bridge.

If the owner retains the Dart 3.12 floor, keep the source-location reader
in a separate newer-SDK debug integration and pass its result through an
optional runtime diagnostic callback. That option needs an explicit loading
path for managed command-line and editor launches. The other option is to
approve Dart 3.13 as the minimum for the package that owns the read. Both
approaches can reuse the compiler annotation, existing publication context
and original error observer. Neither requires app authors to mark call sites.

The debug-only contract also requires explicit profile-mode control.
The pinned tool enables tracking by default in Android profile launches
and builds. It therefore embeds locations and changes cross-site const
canonicalization, even if a Dart call site declines to print the metadata.

| Pinned Android path | Gradle tracking setting | Effective frontend tracking | Creation locations | Equal consts from two sites identical |
| --- | --- | --- | --- | --- |
| Stock Flutter Zero run, debug | Default | Enabled | Yes, through reload | No |
| Natively run, debug | True | Enabled | Yes, through reload | No |
| Stock Flutter Zero run, profile | Default | Enabled | Yes | No |
| Natively run, profile | True | Enabled | Yes | No |
| Natively build APK, profile | True | Enabled | Yes | No |
| Natively build APK, profile with tracking disabled | False | Disabled | None | Yes |
| Natively run, release | True | Disabled | None | Yes |
| Natively build APK, release | True | Disabled | None | Yes |
| Natively build APK, release with tracking disabled | False | Disabled | None | Yes |

Both profile APKs were installed and exercised. The release commands can
forward an enabled Gradle setting
while the pinned frontend omits the transform. A separate Dart
`compile exe` control also returned null locations and preserved const
identity. Equal application keys, compatibility through `Widget.canUpdate`
and reuse of the same instance held in every mode. This binds the findings
to these Android paths and the pinned compiler. Other platform launchers
and compilers were outside the run.

The validated control is a compiler flag, `--no-track-widget-creation`,
applied before compilation. Put mode selection at the managed SDK frontend
boundary if it must cover CLI, packaged builds and the editor. A rule only
in Natively's outer `run` or `build` wrapper would not be inherited by a
normal editor launch that invokes the selected SDK directly. The installed
DartNative 3.145.2 extension selects its SDK `dn` executable and passes
tool and run arguments to it. This is evidence of command ownership in the
installed extension. Standard Flutter launch arguments and a live F5
profile need their own acceptance before admitting the feature.

Compile-time location metadata is optional in the output. The SDK skips
constructors with optional positional arguments, and reused instances keep
their original creation locations. Only print verified metadata. Keep the
existing stack and ancestry fallback for other builds and constructor shapes.

### Diagnostic checks

14 focused bootstrap and 35 publication admission tests passed. Scoped
analysis, formatting, architecture and hygiene checks passed. The
disposable source-location probe made no production change to compiler
settings, SDK compatibility or widget constructors. Its APKs and build
products were removed and the existing Android emulator was released.

The earlier asynchronous search refill fixture currently stops in its
paragraph measurement double before reaching publication. The independent
ordinary slot fixture needs no paragraph measurement.

[Dart 3.12 developer library](https://raw.githubusercontent.com/dart-lang/sdk/3.12.0/sdk/lib/developer/developer.dart) · [CreationLocation in Dart 3.13](https://raw.githubusercontent.com/dart-lang/sdk/3.13.0/sdk/lib/developer/creation_tracking.dart) · [Pinned Dart compiler transform](https://raw.githubusercontent.com/dart-lang/sdk/60a57cd42d64dc03e9f07aa60a2e250755c1ef28/pkg/kernel/lib/transformations/track_widget_constructor_locations.dart)
