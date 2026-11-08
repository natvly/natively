# Local chat lab

Standalone Natively application; fictional garden messages and a local sample photo,
with no backend.
App identifier on both platforms: `dev.natively.example.chat`.

From the repository root:

```sh
cd examples/chat
../../bin/natively pub get
../../bin/natively run -d emulator-5554 -t lib/main.dart
../../bin/natively run -d 394B2939-328F-412D-9199-74C45E9164E6 -t lib/main.dart
```

Run one platform at a time. These IDs are the existing approved Pixel 9 Pro / API 36
and iPhone 18 Pro Max / iOS 27 used for this task. Use `../../bin/natively devices`
to choose another already-approved available target. Commands do not create devices.

```sh
../../bin/natively build apk --debug -t lib/main.dart
../../bin/natively build ios --simulator --debug -t lib/main.dart
```

The repository CLI selects the verified managed Flutter Zero runtime. Platform
runners were generated with
`bin/natively create chat --output examples --org dev.natively.example`, then
reduced to this app. Package overrides and native
source references point to the repository SDK, as in the existing Counter example.
Android's four CMake symbol aliases bind the unique launcher package to the shared
JNI source without copying or changing that source. No signing team is configured.
No Counter Dart source, personal assets, associated domains or provisioning files
are part of this app.

## Structure

- `lib/main.dart`: composition root; explicitly constructs each local conversation.
- `lib/features/chat/domain/`: immutable message model and conversation repository boundary; pure Dart.
- `lib/features/chat/data/`: deterministic memory repository and fictional fixtures; depends on domain.
- `lib/features/chat/presentation/chat_controller.dart`: send/receive, history, reply and delivery actions; retains framework-free row data using the repository's message revision.
- `lib/features/chat/presentation/message_rows.dart`: immutable reverse row projection and semantic key lookup; depends only on the domain model.
- `lib/features/chat/presentation/`: home, chat, details and native-menu fallback screens.
- `lib/features/chat/presentation/widgets/`: header/options, list, bubble, quote, status, separator, composer and reply preview, each in its own file.
- `lib/shared/widgets/contact_avatar.dart`: local photo, circular crop, ring and initials fallback.

Widget constructors receive data/callbacks. Chat State owns the scroll controller;
composer State owns editing/focus controllers. Stable message and composer keys
survive compatible updates. UIKit/Android own editing, IME, native scrolling,
menus and navigation. Opening details retains this conversation; leaving for home
disposes it, and reopening explicitly creates a new one.

## Appearance and assets

The existing system-driven `Theme.brightnessOf(context)` selects
`assets/garden-doodles-light.png` in light mode and `assets/garden-doodles.png`
in dark mode. Both original rasters remain unchanged. The shared rendering uses
scale 2.4 (522.5 logical pixels per square tile), no fitting/stretching, top-left
placement and repeating tiles. Opacity is 0.18 in light mode and 0.28 in dark mode.
The managed `natively.assets` directory entry packages both wallpapers and the
CC0 sunflower sample photo and licensed delivery images; no parallel platform
asset copier is used. Android retains `Icons.done_all`. iOS uses the same glyph
from the existing licensed Material Icons font as a small managed image.
See [asset provenance](assets/PROVENANCE.md).

Presentation colors update on the same inherited theme notification. Theme changes
reuse the conversation, composer State, editor/focus controllers, history controller
and stable native node IDs. There is no restart, theme-specific key or replacement
conversation. Scaffold owns keyboard avoidance; the chat does not apply a second
keyboard inset.

The ordinary screen contains no per-message reply buttons or validation controls.
Open **Call and chat options → Development tools** for fixture actions, reply
selection, history loading and narrow/large/RTL checks. Native contextual menus on
arbitrary message bubbles are not currently admitted by the SDK. Attachment,
sticker, camera, microphone and call actions open an explanation of their absence.

From the repository root:

```sh
dart format examples/chat/lib test/unit/chat_example_test.dart test/unit/chat_example_identity_test.dart test/unit/chat_example_boundaries_test.dart test/unit/chat_message_rows_test.dart test/fixtures/chat_history_fixture.dart
dart analyze examples/chat/lib test/unit/chat_example_test.dart test/unit/chat_example_identity_test.dart test/unit/chat_example_boundaries_test.dart test/unit/chat_message_rows_test.dart test/fixtures/chat_history_fixture.dart
dart test test/unit/chat_example_test.dart test/unit/chat_example_identity_test.dart test/unit/chat_example_boundaries_test.dart test/unit/chat_message_rows_test.dart
```

[Interaction evidence and framework gaps](../../docs/tasks/chat_example_2026-11-07/REPORT.md).
History uses native-backed `ListView.builder`, variable-height keyed rows and
key-to-index lookup. The controller prepares data references, date boundaries and
index lookup together once per observed message revision. Unrelated rebuilds reuse
all three; widgets are still constructed by the delegate. The repository mutates
private storage in place and exposes immutable snapshots, so invalidation uses its
explicit revision rather than list identity or length. Message edits, delivery,
membership and ordering changes must advance that revision.

The deterministic 1,000-message test fixture lives outside the app. The report
separates preparation frequency, model laziness, actual application checks and
remaining framework limitations. These tests do not establish faster native scrolling.
