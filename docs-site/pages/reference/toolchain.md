## Install the tools for your targets

Use stable Dart 3.12 or later in the Dart 3 series to run the source CLI. On macOS, install Xcode for iOS builds. For Android, install Java 17 or later and use the [setup checklist](/getting-started/#prepare-your-development-machine) for the SDK, NDK and CMake versions.

The first run or build downloads the runtime required by the CLI. Use `natively doctor` to check installation and device setup.

## Match an app to its SDK

A generated app includes its own copy of the Natively SDK and native platform projects. Check that copy when comparing its behavior with a newer checkout. Use `natively version` and keep the Dart SDK files and matching native platform code together when updating the app.
