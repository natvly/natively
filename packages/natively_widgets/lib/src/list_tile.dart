import 'dart:convert';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'directionality.dart';
import 'icon.dart';
import 'native_control.dart';
import 'section_row_scope.dart';
import 'text.dart';
import 'text_button.dart' show IconButton, isDefaultListTileAccessory;

/// A native list row for a title, optional subtitle, icons and independent taps.
///
/// Title and subtitle accept plain default-style [Text] with an optional
/// accessibility label. Leading and trailing accept decorative default-style
/// adaptive [Icon]s. In an ordinary row, [leading] can also be passive
/// native-backed widget content, such as a decorated image. Trailing also
/// accepts a standard default-style [IconButton] whose adaptive icon has a
/// nonempty accessibility label. Projected text and icons supply native
/// content and accept neither separate keys nor explicit styling. Composed
/// leading widgets use normal key and layout handling.
///
/// The body uses [onTap] only when [enabled]. A trailing action uses its own
/// enabled state and can activate independently. The platform owns text
/// fitting, layout inside the row, accessibility and transient press feedback.
///
/// This row can appear on its own or in a list. Grouped sections project their
/// row slots onto the platform's native grouped-list controls.
class ListTile extends NativeControl {
  const ListTile({
    super.key,
    this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.enabled = true,
  }) : _sectionRole = null;

  const ListTile._sectionLabel(Text this.title, this._sectionRole, {super.key})
    : subtitle = null,
      leading = null,
      trailing = null,
      onTap = null,
      enabled = true;

  final Widget? title;
  final Widget? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;

  final SectionLabelRole? _sectionRole;

  /// Whether this host has native grouped rendering for direct list sections.
  static bool isSupported(BuildContext context) {
    final root = groupedSectionRootOf(context);
    return root != null &&
        (root.supportsUIKitGroupedList || root.supportsMaterialGroupedList);
  }

  /// Whether this host supports ordinary rows and a composed passive leading.
  static bool isStandaloneSupported(BuildContext context) =>
      groupedSectionRootOf(context)?.supportsStandaloneListTile ?? false;

  bool get _hasComposedLeading =>
      leading != null &&
      (leading is! Icon || !_canProjectListIcon(leading as Icon));

  @override
  Widget? get child =>
      _hasComposedLeading ? _ListTileLeadingSlot(child: leading!) : null;

  @override
  NativeViewType get viewType => const NativeViewType('NativeListTile');

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  Map<String, Function> get callbacks => {
    if (enabled && onTap != null) 'onTap': onTap!,
    if (_trailingTap case final tap?) 'onTrailingTap': tap,
  };

  VoidCallback? get _trailingTap {
    final accessory = trailing;
    return accessory is IconButton ? accessory.onPressed : null;
  }

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    final element = context as _ListTileElement;
    final node = element.layoutNode as _ListTileLayoutNode;
    return {'listTile': NativeValue.string(node.fittedConfiguration)};
  }

  @override
  NativeControlElement createElement() => _ListTileElement(this);

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      _ListTileLayoutNode(root.measurementService);

  @override
  void updateLayoutContext(
    BuildContext context,
    LayoutNode node,
    NativeControlRootElement root,
  ) {
    final configuration = _descriptor(context, root);
    final serial = root.measurementContext!.metricContextSerial;
    (node as _ListTileLayoutNode).configure(
      serial,
      configuration,
      composed: _hasComposedLeading,
    );
  }

  String _descriptor(BuildContext context, NativeControlRootElement root) {
    final native = root.measurementContext;
    final position = SectionRowScope.maybeOf(context)?.position;
    final role = _sectionRole;
    final grouped = role != null || position != null;
    if (native == null ||
        (grouped
            ? !root.supportsMaterialGroupedList
            : !root.supportsStandaloneListTile)) {
      throw UnsupportedError(
        grouped
            ? 'This host does not support grouped ListTile rows.'
            : 'Ordinary ListTile rows require ListTile.isStandaloneSupported(context).',
      );
    }

    final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
    if (role != null) {
      final text = title as Text;
      return jsonEncode([
        2,
        direction == TextDirection.rtl ? 0 : 1,
        5 + role.index,
        text.data,
        null,
        text.semanticsLabel,
        null,
        null,
        null,
        null,
        false,
        true,
        false,
      ]);
    }

    final descriptor = jsonEncode(
      _describeListTile(
        this,
        context,
        native,
        position: position == null ? 0 : position.index + 1,
        projectLeading: grouped || !_hasComposedLeading,
      ),
    );
    if (utf8.encode(descriptor).length > 32768) {
      throw ArgumentError('ListTile content exceeds the native wire limit.');
    }
    return descriptor;
  }
}

