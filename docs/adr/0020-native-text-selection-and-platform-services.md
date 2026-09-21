# ADR-0020: Native Read-Only Text Selection and Platform Service Architecture

- Status: Accepted for Phase 12
- Scope: `SelectableText`, `Text`, `Clipboard`, native hosts (`native/ios`, `native/android`), FFI transport
- Relates to: ADR-0002 (Stable C ABI), ADR-0003 (Single Mutation Pipeline), ADR-0006 (Native-First Capability Model), ADR-0012 (Native Text Measurement and Styling), ADR-0016 (Environment & Viewport Insets)

## Context

Natively is a native UI framework where structural layout is computed in Dart, but rendering and platform interactions are delegated to real native platform views (`UIView` / `View`) via FFI.

Phase 12 introduces read-only text selection and programmatic clipboard access with the following requirements:
1. Selection must be owned entirely by the native platforms (UIKit and Android). Natively must not custom-render selection handles, magnifiers, selection highlights, or copy menus.
2. Plain `Text` must remain non-selectable and lightweight.
3. Compatible Dart rebuilds must preserve native view identity and active selection state.
4. Programmatic clipboard access is a platform service, not a view node, and must establish a clean architectural precedent for future non-view services.
5. The public Dart API must follow Flutter API fidelity principles without exposing fake or unsupported parameters.

## Decision

### 1. Selection Architecture: `SelectableText` vs `Text`

- Plain `Text` continues to map to non-selectable controls (`UILabel` on iOS, non-selectable `TextView` on Android).
- A dedicated `SelectableText` widget is introduced, mapping to `NativeViewType('UITextView')`.
- On iOS:
  - UIKit primitive: `UITextView` configured with `isEditable = false`, `isSelectable = true`, `isScrollEnabled = false`, `textContainerInset = .zero`, `textContainer.lineFragmentPadding = 0`, and `backgroundColor = .clear`.
  - This provides native iOS selection handles, magnifier loupe, accessibility (VoiceOver), and native contextual edit menu (`UIEditMenuInteraction` / `UIMenuController` with Copy, Select All, Share).
  - Because `isEditable = false`, the control never invokes the virtual keyboard or allows text editing.
- On Android:
  - Android primitive: `TextView` configured with `setTextIsSelectable(true)`, zero padding, and disabled font padding.
  - This provides native Android selection handles, floating action mode toolbar (Copy, Select All, Share), and TalkBack accessibility while keeping the control strictly read-only.
- Selection interaction stays completely native: handle drags and menu actions do not stream high-frequency events over FFI to Dart.

### 2. Native View Identity Preservation

In Natively, `NativeControlElement` holds an immutable `NativeNodeId`. When a compatible rebuild occurs (matching `runtimeType` and `key`):
1. `Widget.canUpdate` returns `true`.
2. The element retains the same `NativeNodeId`.
3. Only changed properties (e.g. `text`, `textColor`, `fontSize`, `textAlign`) generate `SetProperty` mutations in the mutation batch.
4. No `DeleteNode` or `CreateNode` is emitted.
5. The native host updates properties on the existing live view instance.
6. The native selection state remains active on the live view across unrelated parent state rebuilds.
7. If `SelectableText` is replaced by an incompatible widget (such as `Text`), `canUpdate` returns `false`, causing the element to unmount and emitting `DeleteNode` to clean up the native view.

### 3. Non-View Platform Services: `Clipboard`

Clipboard is a system capability, not a visual tree element. Treating it as a `NativeNode` with `CreateNode` / `SetFrame` would be an architectural antipattern.

We establish the **Platform Service Pattern**:
1. **Abstract Contract**: `ClipboardPlatformService` is defined in `natively_foundation` with methods `setData(ClipboardData data)`, `getData(String format)`, and `hasStrings()`.
2. **Public Static Surface**: `Clipboard` (in `natively_foundation`, exported by `package:natively/natively.dart`) delegates to `Clipboard.instance`.
3. **In-Memory Default**: `DefaultInMemoryClipboardService` provides an in-memory implementation for unit testing without requiring platform hosts or FFI.
4. **FFI Transport**: `FfiClipboardService` (in `natively_ffi`) implements `ClipboardPlatformService` via the stable C ABI. Reads use a size-query-then-exact-allocation protocol; host failures propagate to Dart instead of being interpreted as an empty clipboard:
   - `natively_<platform>_clipboard_set_text(const uint8_t* utf8_bytes, uint64_t len)`
   - `natively_<platform>_clipboard_get_text(uint8_t* out_buffer, uint64_t capacity, uint64_t* out_len)`
   - `natively_<platform>_clipboard_has_text()`
