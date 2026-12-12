# Managed debug source links with Dart 3.12 compatibility

## Approved decision

Keep the existing Dart 3.12 package floors. Use the verified managed Flutter
Zero tool to supply one debug-only implementation of the location reader at
its existing `package:natively_runtime` URI. The ordinary package graph
ships a reader that returns null. The newer `dart:developer` API is referenced
only in the source supplied by the managed tool. The app keeps its ordinary
widget expressions, imports, package resolution and launch arguments.

The existing owners have enough information to make this work:

| Owner | Responsibility |
| --- | --- |
| `natively_framework` | Mark the base `Widget` with the SDK's creation-location pragma. |
| `natively_runtime` | Own the optional reader and its Dart 3.12 fallback. |
| `natively` bootstrap | Bind the reader to the publication reporter for debug sessions. |
| `natively_widgets` publication admission | Supply the exact offending configuration and add any available creation location to the existing report. |
| Managed SDK provisioner and Flutter tool | Verify the versioned tooling patch and select the reader and compiler tracking together at the shared build-mode boundary. |

The publication reporter already has the candidate widget at the guard.
Bootstrap already owns framework error delivery and knows the runtime.
Passing one optional reader through that boundary keeps SDK lookup out of
the widget package. The result is an optional file URI, line and column,
printed before long ancestry. The existing observer receives the original
exception and throw stack in every mode.

## Compiler inputs

The prototype prepared a private compiler package map and a multi-root
source overlay under the app's `.dart_tool`. It normalized and preserved the
resolved roots and language versions of the existing packages. Only the
`natively_runtime` root used the compiler's virtual filesystem scheme.
That scheme resolved the one reader from the private overlay and the rest
of the runtime package from its original directory. Application source
continued to resolve to its original files. Pub and the editor analyzer
continued using the ordinary package map and the compatible null reader.

The prototype bound this in `FlutterCommand.getBuildInfo`, the common
Flutter tool path used by the managed CLI and SDK-based editor flows. In
debug with tracking enabled, the tool selected the overlay and passed
`--track-creation-locations` to the frontend. In profile and release it
selected the ordinary reader and disabled the compiler transform for
projects with this integration. The debug tracking opt-out selects the
ordinary reader as well. A stock SDK and Dart 3.12 can compile the package
graph through that same fallback. The managed SDK version itself remains
pinned.

For implementation, make the compiler's package-map selection explicit
in both resident compilation and packaged kernel compilation. The
prototype passed a second `--packages` to exercise the existing option;
the pinned frontend accepted the last value. Production should pass the
selected map once and preserve the existing filesystem roots and scheme.
Resolve the runtime root using the existing package resolver, including
directory URI normalization. Keep generated inputs private to the
compiler, stable across a resident launch and its reloads, and keyed to
the original package map and provider revision so concurrent launches
can safely use them. Give the tool an explicit versioned marker for the
reader contract. Include its source in the exact managed tooling patch
and update the verified digest and provisioned generation through the
existing [managed patch contract](../../adr/0039-wireless-debugger-runtime-correction.md).

## Alternatives tested

- A custom Dart define was visible to `bool.fromEnvironment`. The same
  define did not select a conditional import on the pinned frontend.
- A synthetic `dart:` library could be resolved on the build host by
  extending the library specification and deriving a platform kernel.
  The actual pinned Android engine threw a `NoSuchMethodError` for the
  provider symbol even when the frontend linked that platform kernel.
  This option would need a distinct SDK and engine packaging contract.
- A direct `CreationLocation` reference in an ordinary Dart package would
  require raising that package's floor to at least Dart 3.13. A
  runtime version check cannot make the symbol compile on Dart 3.12.

The overlay uses the pinned engine's existing application-library support.
The SDK-specific import reaches the compiler through a normal application
library with a stable package URI.

## Prototype evidence

