# Independent native fitting probes

These deliberately import no Natively code and use no Natively factories/fitter.
Their colored reservations expose preferred versus native-allocated space.
The application acceptance fixtures separately validate input and hosted pixels.

Android: use JDK 17+, SDK 36 and Gradle compatible with AGP 9.1.1 (the existing
example wrapper was used). From `reference/android`, invoke that wrapper with
`-p "$PWD" :app:assembleDebug`, then install `app/build/outputs/apk/debug/app-debug.apk`
on a named emulator. Launch `dev.natively.avatarsizing/.SizingActivity`. The probe
records empty reservation, preferred size, unchanged repeat, narrow row, content
change and removal at 400ms intervals. Read `files/geometry.json` with `run-as`.
Its pinned dependencies are in the retained Gradle files; generated local SDK,
Gradle cache and build outputs are intentionally ignored.

UIKit: compile `ios/main.swift` as a small simulator application with UIKit,
a generated Info.plist (`CFBundleExecutable=AvatarReference`, unique bundle ID,
`LSRequiresIPhoneOS=true`, `UILaunchScreen={}`), simulator SDK, arm64 target
`arm64-apple-ios16.0-simulator`, and no Natively libraries. The tested build used
Xcode's `swiftc`, an ad-hoc signed `AvatarReference.app` and bundle identifier
`dev.natively.avatarreference`. Install and launch it only on the selected
simulator. It records `Documents/geometry.json` after about four seconds. Capture
between 1.4 and 1.8 seconds for the normal preferred-size state; later samples
narrow its containing navigation view to 260 points, attach/clear search and
remove custom items. Native image geometry is intentionally separate from hosted
content geometry. This initial probe predates the corrected allocation. Use
`ios/fitting.swift` for the matched ordinary-image/reservation comparison and
`ios/overflow.swift` for the independent already-open More snapshot check.
Their current results and limits are recorded in the parent report.

Current retained geometry is in `../evidence/`. Reference sampling/removal is not
an application input test. The host application fixtures and XCUITest/Android
instrumentation are separate evidence, with both final flows reaching counter 51.
