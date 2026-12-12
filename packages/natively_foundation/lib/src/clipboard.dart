// Clipboard platform service abstraction and Flutter-compatible API for Natively.
//
// Conforms to docs/API_FIDELITY.md, ADR-0020, and the pinned Flutter 3.47.2 baseline.

/// Data stored on the platform clipboard.
class ClipboardData {
  /// Creates data for the clipboard.
  const ClipboardData({required this.text});

  /// Plain text content.
  final String text;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is ClipboardData && other.text == text);

  @override
  int get hashCode => text.hashCode;

  @override
  String toString() => 'ClipboardData(text: "$text")';
}

/// Abstract contract for platform clipboard services.
///
/// Implemented by [DefaultInMemoryClipboardService] for headless testing and
/// by `FfiClipboardService` in `natively_ffi` for real platform interaction.
abstract interface class ClipboardPlatformService {
  /// Writes [data] to the clipboard.
  void setData(ClipboardData data);

  /// Retrieves data from the clipboard in the specified [format].
  ///
  /// Returns `null` if the clipboard is empty or does not contain data in
  /// the requested format.
  ClipboardData? getData(String format);

  /// Returns whether the clipboard currently contains plain text strings.
  bool hasStrings();
}

/// In-memory clipboard service implementation used by default when running
/// in unit test environments without native FFI bindings.
class DefaultInMemoryClipboardService implements ClipboardPlatformService {
  String? _text;

  @override
  void setData(ClipboardData data) {
    _text = data.text.isEmpty ? null : data.text;
  }

  @override
  ClipboardData? getData(String format) {
    if (format != Clipboard.kTextPlain) {
      return null;
    }
    final text = _text;
    if (text == null) {
      return null;
    }
    return ClipboardData(text: text);
  }

  @override
  bool hasStrings() {
    final text = _text;
    return text != null && text.isNotEmpty;
  }
}

/// An interface to the platform's clipboard.
///
/// Accesses system pasteboards (`UIPasteboard` on iOS, `ClipboardManager` on
/// Android) through the active [ClipboardPlatformService].
abstract final class Clipboard {
  Clipboard._();

  /// Plain text format identifier.
  static const String kTextPlain = 'text/plain';

  static ClipboardPlatformService? _instance;

  /// The active clipboard platform service.
  ///
  /// Defaults to [DefaultInMemoryClipboardService] if no service has been
  /// registered (e.g. outside of `runApp`).
  static ClipboardPlatformService get instance =>
      _instance ??= DefaultInMemoryClipboardService();

  /// Sets the active clipboard platform service.
  static set instance(ClipboardPlatformService service) {
    _instance = service;
  }

  /// Resets the clipboard service to default uninitialized state.
  static void reset() {
    _instance = null;
  }

  /// Stores the given [data] on the clipboard.
  ///
  /// This operation is synchronous and completes before returning.
  ///
  /// An empty string clears Natively's plain-text clipboard content.
  static void setData(ClipboardData data) => instance.setData(data);

  /// Retrieves data from the clipboard in the given [format].
  static ClipboardData? getData(String format) => instance.getData(format);

  /// Returns whether the clipboard contains plain text.
  static bool hasStrings() => instance.hasStrings();
}
