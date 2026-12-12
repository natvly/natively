part of 'navigator.dart';

/// One single-line native alert editor. Secure fields start empty.
final class AlertDialogField {
  const AlertDialogField({
    required this.id,
    required this.accessibilityLabel,
    this.placeholder,
    this.initialValue = '',
    this.obscureText = false,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.done,
    this.textCapitalization = TextCapitalization.none,
  });

  /// Stable key in the submitted fields map.
  final String id;

  /// Spoken name of the native editor.
  final String accessibilityLabel;

  /// Hint displayed while the editor is empty.
  final String? placeholder;

  /// Initial non-secret text. Secure values cannot enter route metadata.
  final String initialValue;

  /// Use secure native input.
  final bool obscureText;

  /// Single-line keyboard hint. Secure input supports text and numeric PINs.
  final TextInputType keyboardType;

  /// Return key hint. It does not synthesize an alert action.
  final TextInputAction textInputAction;

  /// The requested automatic capitalization for text keyboards.
  final TextCapitalization textCapitalization;
}

/// The immutable result of an explicitly capturing alert action.
final class AlertDialogSubmission<T> {
  const AlertDialogSubmission._(this.action, this.fields, this.selectedIndices);

  /// Value associated with the activated button.
  final T action;

  /// Text at activation, indexed by field ID.
  final Map<String, String> fields;

  /// Zero-based checked items at activation, in source order.
  final List<int> selectedIndices;

  AlertDialogSubmission<T> _withInput(
    Map<String, String> fields,
    List<int> indices,
  ) {
    return AlertDialogSubmission<T>._(
      action,
      Map.unmodifiable(fields),
      List.unmodifiable(indices),
    );
  }
}

/// Material list behavior. Plain rows dismiss. Choice rows remain open.
enum AndroidAlertListMode { items, singleChoice, multiChoice }

/// Android stock dialog cancellation policy.
enum AndroidAlertDismissal { locked, backOnly, backOrOutside }

/// Android-only native Material resources and list configuration.
/// Use public application resource entry names without a package prefix.
final class AndroidAlertDialogOptions<T> {
  const AndroidAlertDialogOptions({
    this.binding,
    this.icon,
    this.themeOverlay,
    this.iconAttribute,
    this.titleLayout,
    this.contentLayout,
    this.backgroundDrawable,
    this.backgroundInsets,
    this.dismissal,
    this.items = const [],
    this.itemResults = const [],
    this.listMode = .items,
    this.selectedIndices = const [],
    this.useNativeColors = false,
  });

  /// Drawable resource next to the native title.
  final String? icon;

  /// Name resolved by the Android Application’s NativelyDialogProvider.
  /// For native adapters and cursors, supply itemResults in display order.
  final String? binding;

  /// Android style resource for the Material alert builder.
  final String? themeOverlay;

  /// Theme attribute name for the title icon, mutually exclusive with icon.
  final String? iconAttribute;

  /// Application XML layout replacing the native title and icon.
  final String? titleLayout;

  /// Application XML layout for the Material custom view panel.
  final String? contentLayout;

  /// Drawable resource for the dialog window.
  final String? backgroundDrawable;

  /// Logical start, top, end and bottom window insets in dp.
  final EdgeInsetsDirectional? backgroundInsets;

  /// Overrides Android Back and outside handling.
  final AndroidAlertDismissal? dismissal;

  /// Native list rows. A list takes the message panel.
  final List<String> items;

  /// Optional result per plain item. Choice lists use a submit button.
  final List<T?> itemResults;

  /// Plain items, radio items or checkboxes.
  final AndroidAlertListMode listMode;

  /// Initial checked positions. User edits remain native.
  final List<int> selectedIndices;

  /// Keep Android resource colors, even when they equal a default role.
  final bool useNativeColors;

