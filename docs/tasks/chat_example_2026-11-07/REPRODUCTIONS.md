# Current chat checks and bounded historical gaps

Use the standalone app commands in examples/chat/README.md and only existing,
approved, unoccupied devices. No instructions here authorize device creation.

## Theme and state retention

1. Open garden chat. Use the native call/options menu → Development tools →
   Load older messages, then return with native back.
2. Enter a draft and scroll to older content. Note visible message positions.
3. Change system appearance light → dark → light without restarting the app.
4. Verify wallpaper, bubbles, quote/status text and composer colors update;
   draft, selected reply and visible history position remain. Repeat while the
   native keyboard is open, checking focus and editor geometry.
5. Mounted regression in chat_example_identity_test.dart additionally checks exact
   retained Element/State/controller identities, scroll offset and native node IDs.

Both square assets use identical scale 2.4, fit.none, top-left alignment, repeating
tiles and opacity .18 light / .28 dark. APK and iOS .app asset hashes must equal the source hashes
in assets/PROVENANCE.md. Build through bin/natively, not a parallel asset copier.

## Isolated iOS build used for this check

The managed build first synchronizes assets and generates the existing runtime
configuration. When shared native intermediates disappeared during concurrent
work, the final simulator build reused that configuration in a temporary output
directory. From `examples/chat/ios`:

```sh
xcodebuild -workspace Runner.xcworkspace -scheme Runner -configuration Debug \
  -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,id=394B2939-328F-412D-9199-74C45E9164E6' \
  -derivedDataPath /tmp/natively-chat-theme-native \
  -clonedSourcePackagesDirPath /tmp/natively-chat-theme-native/SourcePackages \
  -jobs 3 ARCHS=arm64 ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO \
  BUILD_DIR=/tmp/natively-chat-theme-native/products build
```

`ChatUITests.swift` records the native test actions. The temporary test harness
was built for the same existing simulator. Test runs explicitly disabled parallel
testing and set `-maximum-concurrent-test-simulator-destinations 1`; no simulator
was cloned or created. The test bundle and app use separate example identifiers.
The packaged app is under the temporary products/Debug-iphonesimulator directory.

## Corrected screen

The ordinary chat contains plus, editor with trailing sticker control inside its
pill, camera and microphone/Send. No per-message Reply or keyboard-dismiss button,
validation strip or fixture controls appear there. The separate development route
contains native single-line reply buttons beside their multiline message text.
Use those to select/cancel a reply or send a quote. Real media/call actions explain
their absence when activated. In the development route toggle RTL, 1.6× text and
280-wide body to inspect narrow behavior; both palettes must remain readable.

## Historical framework observations

PRE_CORRECTION_REPRODUCTIONS.md and PRE_CORRECTION_REPORT.md preserve earlier
bounded evidence. Their old menu paths now belong under Development tools.
Their screenshots are under evidence/standalone, not evidence/corrected.

- Reverse SingleChildScrollView with chronological keyed variable-height children:
  appending while reading older history retained newest-edge offset but shifted
  the visible message by inserted height. Loading older content retained viewport.
- Android narrow/large multilingual wrapping showed clipping; no arbitrary height,
  custom text measurer or swallowed layout error was added as a workaround.
- A native default editor color previously remained stale across appearance;
  current app passes explicit palette colors instead of relying on that default.
- Unkeyed optional reply insertion once hit coupled-removal publication validation.
  The explicit composer/editor-row/reply keys preserve current app identity.

These records are historical scoped evidence, not current framework fixes, proof
of regressions in every later shared SDK state, or public API admission claims.
