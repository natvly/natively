<div class="start-preview">
  <div class="start-preview-intro">
    <p>The Counter starts at <strong>Count: 0</strong>. Tap <strong>Add one</strong> to see it change to <strong>Count: 1</strong>. Then edit the label in Dart and see the new text with the count still in place.</p>
    <ul class="start-targets" aria-label="Choose a platform" role="list">
      <li><a href="#ios">Set up iOS</a></li>
      <li><a href="#android">Set up Android</a></li>
    </ul>
  </div>
  <figure class="start-capture">
    <img src="/assets/getting-started/counter-ios.webp" width="440" height="210" alt="The Counter app displaying Count: 0 above the native Add one button.">
    <figcaption>Counter on iOS 26.4 Simulator</figcaption>
  </figure>
</div>

## Prepare your development machine

Start from a Natively source checkout with Git and stable Dart 3.12 or later in the Dart 3 series. Install the tools for the platform you want to run on first.

### iOS

Use macOS with Xcode. Boot an existing iOS simulator in Xcode, or connect an iPhone with development signing configured. For a simulator, `xcrun simctl list devices booted` should show the device. Then [create and run the app](#create-and-run-the-app).

### Android

Install Java 17 or later and the Android SDK with platform 36, NDK `28.2.13676358`, CMake `3.22.1`, and adb. Start an emulator or connect a device with USB debugging enabled. Run `adb devices` and confirm its status is `device`.

## Create and run the app

From the Natively checkout, add its CLI to your shell's PATH. These commands create **My Counter** beside the checkout, install its Dart dependencies, and list the available devices. The project includes a matching copy of the Natively SDK and native projects.

{{quick-start}}

### Add the Counter source

[Download the Counter](/examples/first_app.dart) and use it to replace `lib/main.dart` in **My Counter**. The [full source](#write-a-counter) is also shown below.

### Run on your device

From **My Counter**, replace `DEVICE_ID` with an ID from `natively devices`.

```bash Terminal
natively run -d DEVICE_ID
```

The first run can take longer while the CLI prepares its runtime. Once the app opens, tap **Add one** once. The label changes to **Count: 1**. If the device is missing or the toolchain fails to start, run `natively doctor` from the app directory. See [CLI diagnostics](/contracts/cli/#diagnostics-and-maintenance).

## Make your first edit

Leave the run session attached. In `lib/main.dart`, change `Text('Count: $_count')` to `Text('Total: $_count')` and save. Press `r` in the terminal. The app shows **Total: 1** if you tapped once before reloading. Tap **Add one** again to see **Total: 2**.

Press `R` to restart the Dart app and start the count at zero. After changing Swift, Kotlin, or other native code, stop the app and rebuild.

## Write a counter

`NativeApp` starts the app. The page's `State` stores the count. The `TextButton` callback uses `setState` to update that value and rebuild the label.

{{example:first_app.dart}}

Next, [build a contact row](/widgets/) to learn layout or [build a profile editor](/forms/) to practice state and native keyboard input.

## Build a debug artifact

Choose the command for your platform.

```bash Android
natively build apk --debug
```

```bash iOS Simulator
natively build ios --debug --simulator
```

See [CLI build targets](/contracts/cli/#build-a-distribution-artifact) for app bundles, IPA exports, and signing. Check [SDK and host versions](/compatibility/#match-the-sdk-and-hosts) before updating the app's bundled SDK.
