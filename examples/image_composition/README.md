# Image composition

A separate Natively application using exact managed assets, a process-local HTTP
fixture, ordinary clipping/initials and ordinary native IconButtons. No external
image server or personal asset is needed. Application ID:
`dev.natively.example.imagecomposition`.

From this directory, with Natively's configured managed runtime:

```sh
dart pub get
dart run ../../packages/natively_cli/bin/natively.dart run -d EXISTING_DEVICE_ID
```

Select an existing idle simulator/emulator. Building without running:

```sh
dart run ../../packages/natively_cli/bin/natively.dart build apk
dart run ../../packages/natively_cli/bin/natively.dart build ios --simulator
```

The source control cycles delayed A → square B → A → HTTP failure → invalid bytes
→ wide success. The first source takes three seconds; others take 700 ms. Native
caching can make revisits faster. Initials remain visible during acquisition and
after failure. A successful frame replaces them without another request. Rapid
source changes exercise cancellation and stale-request protection. Equal providers
retain the current request/result; use a new key to retry an unchanged failure.

Controls change avatar size, direction, theme, text scale, button enabled state
and removal/reinsertion. Body/list content and large AppBar leading/actions share
the same classes. Scrolling exercises collapsed native chrome. The toolbar button
adds one to the counter; the body button adds ten.

`Use asset avatars` swaps body, list and button avatars to the managed square
asset and the AppBar leading image to the network source. Switch back with
`Use network avatars`. The geometry gallery shows source scale 2, a 16-wide
constraint, all seven fits and directional alignment/mirroring under the same
inputs.

Removal disposes the body, list and button avatar Image children while retaining
their ordinary clips, button controls and list rows. The separate managed asset
probes and AppBar leading image remain visible. The theme
control changes the application initials from green to blue; native system chrome
keeps its system appearance. Large text uses a 1.6 scale.

`ProfileAvatar`, `ProfileInitials`, `ProfileAction` and `ProfileRow` are ordinary
application widgets in [main.dart](lib/main.dart). The essential composition is:

```dart
SizedBox(
  width: 48,
  height: 48,
  child: ClipOval(
    child: Image.network(
      url,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      frameBuilder: (context, child, frame, synchronous) =>
          frame == null ? const ProfileInitials() : child,
      errorBuilder: (context, error, stack) => const ProfileInitials(),
    ),
  ),
)
```

An ordinary `IconButton(icon: ProfileAvatar(...), onPressed: ..., tooltip:
'Open profile')` owns its single accessible action, callback, disabled state and
feedback. The image supplies no gesture recognizer. Image width/height constrain
only its supplied pixels child; the outer SizedBox constrains every builder
branch. Error replacement takes precedence over frameBuilder.

The body button has an outer 48×48 SizedBox because the containing scrolling
Column offers unbounded height. AppBar actions receive bounds from native hosting;
`ProfileAction` therefore resolves directly to IconButton in that slot.

The PNG fixtures are synthetic sRGB color blocks. The JPEG has EXIF orientation 6
(encoded 80×40; displayed 40×80). Android permits cleartext only for 127.0.0.1 to
reach this controlled fixture; normal network examples should use HTTPS.

This is an experimental static-image subset. Density variants, byte-progress,
animated frames, file/memory constructors, request headers and Flutter sampling
controls are not exposed. See the [implementation report](../../docs/tasks/reusable_image_composition_2026-11-07/README.md)
for evidence and remaining acceptance gaps. Phase 15 remains open.

For held responses across hot restart, the task's external fixture can replace
the in-process server using the example-only `IMAGE_ACCEPTANCE_ORIGIN` compile-time
define. See the report's reproduction steps for the server, Android forwarding
and meaningful reload/restart checks. The interactive UIKit lifecycle test skips
unless explicitly enabled; ordinary application integration remains unattended.