  Map<String, Object?> _encode() {
    if (items.any((s) => s.trim().isEmpty) ||
        selectedIndices.toSet().length != selectedIndices.length ||
        selectedIndices.any((i) => i < 0 || i >= items.length) ||
        (listMode == .items && selectedIndices.isNotEmpty) ||
        (listMode != .items && (items.isEmpty || itemResults.isNotEmpty)) ||
        (listMode == .singleChoice && selectedIndices.length > 1) ||
        (itemResults.isNotEmpty &&
            itemResults.length != items.length &&
            !(binding != null &&
                items.isEmpty &&
                itemResults.length <= 65532))) {
      throw ArgumentError(
        'Invalid Material alert list, results or initial selection.',
      );
    }
    final b = backgroundInsets;
    final edges = b == null ? null : [b.start, b.top, b.end, b.bottom];
    if (edges?.any((v) => !v.isFinite || v < 0) == true) {
      throw ArgumentError('Alert insets must be finite and non-negative.');
    }
    return {
      if (binding != null && items.isEmpty) 'resultCount': itemResults.length,
      'binding': ?binding,
      'icon': ?icon,
      'overlay': ?themeOverlay,
      'attribute': ?iconAttribute,
      'titleLayout': ?titleLayout,
      'contentLayout': ?contentLayout,
      'background': ?backgroundDrawable,
      'insets': ?edges,
      'dismissal': ?dismissal?.name,
      'nativeColors': useNativeColors,
      'items': items,
      'mode': listMode.name,
      'checked': selectedIndices,
    };
  }
}

/// Updates existing native slots on one mounted stock dialog.
/// Content structure, button roles and in-progress editor values stay native.
final class AlertDialogController {
  _DialogRouteSpec<Object?>? _owner;
  VoidCallback? _refresh;
  String? _title;
  String? _message;
  final _enabled = <int, bool>{};
  int? _preferred;

  /// True while a dialog owns this controller.
  bool get isAttached => _owner != null;

  NativeStockDialog get _dialog =>
      _owner?.presentation.stockDialog ??
      (throw StateError('No mounted stock alert.'));

  /// Replace existing text slots. Omitted values remain unchanged.
  void updateText({String? title, String? content}) {
    final dialog = _dialog;
    if ((title != null && dialog.title == null) ||
        (content != null && dialog.message == null)) {
      throw StateError('Cannot add an absent native text slot.');
    }
    _title = title ?? _title;
    _message = content ?? _message;
    _refresh!();
  }

  /// Enable or disable the action at its declaration index.
  void setActionEnabled(int index, bool enabled) {
    RangeError.checkValidIndex(index, _dialog.actions);
    _enabled[index] = enabled;
    _refresh!();
  }

  /// Emphasize one existing UIKit action. Null clears the preference.
  /// Android ignores this setting.
  void setIOSPreferredAction(int? index) {
    final actions = _dialog.actions;
    if (index != null) RangeError.checkValidIndex(index, actions);
    _preferred = index ?? -1;
    _refresh!();
  }

  String get _payload => jsonEncode({
    'title': ?_title,
    'message': ?_message,
    'preferred': ?_preferred,
    'enabled': {for (final e in _enabled.entries) e.key.toString(): e.value},
  });
}

class _StockDialogBinding extends StatefulWidget {
  const _StockDialogBinding(this.route, this.controller);

  final _DialogRouteSpec<Object?> route;
  final AlertDialogController controller;

  @override
  State<_StockDialogBinding> createState() => _StockDialogBindingState();
}

class _StockDialogBindingState extends State<_StockDialogBinding> {
  @override
  void initState() {
    super.initState();
    final controller = widget.controller;
    controller._owner = widget.route;
    controller._refresh = () => setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    reportStockAlertUpdate(context as Element, widget.controller._payload);
    return const SizedBox.shrink();
  }

  @override
  void dispose() {
    final controller = widget.controller;
    controller._owner = null;
    controller._refresh = null;
    controller._title = null;
    controller._message = null;
    controller._preferred = null;
    controller._enabled.clear();
    super.dispose();
  }
}