The fixture exercised the real ordinary-slot publication validator and
reporter through a mock native transport. It produced the existing
projection rejection and reported the unannotated `Icon.adaptive`
expressions from the application.

The staged probe used Flutter Zero revision
`c61ae743ad8c7cf5ebd3152dd62442708f9987c7` and Dart
`3.15.0-37.0.dev`. The combined verified tooling diff had Git blob
digest `d01385c51e8ab61b2552b06221d50c14ae372114`. The existing
wireless-debugging correction was included in that digest. The SDK
runner delta alone had SHA-256
`112648f80552d931ebf4e8b1d522f38f96697327215f50e9d7871cd49a0f1879`.

- The canonical CLI selected a digest-verified disposable managed
  generation on the existing Android emulator. Debug startup emitted
  `lib/main.dart:455:20` for the const call and `lib/main.dart:470:15`
  for the nonconst call. A normal hot reload recompiled one library
  after adding two lines above both calls. The reports moved to
  `457:20` and `472:15`. A reused widget kept its original `478:21`
  location. Debug tracking distinguished identical const configurations
  constructed at different sites. Equal keys and `Widget.canUpdate`
  held.
- VS Code with Dart-Code 3.147.20261109 launched the same fixture on
  Android through the selected managed SDK's `flutter debug_adapter`.
  The Debug Console received the exact nonconst location
  `lib/main.dart:472:15`. The adapter attached to the VM service and
  enumerated the live `main` thread. A breakpoint set after attachment
  stopped a replay at application source line 500. The isolated editor
  selected the SDK and emulator through its standard settings. It
  supplied no source-provider or compiler arguments.
- Stable Dart 3.12.0 resolved the ordinary Natively package manifests in
  a fresh Dart workspace. A source run and compiled executable
  exercised the projection failure with absent location metadata and
  unchanged error reporting. Equal const configurations canonicalized
  to the same object. Keys, `Widget.canUpdate` and instance reuse held.
- Separate canonical Android profile and release APKs were built with
  their default launch-mode settings and run on the same emulator.
  Both passed `track-widget-creation=false` to Gradle and omitted the
  tracking transform and private package map from the effective
  frontend command. The real projection failure still reported in
  each mode. All three metadata reads returned null and the const
  configurations were identical.

The compiler can omit some constructor shapes. A reused widget can carry
a position from an earlier source revision. Report any returned
constructor position as creation metadata and retain ancestry for
widgets without a position.

The prototype ran on macOS with Android as the target. The editor evidence
covers Dart-Code using managed Flutter Zero. The separately installed
DartNative extension uses its selected `dn` SDK.

## Production verification on 18 November 2026

The owner-approved patch was provisioned from a clean copy of the pinned
Flutter Zero revision by `natively runtime repair` in a disposable cache.
The runtime verified the complete diff under digest
`bcaa7a6fdb8b4cf18ea6b935e1db6a70fd3945ac`. The existing wireless-debugger
correction remains part of that diff.

From a disposable copy of `examples/chat`, the canonical CLI built and
launched the actual app on the existing iPhone 17 Pro simulator running
iOS 26.4. The repository's CLI entry point used its normal `run`
command. The source-provider selection required no app arguments or
Xcode overrides. Here `qa` was `/tmp/natively-chat-source.GfnKZW`
and `repo` was the shared Natively checkout.

```sh
cd "$qa/project/examples/chat"
NATIVELY_CACHE_DIR="$qa/runtimes" \
  "$qa/flutter-zero/bin/cache/dart-sdk/bin/dart" \
  --packages="$repo/.dart_tool/package_config.json" \
  "$repo/packages/natively_cli/bin/natively.dart" \
  run --debug -d 18F53B70-F4CB-43B8-98E8-D624D5E1059C -v
```