5. **Host Implementations**:
   - iOS uses `UIPasteboard.general`.
   - Android uses `ClipboardManager` via JNI and `NativelyAndroidBridge`.
6. **Composition Root**: In `packages/natively/lib/src/bootstrap.dart`, `runApp` configures `Clipboard.instance = FfiClipboardService(bindings: bindings)`, and runtime/session teardown or failed bootstrap resets the service so stale bindings cannot outlive their native host.
7. **Empty text contract**: `ClipboardData(text: '')` clears Natively's plain-text clipboard content. Both the in-memory test service and native services return no data and `hasStrings() == false` afterwards.

This pattern cleanly decouples the pure framework packages from FFI and establishes the template for future non-view services (e.g., haptics, sensors, system dialogs).

### 4. Directionality and Text Alignment

`SelectableText.textDirection` is a real native-backed property. Dart resolves the effective explicit/ambient direction and sends it to the host; UIKit applies semantic content direction to `UITextView`, and Android applies `View.TEXT_DIRECTION_LTR` / `View.TEXT_DIRECTION_RTL` to the selectable `TextView`. `TextAlign.start` and `TextAlign.end` continue to resolve against that direction before crossing the ABI.

Phase 12 admits `TextAlign.left`, `right`, `center`, `start`, and `end`. `TextAlign.justify` is intentionally not exposed yet because native Android justification is not available across the full supported Android API range without silently degrading to non-justified text.

### 5. Unified Rich Text Architecture: `InlineSpan`, `TextSpan`, `Text.rich`, and `SelectableText.rich`

Phase 12 extends the read-only text system with a unified, cross-platform rich-text architecture:
1. **Public Surface**:
   - `InlineSpan` (abstract root) and `TextSpan` (text, children, style).
   - `Text.rich(InlineSpan textSpan, ...)`: Read-only display rich text rendered via `UILabel` on iOS and `TextView` on Android.
   - `SelectableText.rich(TextSpan textSpan, ...)`: Native selectable rich text rendered via `UITextView` on iOS and selectable `TextView` on Android.
2. **Single Source of Truth**:
   - A single recursive flattening algorithm (`FlattenedText.fromSpan`) converts the span tree into a canonical list of UTF-16 style runs (`TextRun`) with deterministic run coalescing.
   - The same flattened model produces both layout metric runs (`TextRunMetrics` for `natively_layout`) and native property values (`NativeAttributedText` for `natively_native_model`).
3. **Render-Only Separation & Invalidation**:
   - Properties that affect layout geometry (fontSize, fontWeight, fontStyle, fontFamily) are included in `TextRunMetrics`.
   - Render-only properties (color) are excluded from `TextRunMetrics`.
   - Modifying a span's color updates the native view via an in-place `SetProperty` mutation without marking layout dirty or remeasuring.
4. **Fast Path Preservation**:
   - Plain `Text('plain')` and `SelectableText('plain')` continue using the lightweight string property path without span allocations. The current NATM v2 transport carries `spanCount = 0` for plain measurement requests.
5. **Binary Wire & Measurement Protocols**:
   - Mutation Wire Protocol: Added tag `0x08` (`ATTRIBUTED_TEXT`) encoding UTF-8 text and styled runs with explicit bounds checking. Plain and rich content both use the single logical native `text` property; its typed value is either `STRING` or `ATTRIBUTED_TEXT`, preventing ordering-dependent plain↔rich transitions.
   - Native Text Measurement Protocol (`NATM`): Bumped version to `2`, encoding optional styled measurement spans per request. Native hosts (`native/ios` and `native/android`) accept both v1 and v2 for robust backwards compatibility.
