# AppBar Search entry hot reload

The actual Chat app on Android reproduced the error when a debugger hot reload
changed `.icon` to `.field`. The VM loaded the edit successfully. The Dart
AppBar then rejected the change before child reconciliation could start.

The framework uses the entry as the existing Search child's identity. A
different entry creates a new Search owner through ordinary child
reconciliation and retains the AppBar. The app owns the controller and
receives its current query and valid selection on the replacement. The
outgoing native editor, composition and results retire with their owner.
The replacement starts closed. The native host's existing guards,
callback routing, release authority, capability negotiation and ABI stay
in use. The [approved amendment](../adr/0044-appbar-search-entry-replacement.md)
records the contract and the native presentation boundary.

The existing AppBar, Search Control Element, NativeControlRoot, controller
listener and host teardown paths own this change. The implementation adds
a key to the existing child and clears the outgoing composition on the
reused controller after attachment. Existing UIKit and Android owners still
run presentation, dismissal, editing, keyboard and result-container
interaction. The pinned Flutter 3.47.2 AppBar API inventory remains in force.
AppBarSearch and its entry choices are Natively extensions.

## Verification

- 118 targeted Dart tests passed. The new checks cover idle, opening, open,
  dismissing and closed on both host mappings with both results retention
  policies. They check AppBar and body identity, retired results and
  composition, preserved controller and selection, and old activity and
  results events. A pre-entry-capability host preserves its adaptive owner
  when an explicit entry is rejected. Scoped Dart analysis was clean.
- Actual Natively debugger hot reload ran on the approved Pixel 9 Pro
  Android 16 / API 36 and iPhone 17 Pro iOS 26.4. Scratch copies of Chat
  used their real navigation, AppBar and editor, with test-only controls
  for observing the controller and lifecycle. The sequence changed
  `.icon` → `.field` while idle, `.field` → `.none` while open and
  `.none` → `.adaptive` immediately after requesting native close.
  Both disposal policies were exercised. The mounted Chat State and
  controller identities stayed the same. Each replacement closed the
  outgoing lifetime and opened fresh results on explicit request.
- Ordinary updates in the same native apps changed `.adaptive` → `.none`
  and `.none` → `.icon` with an open editor. Each platform reopened the
  replacement on a fresh explicit request. All observed openings came
  from those explicit requests. UIKit declined an immediate request in
  a separate probe while the outgoing editor still owned the presenter.
  A request after the dismissal settled opened the new editor.
- Existing native editing choices still apply after replacement. For
  example, UIKit direct dismissal cleared the query before the reload
  committed. The replacement carried the resulting empty value. Android
  placed the caret at the end when opening a connected native field,
  after retaining the selected range at the point of replacement.

The legacy capability branch was verified in Dart. Native device evidence
covers the named Android and iOS simulators. New Search windows and
screen-reader behavior outside the inspected Chat configuration remain
outside this verification.
