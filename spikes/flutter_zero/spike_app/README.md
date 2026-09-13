# Existing Flutter Zero runner: Phase 4 Counter

The iOS entry point now mounts a genuine Natively Counter StatefulWidget through the framework, Dart layout, incremental native materialisation, binary FFI and canonical UIKit host. Runner owns the platform window/container only. Host sources are compiled by reference from `native/ios/Sources/NativelyIos`.

Use the pinned Flutter Zero checkout recorded in `../RESULTS.md`:

```sh
flutter pub get
flutter build ios --simulator --debug
cd ios
xcodebuild test -workspace Runner.xcworkspace -scheme Runner -destination 'platform=iOS Simulator,name=iPhone 17'
```

Use an installed simulator ID when duplicate names exist. The test uses UIButton action dispatch and verifies same-object UILabel/UIButton retention, fixed frames, incremental materialisation and mutation FFI counts. It also exercises unregister/reset against the retained UIButton.

`flutter_zero_runtime.dart` isolates the fork's restart/reassemble APIs. The platform-neutral RuntimeSession handles deferred/coalesced flush and teardown ordering. Native events never initiate a framework commit before the UIKit callback unwinds.

`lib/feasibility_main.dart` preserves the original disposable feasibility Dart code for historical reference and the unchanged Android spike; it is not the production Counter. The original iOS feasibility host is available in git history. No Android Phase 4 integration is introduced.

See the repository `phase_4_implementation_report.md` for actual tool versions, commands, benchmark environment, and validation limitations.
