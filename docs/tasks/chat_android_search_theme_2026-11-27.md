# Android Chat search palette

The actual Chat example reproduced the stock MDC surfaces in the idle pill,
the lifted pill and the open editor. Natively passed the complete scheme to
the AppBar, while the associated SearchBar and SearchView kept their
construction colors. A separate Dart bug affected updates with Search open.
The AppBar waited for dirty detached results even though those results do
not participate in its native projection. The results adopted the new
theme while the AppBar's last published palette remained stale.

The host's FragmentActivity inflater also left the clear action's
MDC `app:srcCompat` glyph empty. The Android host now installs MDC's own
vector when that native image slot is empty.

The Android host reuses the existing AppBar descriptor, search association,
SearchBar, SearchView and their native editor. The small paint adapter
bridges MDC 1.14 paint slots that lack retained setters. It works with the
installed shape and native lift progress, leaving the native opacity,
timing, elevation, ripple, focus, transitions and editing interaction in
place. The Dart AppBar resolves its own configuration independently of the
detached results. No new view type, wire fields or public parameters are
needed. The [approved paint contract](../adr/0054-android-appbar-search-paint.md)
records the native roles and precedence.

## On-device paint

Pixel 9 Pro emulator, Android 16 / API 36. The expected roles came from an
independent Flutter 3.47.2 / Dart 3.13.2 ColorScheme.fromSeed run with the
actual Chat configuration. Native layout and interaction were observed
separately in Chat's original entrypoint.

| Search paint | Stock light baseline | Chat light | Chat dark |
| --- | --- | --- | --- |
| Idle pill | `#FEF7FF` | `#EBEFE7` | `#1C211C` |
| Lifted pill | `#E6E0E9` | `#DFE4DC` | `#313631` |
| Active toolbar | `#ECE6F0` | `#E5EAE2` | `#262B26` |
| Active surround | `#F7F2FA` | `#F1F5ED` | `#181D18` |
| Hint and clear | Native default | `#414941` | `#C1C9BF` |
| Query and back | Native default | `#181D18` | `#DFE4DC` |

The open editor remained focused through Quick Settings changes, kept the
entered query and accepted further input. The clear icon rendered in the
expected role in each mode and cleared the query without dismissing the
editor. The actual Chat results kept the warm or dark application surface.
A scratch copy used the same Chat router
and screens with an alternate entrypoint that changed only the root scheme.
While the focused query remained visible, the pink scheme repainted the
toolbar and surround in each brightness. Typing replaced a selection made
before the scheme change. Clearing the complete palette restored the
component's native colors while retaining the active query.

## Regression coverage

The Dart regression fails on the original configuration gate with dirty
results and passes with the correction. It checks the published AppBar
descriptor, retained Search association and independently updated results.
The targeted Dart run passed 71 tests.

The native tests cover the pinned role assignments, native lift endpoints,
clearing while lifted, explicit query precedence, existing default
typography, same editor and Editable, retained selection and composing span,
and absence of synthetic edit or activity events. Nineteen native tests
passed across the focused Search and collapsing AppBar suites. Native
appearance across versions beyond the exercised API 36 emulator, physical
device behavior and manual accessibility acceptance remain outside this
evidence. The Flutter AppBar and ColorScheme inventories keep their
classifications. The supplied Flutter role values are applied to native MDC
components and do not imply Flutter SearchBar or SearchAnchor rendering.

The Android AppBar follow-up is recorded separately in the
[collapsing AppBar report](chat_android_appbar_theme_2026-11-27.md).
