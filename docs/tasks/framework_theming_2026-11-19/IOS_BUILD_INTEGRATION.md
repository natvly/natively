# iOS theme source integration

19 November 2026. Normal Chat simulator build passed; no scratch source insertion.

Existing abstractions inspected:
- CreateCommand copies examples/counter/ios as the authoritative iOS template,
  vendors native sources, and rewrites their paths for the generated application.
- RunCommand and BuildCommand synchronize assets and links, then invoke the managed
  Flutter Zero runtime. They do not regenerate Xcode Swift source membership.
- The four maintained example project.pbxproj files explicitly list native sources.
- native/ios/Package.swift uses the Swift package's automatic source discovery.

Reason a new abstraction is necessary:
- None. Register the new source in the existing project/template owners. A new
  source generator or runtime build workaround is unnecessary for this correction.

NativelyThemePalette.swift was absent from all four maintained Xcode projects.
Added its file reference, group membership, build file and Sources membership to
counter (the create template), chat, image_composition and scroll_parity. Existing
concurrent project edits were preserved. No other native Swift source was missing
from those four projects.

Expanded the existing CLI creation test from six selected native filenames to the
full native/ios/Sources/NativelyIos Swift inventory. It checks the generated
project, vendored source files, and all four maintained example projects. This
protects template and maintained-project drift when another native source appears.

Validation:
- `dart test test/create_test.dart` in packages/natively_cli: all six tests passed,
  including external-directory creation with spaces.
- `plutil -lint` on all four project files: all passed.
- Normal Chat invocation from examples/chat:
  `dart run ../../packages/natively_cli/bin/natively.dart build ios --simulator --debug`
  synchronized 28 assets, used the verified cached managed runtime
  `0.1.0-c61ae743ad8c7cf5ebd3152dd62442708f9987c7-bcaa7a6fdb8b4cf18ea6b935e1db6a70fd3945ac`,
  and completed the Xcode build in 34.0 seconds. Output:
  `examples/chat/build/ios/iphonesimulator/Runner.app`.
- No simulator was launched/created and no temporary source list was injected.
- No unrelated concurrent blocker appeared in this normal build. The earlier
  macOS Swift-package UIKit reference blocker is a separate validation scope.

Other examples received source-inventory/project validation, not full builds.
This proves build integration, not complete theme behavior or visual acceptance.
The build is a normal application product, not a disposable measurement project.