NativeControlRootElement? groupedSectionRootOf(BuildContext context) {
  for (
    Element? element = context is Element ? context : null;
    element != null;
    element = element.parent
  ) {
    if (element is NativeControlRootElement) return element;
  }
  return null;
}

void activateGroupedListAccessory(ListTile row) => row._trailingTap?.call();

/// Shared intent for the Android leaf and the iOS committed data source.
List<Object?> describeGroupedListRow(
  ListTile row,
  BuildContext context,
  ConfiguredButtonMeasurementContext native, {
  int position = 0,
}) => _describeListTile(
  row,
  context,
  native,
  position: position,
  projectLeading: true,
);

List<Object?> _describeListTile(
  ListTile row,
  BuildContext context,
  ConfiguredButtonMeasurementContext native, {
  required int position,
  required bool projectLeading,
}) {
  final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
  final title = _textSlot(row.title, 'title');
  final subtitle = _textSlot(row.subtitle, 'subtitle');
  final leading = projectLeading
      ? _iconSlot(context, native, row.leading, 'leading')
      : null;
  final accessory = row.trailing;
  final action = accessory is IconButton ? accessory : null;
  if (action != null && !isDefaultListTileAccessory(action)) {
    throw UnsupportedError('ListTile trailing needs a default IconButton.');
  }
  final trailingIcon = _iconSlot(
    context,
    native,
    action?.icon ?? accessory,
    'trailing',
    actionable: action != null,
  );
  return [
    1,
    direction == TextDirection.rtl ? 0 : 1,
    position,
    title?.data,
    subtitle?.data,
    title?.semanticsLabel,
    subtitle?.semanticsLabel,
    leading,
    trailingIcon,
    action == null ? null : (action.icon as Icon).semanticLabel,
    row.onTap != null,
    row.enabled,
    action?.onPressed != null,
  ];
}

Text? _textSlot(Widget? child, String slot) {
  if (child == null) return null;
  if (child is Text && child.key == null && canProjectListText(child)) {
    return child;
  }
  throw UnsupportedError('ListTile $slot needs unstyled plain Text.');
}

List<Object>? _iconSlot(
  BuildContext context,
  ConfiguredButtonMeasurementContext native,
  Widget? child,
  String slot, {
  bool actionable = false,
}) {
  if (child == null) return null;
  if (child is! Icon || !_canProjectListIcon(child, actionable: actionable)) {
    throw UnsupportedError(
      'ListTile $slot needs a default adaptive Icon with '
      '${actionable ? 'an accessible action label' : 'decorative semantics'}.',
    );
  }
  final resource = child.resolveResource(context, native)!;
  if (resource.symbol case final name?) return [1, name];
  final glyph = resource.glyph!;
  return [
    2,
    glyph.selector(FontWeight.normal),
    glyph.codePoint,
    child.mirrored(context),
  ];
}

bool _canProjectListIcon(Icon child, {bool actionable = false}) =>
    child.key == null &&
    child.sfSymbol != null &&
    child.size == null &&
    child.color == null &&
    child.textDirection == null &&
    child.applyTextScaling == null &&
    child.fontWeight == null &&
    (actionable
        ? child.semanticLabel?.trim().isNotEmpty == true
        : child.semanticLabel == null);

