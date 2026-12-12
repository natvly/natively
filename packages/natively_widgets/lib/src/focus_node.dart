// FocusNode abstraction for Natively.
//
// Conforms to docs/API_FIDELITY.md, docs/TEXT_INPUT.md, and the Flutter 3.47.2 baseline.

import 'package:natively_foundation/natively_foundation.dart';

/// An interface for elements that can accept focus commands from a [FocusNode].
abstract interface class FocusClient {
  /// Whether this mounted client may be selected by implicit focus traversal.
  bool get isEligibleForFocusTraversal;

  /// Requests focus on the underlying native platform view.
  ///
  /// [restoreSelection] is used by action-key traversal to replay the
  /// controller's last platform-reported selection after the destination
  /// editor becomes active. The native editor remains the source of that
  /// selection; this only prevents responder acquisition from replacing it.
  void requestNativeFocus({bool restoreSelection = false});

  /// Resigns focus on the underlying native platform view.
  void resignNativeFocus();
}

/// An object that can be used by a stateful widget to obtain the keyboard focus
/// and to handle keyboard events.
///
/// In Natively, [FocusNode] is backed by the real native focus systems:
/// - On iOS: editor responder requests, or UIKit focus-system requests for buttons.
/// - On Android: `requestFocus()` and `clearFocus()`.
class FocusNode with ChangeNotifier {
  /// Creates a focus node.
  FocusNode({String? debugLabel, bool canRequestFocus = true})
    : this._(debugLabel, canRequestFocus);

  FocusNode._(this.debugLabel, this._canRequestFocus);

  /// A label for debugging purposes.
  String? debugLabel;

  /// If true, this focus node may request primary focus.
  bool get canRequestFocus => _canRequestFocus;
  bool _canRequestFocus;

  /// Disabling requests clears any pending request and asks a focused control
  /// to relinquish focus. Enabling requests does not itself request focus.
  set canRequestFocus(bool value) {
    if (_canRequestFocus == value) return;
    _canRequestFocus = value;
    if (!value) {
      _requestPending = false;
      if (_hasFocus) {
        unfocus();
      }
    }
    notifyListeners();
  }

  bool _hasFocus = false;
  bool _requestPending = false;
  FocusClient? _client;

  /// Whether this node currently owns focus.
  bool get hasFocus => _hasFocus;

  /// Whether this node has primary focus.
  bool get hasPrimaryFocus => _hasFocus;

  /// Attaches a [FocusClient] to this node.
  void attachClient(FocusClient client) {
    _client = client;
    if (_requestPending && canRequestFocus) {
      _requestPending = false;
      client.requestNativeFocus();
    }
  }

  /// Detaches the [FocusClient] from this node.
  void detachClient(FocusClient client) {
    if (identical(_client, client)) {
      _client = null;
    }
  }

  /// Requests focus on this node and its attached native view.
  void requestFocus() {
    if (!canRequestFocus) return;
    if (_client != null) {
      _client!.requestNativeFocus();
    } else {
      _requestPending = true;
    }
  }

  /// Resigns focus on this node and its attached native view.
  void unfocus() {
    if (_client != null) {
      _client!.resignNativeFocus();
    } else {
      _requestPending = false;
    }
  }

  /// Updates the focus state and notifies listeners if it changed.
  void setHasFocus(bool value) {
    if (_hasFocus == value) return;
    _hasFocus = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _client = null;
    _requestPending = false;
    super.dispose();
  }

  @override
  String toString() =>
      '${objectRuntimeType(this, 'FocusNode')}(${debugLabel ?? ''}, hasFocus: $hasFocus)';
}