An XCTest driver activated the running app, tapped **Open garden chat**
and found **Call and chat options**. With the existing fix in effect,
the original layout and the adjusted layout ran without the projection
error. In the disposable copy, one hot reload restored the older layout
where `Positioned` wrapped the phone icon. The next hot reload restored
the current `chat_call_icon.dart` and temporarily let
`_HostedRootElement.prepareIncompatibleChildReplacement` call its
inherited owner. This reintroduced the ordinary publication admission
for passive hosted content and exercised the real slot refill validator.
The temporary override printed once when it obtained an admission.

The debug console emitted the following. The excerpt shortens the
absolute prefix of the disposable checkout.

```text
flutter: SOURCE_LINK_PROBE allowed ordinary hosted replacement
flutter: Natively native projection failed
Bad state: Unopened replacement must refill the original ordinary slot only.
Publication condition: The published child is UILabel. An ordinary refill requires a published UIView child.
Native boundary 23, published child 80
Refill widget creation: Icon at file://[test-checkout]/examples/chat/lib/features/chat/presentation/widgets/chat_call_icon.dart:22:16
```

The original symptom was the ordinary refill `StateError` after moving
the phone icon out of its `Positioned` wrapper. The captured historical
message was generic. The controlled replay identified the guard that
rejected the old published `UILabel` and attributed the new candidate to
the real phone `Icon.adaptive` in `ChatCallIcon.build`. The emitted file
URI resolved to the tested file. Its SHA-256
`f67ff47ae1229c949c6eea3f4e40fc6f35a601073920a75ecc76369c74fdb861`
matched the shared source byte for byte. Column 16 is the start of
`adaptive` on line 22. The separate chevron construction is at
line 34, column 25. The diagnostic identifies the candidate's creation
site. The validator's original exception and throw stack identify the
failure.

The hosted-root instrumentation was restored byte for byte. A managed hot
restart and one XCTest replay opened Chat and found the call options
button again, with no further projection report. The initial XCTest
command repeated the action and its second run found Chat already open.
The final replay used one test invocation and passed.

| Check | Result |
| --- | --- |
| Flutter tool package-map tests | 15 passed, including the override, ordinary resolution and reuse of prepared compiler inputs. |
| Natively CLI runtime tooling tests | 14 passed, including exact bytes and digest, generation separation and recovery. |
| Publication admission and duplicate diagnostic regression | 21 admission tests and one bootstrap diagnostic test passed. |
| Full bootstrap comparison | 101 passes and the same 42 failing test names with and without this change in copies of the current checkout. |
| Stable Dart 3.12.0 | Ordinary package resolution succeeded. Source and AOT executions returned null creation metadata, with const identity and `Widget.canUpdate` preserved. |
| Managed Android profile and release | Default builds passed tracking=false, with no overlay or tracking transform in the compiler. Both APKs ran on the existing emulator and printed `identity=true canUpdate=true location=null`. |
| Analysis | The changed Natively files had no issues. The embedded Flutter tool changes had four informational style lints and no errors or warnings. |

**Existing abstractions inspected.** The managed runtime manifest and
patch verifier, Flutter tool's resident and packaged compilers, the
runtime adapter package, bootstrap failure delivery and the publication
admission diagnostic own their respective pieces. The additional
versioned reader file keeps the newer SDK symbol outside the Dart 3.12
graph.

**Flutter API verified.** Pinned Flutter 3.47.2 / Dart 3.13.2
`Widget`, including its `key` constructor parameter and
`Widget.canUpdate`. Natively adds metadata to its existing debug
diagnostic. In managed debug, compiler tracking can distinguish equal
const configurations constructed at different sites.

**Remaining verification.** The production path was verified on macOS.
Other host filesystems and a production-configuration IDE replay were
outside this run. The prototype editor result remains separately
recorded above.

**Cleanup.** The probe's Chat install and test runner were removed and
the simulator returned to its original shutdown state. The Android mode
probe was uninstalled. The disposable checkout, managed runtime cache,
Xcode build products, result bundles, screenshot and raw logs were
removed after recording the compact evidence above. The shared Chat
source still matches the recorded SHA-256.