enum SectionLabelRole { firstHeader, header, footer }

/// Uses the same native leaf and fitting path for passive grouped labels.
class NativeSectionLabel extends ListTile {
  NativeSectionLabel(Text text, SectionLabelRole role)
    : super._sectionLabel(text, role, key: text.key);
}

bool canProjectListText(Text child) =>
    child.runtimeType == Text &&
    child.data != null &&
    child.style == null &&
    child.textAlign == null &&
    child.textDirection == null &&
    child.maxLines == null &&
    child.softWrap == null &&
    child.overflow == null &&
    child.textScaleFactor == null &&
    child.textScaler == null;

class _ListTileElement extends NativeControlElement {
  _ListTileElement(super.widget);

  @override
  void mount(Element? parent, Object? slot) {
    super.mount(parent, slot);
    final owner = root;
    final id = nativeId;
    (layoutNode as _ListTileLayoutNode).onConfigurationChanged = () =>
        owner.markPropertyChanged(id);
  }

  @override
  void updateMeasurementContext(ConfiguredButtonMeasurementContext? context) {
    markNeedsBuild();
  }
}

class _ListTileLeadingSlot extends NativeControl {
  const _ListTileLeadingSlot({required Widget super.child});

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      ProxyLayoutNode();

  @override
  NativeControlElement createElement() => _ListTileLeadingElement(this);
}

class _ListTileLeadingElement extends NativeControlElement {
  _ListTileLeadingElement(super.widget);

  @override
  Element? scopedChildElement(Widget candidate) {
    if (candidate is NativeControl &&
        (!candidate.viewType.isPassiveContent ||
            candidate.callbacks.keys.any((event) => event != 'imageState'))) {
      throw UnsupportedError(
        'ListTile leading accepts passive native-backed content. '
        '${candidate.runtimeType} introduces a separate interaction or native owner.',
      );
    }
    return super.scopedChildElement(candidate);
  }
}

class _ListTileLayoutNode extends SingleChildLayoutNode {
  _ListTileLayoutNode(this.service);

  final IntrinsicMeasurementService? service;
  void Function()? onConfigurationChanged;

  int? _serial;
  String? _configuration;
  String? _fitted;
  bool _composed = false;

  String get fittedConfiguration => _fitted ?? _configuration!;

  void configure(int serial, String configuration, {required bool composed}) {
    if (_serial == serial &&
        _configuration == configuration &&
        _composed == composed) {
      return;
    }
    _serial = serial;
    _configuration = configuration;
    _composed = composed;
    markNeedsLayout();
  }

  @override
  LayoutNode? copyIsolatedLeaf() =>
      child == null ? IsolatedResolvedLeaf(this) : null;

  @override
  void performLayout() {
    final limits = constraints!;
    if (!limits.hasBoundedWidth) {
      throw StateError('ListTile needs a bounded width.');
    }
    final measurement = service;
    if (measurement == null) {
      throw StateError('ListTile requires native intrinsic measurement.');
    }
    var configuration = _configuration!;
    if (_composed) {
      final leading = child!;
      leading.layout(
        BoxConstraints(maxWidth: limits.maxWidth, maxHeight: limits.maxHeight),
        parentUsesSize: true,
      );
      final fields = jsonDecode(configuration) as List<dynamic>;
      fields[0] = 3;
      fields.addAll([leading.size.width, leading.size.height]);
      configuration = jsonEncode(fields);
      if (utf8.encode(configuration).length > 32768) {
        throw ArgumentError('ListTile content exceeds the native wire limit.');
      }
    }

    final fit = measurement.measureListTile(
      ListTileMeasurementRequest(
        serial: _serial!,
        width: limits.maxWidth,
        maxHeight: limits.maxHeight,
        configuration: configuration,
      ),
    );
    size = limits.constrain(fit.size);
    if (configuration != _fitted) {
      _fitted = configuration;
      onConfigurationChanged?.call();
    }
  }
}
