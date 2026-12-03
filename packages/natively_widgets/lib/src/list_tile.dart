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
/// adaptive [Icon]s. Trailing also accepts a standard default-style [IconButton]
/// whose adaptive icon has a nonempty accessibility label. These slots supply
/// native content. Their widgets cannot have separate keys or explicit styling.
/// Unsupported slot configuration throws before fitting or mounting the row.
///
/// The body uses [onTap] only when [enabled]. A trailing action uses its own
/// enabled state and can activate independently. The platform owns text
/// fitting, layout inside the row, accessibility and transient press feedback.
///
/// Declare this row directly inside a Section in ListView(children: ...).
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
    final element = context as NativeControlElement;
    return {'listTile': NativeValue.string(_descriptor(element, element.root))};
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
    (node as _ListTileLayoutNode).configure(serial, configuration);
  }

  String _descriptor(BuildContext context, NativeControlRootElement root) {
    final native = root.measurementContext;
    final position = SectionRowScope.maybeOf(context)?.position;
    if (!root.supportsMaterialGroupedList ||
        native == null ||
        (position == null && _sectionRole == null)) {
      throw UnsupportedError(
        'ListTile must be a direct Section row in a supported ListView.',
      );
    }

    final role = _sectionRole;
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
      describeGroupedListRow(
        this,
        context,
        native,
        position: position == null ? 0 : position.index + 1,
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
}) {
  final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
  final title = _textSlot(row.title, 'title');
  final subtitle = _textSlot(row.subtitle, 'subtitle');
  final leading = _iconSlot(context, native, row.leading, 'leading');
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
  if (child is! Icon ||
      child.key != null ||
      child.sfSymbol == null ||
      child.size != null ||
      child.color != null ||
      child.textDirection != null ||
      child.applyTextScaling != null ||
      child.fontWeight != null ||
      (actionable
          ? child.semanticLabel?.trim().isNotEmpty != true
          : child.semanticLabel != null)) {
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
  void updateMeasurementContext(ConfiguredButtonMeasurementContext? context) {
    markNeedsBuild();
  }
}

class _ListTileLayoutNode extends LayoutNode {
  _ListTileLayoutNode(this.service);

  final IntrinsicMeasurementService? service;
  int? _serial;
  String? _configuration;

  void configure(int serial, String configuration) {
    if (_serial == serial && _configuration == configuration) return;
    _serial = serial;
    _configuration = configuration;
    markNeedsLayout();
  }

  @override
  LayoutNode copyIsolatedLeaf() => IsolatedResolvedLeaf(this);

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
    final fit = measurement.measureListTile(
      ListTileMeasurementRequest(
        serial: _serial!,
        width: limits.maxWidth,
        maxHeight: limits.maxHeight,
        configuration: _configuration!,
      ),
    );
    size = limits.constrain(fit.size);
  }

  @override
  void visitChildren(void Function(LayoutNode child) visitor) {}
}
