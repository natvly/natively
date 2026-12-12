> Historical pre-correction record. See [current report](REPORT.md) for the paired-wallpaper implementation and fresh evidence.

# Bounded chat reproductions

Use the existing approved devices and the standalone launch commands in
[`examples/chat/README.md`](../../../examples/chat/README.md). None of these
instructions authorize creating a device or changing production framework code.

## Visible-message anchor on append

1. Open garden chat. From the header menu choose **Simulate incoming** while at
   the bottom. The new message remains visible.
2. Drag down through the history until an older message is visible near the top.
   Note its text and vertical position.
3. Choose **Simulate incoming** again. The view does not jump to the bottom, but
   the previously visible message shifts upward by the added content height.
4. Choose **Load older messages**. In the tested sequence this prepend preserves
   the current viewport. This result does not repair the append case.

Evidence pairs: `android-reading.png` / `android-incoming-reading.png`,
`ios-reading-older.png` / `ios-incoming-while-reading.png`, followed by the
respective `older` / `older-loaded` captures under `evidence/standalone/`.

The smallest relevant composition is `MessageList`: a reverse
`SingleChildScrollView`, explicitly supplied `ScrollController`, and chronological
Column of keyed, variable-height children. Append a child while scrolled away
from reversed offset zero. No `jumpTo`, timer or scroll-correction loop is used.
The missing requirement is a stable visible-content anchor, distinct from merely
retaining an offset measured from the newest edge.

## Android wrapped text clipped at narrow width / larger scale

1. Open garden chat on the tested Android API 36 target.
2. Optionally reply to the final multilingual message and send **Quoted locally**
   to expose the same text in a quote.
3. Toggle **RTL layout**, **Larger text (1.6×)** and **Narrow body (280)** in the
   header menu. Scroll until the multilingual message is fully inside the history
   viewport.
4. Inspect its last line (`garden!`) and, if present, the same line in its quote.
   The line is cut partway down while space for the following status row remains.

Evidence: `android-rtl-large-narrow.png`, `android-light.png`, `android-dark.png`.
iOS's corresponding fresh screenshot fits the line; this is not a cross-platform
pixel-equality expectation.

Inputs are in `data/local_fixtures.dart`, `presentation/widgets/message_bubble.dart`
and `quoted_message.dart`. The relevant text is:

```text
Perfect 😊
مرحبا بالحديقة — welcome to the garden!
```

The ordinary body uses `TextStyle(fontSize: 16)`, quote text uses 13; both inherit
1.6 scale and RTL under a body maxWidth of 280, history padding 12, directional
bubble inset 36, and bubble padding 12. Quotes add 8 padding. No maxLines,
ellipsis, fixed Text height or explicit clipping is configured. Reduce to this
text/width/style tuple and compare native measured height to the applied frame
before identifying the responsible text-metric conversion or native application
step. Do not solve it by padding every chat bubble with an arbitrary height.

## Historical conditional sibling publication failure

This failure predates relocation; do not describe it as a fresh failure of the
current keyed standalone source. The retained log records its exact stack.

The earlier composer had this structural change without semantic sibling keys:

```text
Column
  if reply != null: ReplyPreview
  Row
    Expanded → native multiline TextField
    Send IconButton
    Dismiss IconButton
```

Selecting a reply inserted the preview before the editor Row. Native publication
threw `Bad state: Coupled removal changed retained native structure` from
`NativeControlRootElement._captureRetainedExits.visit`, through coupled-removal
geometry/publication and engine flush. Android captured the stack; the earlier
iOS interaction also failed to materialize the preview. No claim is made that
both platforms independently produced that captured Android stack.

For a focused regression, use the current `MessageComposer` in a disposable test
fixture with the `reply-preview` and `composer-editor-row` sibling keys omitted;
select a reply while an editor is mounted. Keep the editor/controller alive at
the parent for the identity-retention case. Also test the ordinary unkeyed case,
where incompatible positional children may legitimately be disposed/recreated.
Neither case should produce an internal publication invariant exception.

The final example explicitly keys the composer, its two semantic sibling slots
and its editor. That expresses the identity it needs; it does not establish that
the underlying unkeyed publication failure is fixed. Two mounted tests protect
reply transitions and delivery updates in the keyed composition. The smallest
framework investigation belongs at reconciliation/materialization ownership,
not a second app state machine.

## Repeating the QA helpers

`AndroidQA.mjs` takes `tap LABEL`, `text TEXT`, `capture NAME` or `list`. It selects
`emulator-5554`, rejects invisible/inverted bounds and captures into `/tmp`.
It is intentionally scoped to this device's 1280×2856 display. For multiline
input, send Enter with adb keyevent 66 between lines. Its settling delay exists
only in the test helper.

`ChatUITests.swift` is a test-control XCTest source, targeting
`dev.natively.example.chat`. Use an existing approved test-control project with
this source, the exact iOS simulator destination, `-parallel-testing-enabled NO`,
`-maximum-concurrent-test-simulator-destinations 1` and
`-collect-test-diagnostics never`. It does not build the chat app; first build
and install the app through the normal Natively workflow. Export attachments
with `xcrun xcresulttool export attachments --path RESULT.xcresult --output-path OUT`.
Keep recordings/screenshots separate by run; keyboard visibility must be checked
from the whole-display screenshot and reported frame, not AX existence alone.