6. **Native Host Mapping & View Identity**:
   - iOS: `UILabel.attributedText` and `UITextView.attributedText` are updated via `NSAttributedString`.
   - Android: `TextView.text` is updated via `SpannableStringBuilder` with `AbsoluteSizeSpan`, `CustomTypefaceSpan`, and `ForegroundColorSpan`.
   - Compatible updates preserve existing native view instances; changing rich text or styles does not recreate the native view.
   - `SelectableText.rich` preserves full native operating system text selection across multiple styled runs.


### 6. Phase 12 API-fidelity closure

Before Phase 12 is considered complete, the full pinned Flutter 3.47.2 constructor/property surfaces introduced or materially extended by the phase (`InlineSpan`, `TextSpan`, `Text`, `Text.rich`, `SelectableText`, and `SelectableText.rich`) are classified in `docs/API_FIDELITY.md`. Missing Flutter parameters are not treated as implicitly unsupported. Each is either admitted now, deferred to an explicit later native subsystem, or not admitted with a native-capability reason.

The final additional admitted surface is:

- `enableInteractiveSelection`: direct native selection toggle (`UITextView.isSelectable` / `TextView.setTextIsSelectable`) while retaining the same native control identity. Android uses a stable `NativelySelectableTextView` subclass so the logical type does not depend on the mutable `isTextSelectable` flag.
- `selectionEnabled`: public getter equivalent to `enableInteractiveSelection`.
- `onTap`: native event delivery. UIKit attaches a tap recognizer with `cancelsTouchesInView = false` so Natively does not steal `UITextView`'s selection gestures.
- `semanticsLabel`: native accessibility label (`UIView.accessibilityLabel` / Android `View.contentDescription`).
- `Text` and `Text.rich` share the same admitted alignment, directionality, and semantics-label properties as the non-selection part of `SelectableText`.

Flutter `selectionColor` is intentionally not admitted. Android exposes a direct highlight-colour property, but UIKit does not expose an equivalent simple `UITextView` selection-highlight property with the same semantics. Implementing uniform Flutter-style selection painting would require Natively-owned selection highlight UI, which this ADR rejects. Platform-native selection colours therefore remain intentionally adaptive.

Focus ownership (`focusNode`, `autofocus`) and public selection-range callbacks (`onSelectionChanged`) are deferred to Phase 13 because they require the framework-level focus/selection model used by native text input. This is a scheduling decision with known native capabilities, not an unsupported-platform claim.

### 7. `SelectionArea` and `WidgetSpan` Decision

Flutter's `SelectionArea` enables selection to span across multiple separate text widgets, and `WidgetSpan` allows arbitrary inline widgets within text spans.

In native UIKit and Android:
- Neither platform supports cross-view selection handles across disjoint `UIView` or `TextView` instances natively.
- In both platforms, text selection is strictly scoped to a single text-input/responder view.
- To simulate cross-view selection, Natively would have to build a custom-rendered selection engine, custom hit testing, custom selection handles, custom overlay views, and custom menu coordination.
- `WidgetSpan` would require inline subview embedding, layout negotiation between Dart structural layout and native text layout systems, and attachment lifecycle coordination.

Per Natively's core design principles ("Selection must be owned by UIKit and Android; Natively must not custom-render selection highlights, selection handles, magnifiers, or copy menus"), `SelectionArea` and `SelectableRegion` are **not admitted**. `WidgetSpan` is also **not admitted at this time**: no cross-platform native implementation path has yet been established that satisfies Natively's capability gate. It may only be reconsidered after such a native mapping is proven.

## Consequences

- Phase 12 provides a complete vertical slice of:
  1. Plain read-only text (`Text`)
  2. Rich read-only text (`Text.rich`, `InlineSpan`, `TextSpan`)
  3. Plain selectable text (`SelectableText`)
  4. Rich selectable text (`SelectableText.rich`)
  5. Platform clipboard (`Clipboard`)
- Native view identity and active selections survive compatible Dart rebuilds.
- Monorepo dependency boundaries are preserved: pure framework and widget packages do not depend on `dart:ffi`.
- `WidgetSpan`, `SelectionArea`, and `SelectableRegion` are explicitly marked not admitted/unsupported and documented with platform constraints. They are not automatic future roadmap work.
