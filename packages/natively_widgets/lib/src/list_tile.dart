import 'dart:convert';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'button_style.dart';
import 'color_resolution.dart';
import 'directionality.dart';
import 'icon.dart';
import 'icon_button_theme.dart';
import 'native_control.dart';
import 'section_row_scope.dart';
import 'stack.dart';
import 'text.dart';
import 'text_button.dart' show IconButton, isDefaultListTileAccessory;
import 'text_style.dart';

/// A preferred UIKit text role.
enum IOSTextStyle { headline }

/// Optional UIKit typography for a [ListTile].
class IOSListTileStyle {
  const IOSListTileStyle({this.titleTextRole, this.subtitleSpacing});

  /// Defaults to the role supplied by the native cell. An explicit style
  /// on the title overrides corresponding properties of this role.
  final IOSTextStyle? titleTextRole;

  /// Vertical space between the two text labels. Null uses UIKit's default.
  final double? subtitleSpacing;
}

class ListTileSeparatorScope extends InheritedWidget {
  const ListTileSeparatorScope({required this.hidden, required super.child});

  final bool hidden;

  static bool hidesSeparators(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<ListTileSeparatorScope>()
          ?.hidden ??
      false;

  @override
  bool updateShouldNotify(ListTileSeparatorScope oldWidget) =>
      hidden != oldWidget.hidden;
}

/// A native list row with optional labels, leading and trailing content, and
/// independent actions.
///
/// Title and subtitle accept plain [Text] with an optional accessibility label
/// and explicit glyph styling on compatible hosts. The leading and trailing
/// slots host live widgets on current iOS and Android hosts. A default
/// decorative [Icon] or default labeled trailing [IconButton] uses the
/// equivalent native cell decoration or accessory. Live children keep their
/// own layout, keys, state and actions.
///
/// The body uses [onTap] only when [enabled]. Either child can remain enabled
/// independently of the body. The platform owns text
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
    this.minVerticalPadding,
    this.minTileHeight,
    this.ios,
  }) : _sectionRole = null;

  const ListTile._sectionLabel(Text this.title, this._sectionRole, {super.key})
    : subtitle = null,
      leading = null,
      trailing = null,
      onTap = null,
      enabled = true,
      minVerticalPadding = null,
      minTileHeight = null,
      ios = null;

  final Widget? title;
  final Widget? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;

  /// Minimum native vertical space paired with the title and subtitle.
  final double? minVerticalPadding;

  /// A minimum fitting height within the constraints offered by the parent.
  final double? minTileHeight;

  final IOSListTileStyle? ios;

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

  /// Whether the active host supports explicit native row styles.
  static bool supportsNativeStyles(BuildContext context) =>
      groupedSectionRootOf(context)?.supportsListTileStyles ?? false;

  bool get _hasComposedLeading =>
      leading != null &&
      (leading is! Icon || !_canProjectListIcon(leading as Icon));

  bool get _hasComposedTrailing => switch (trailing) {
    null => false,
    final Icon icon => !_canProjectListIcon(icon),
    final IconButton button
        when isDefaultListTileAccessory(button) &&
            button.icon is Icon &&
            _canProjectListIcon(button.icon as Icon, actionable: true) =>
      false,
    _ => true,
  };

  @override
  Widget? get child => _slotWidgets(_hasComposedTrailing);

  Widget? _slotWidgets(bool trailingIsLive) {
    if (!_hasComposedLeading && !trailingIsLive) return null;
    return ListTileSlots(
      children: [
        if (_hasComposedLeading)
          ListTileChildAnchor(side: ListTileSide.leading, child: leading!),

        if (trailingIsLive)
          ListTileChildAnchor(side: ListTileSide.trailing, child: trailing!),
      ],
    );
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
    return !_hasComposedTrailing && accessory is IconButton
        ? accessory.onPressed
        : null;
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
    final trailingIsLive = listTileComposesTrailing(this, context, root);
    final configuration = _descriptor(context, root, trailingIsLive);
    final serial = root.measurementContext!.metricContextSerial;
    (node as _ListTileLayoutNode).configure(
      serial,
      configuration,
      leading: _hasComposedLeading,
      trailing: trailingIsLive,
      taggedSlots: root.supportsListTileChildSlots,
    );
  }

  String _descriptor(
    BuildContext context,
    NativeControlRootElement root,
    bool trailingIsLive,
  ) {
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

    if (trailingIsLive && !root.supportsListTileChildSlots) {
      throw UnsupportedError(
        'A live ListTile trailing widget requires ListTile child slots.',
      );
    }
    if (position != null &&
        _hasComposedLeading &&
        !root.supportsMaterialGroupedListTileLeading) {
      throw UnsupportedError(
        'Composed leading in a grouped Android ListTile requires capability 6.',
      );
    }

    final descriptor = jsonEncode(
      _describeListTile(
        this,
        context,
        native,
        position: position == null ? 0 : position.index + 1,
        projectLeading: !_hasComposedLeading,
        projectTrailing: !trailingIsLive,
        supportsIconColor: root.supportsListTileIconColor,
        supportsStyles: root.supportsListTileStyles,
        hideSeparator: ListTileSeparatorScope.hidesSeparators(context),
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

bool listTileComposesLeading(ListTile row) => row._hasComposedLeading;

bool listTileComposesTrailing(
  ListTile row,
  BuildContext context,
  NativeControlRootElement? root,
) {
  if (row._hasComposedTrailing) return true;
  final action = row.trailing;
  if (action is! IconButton) return false;
  if (root?.measurementContext?.platform == 2 && action.android != null) {
    return true;
  }
  if (root?.supportsListTileChildSlots != true) return false;
  final theme = IconButtonTheme.of(context);
  if (root?.measurementContext?.platform == 1 && theme.ios != null) return true;
  final style = root?.measurementContext?.platform == 2
      ? theme.android ?? theme.style
      : theme.style;
  return style != null && style != const ButtonStyle();
}

/// Shared intent for the Android leaf and the iOS committed data source.
List<Object?> describeGroupedListRow(
  ListTile row,
  BuildContext context,
  ConfiguredButtonMeasurementContext native, {
  int position = 0,
  required bool supportsStyles,
  required bool supportsLiveSlots,
  required bool trailingIsLive,
  required bool supportsIconColor,
}) {
  final leading = supportsLiveSlots && row._hasComposedLeading;
  final trailing = supportsLiveSlots && trailingIsLive;
  final fields = _describeListTile(
    row,
    context,
    native,
    position: position,
    projectLeading: !leading,
    projectTrailing: !trailing,
    supportsStyles: supportsStyles,
    supportsIconColor: supportsIconColor,
  );
  if (!leading && !trailing) return fields;
  final style = fields[0] == 4 ? fields[14] : null;

  // A grouped cell uses the acknowledged anchor frame. The pair declares
  // which roles the table should request before the subtree is built.
  return fields
    ..[0] = 5
    ..removeRange(13, fields.length)
    ..addAll([
      leading ? const [0, 0] : null,
      trailing ? const [0, 0] : null,
      style,
    ]);
}

List<Object?> _describeListTile(
  ListTile row,
  BuildContext context,
  ConfiguredButtonMeasurementContext native, {
  required int position,
  required bool projectLeading,
  required bool projectTrailing,
  required bool supportsStyles,
  required bool supportsIconColor,
  bool hideSeparator = false,
}) {
  final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
  final title = _textSlot(row.title, 'title');
  final subtitle = _textSlot(row.subtitle, 'subtitle');
  final leading = projectLeading
      ? _iconSlot(
          context,
          native,
          row.leading,
          'leading',
          supportsColor: supportsIconColor,
        )
      : null;
  final accessory = projectTrailing ? row.trailing : null;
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
    supportsColor: supportsIconColor,
  );
  final titleStyle = _styleFields(title?.style, context);
  final subtitleStyle = _styleFields(subtitle?.style, context);
  final padding = _rowDimension(row.minVerticalPadding, 'minVerticalPadding');
  final height = _rowDimension(row.minTileHeight, 'minTileHeight');
  final headline =
      native.platform == 1 && row.ios?.titleTextRole == IOSTextStyle.headline;
  final hide = native.platform == 1 && hideSeparator;
  final spacing = native.platform == 1
      ? _rowDimension(row.ios?.subtitleSpacing, 'subtitleSpacing')
      : null;
  final styled =
      titleStyle != null ||
      subtitleStyle != null ||
      padding != null ||
      height != null ||
      headline ||
      hide ||
      spacing != null;
  if (styled && !supportsStyles) {
    throw UnsupportedError('ListTile styling requires a style-capable host.');
  }

  return [
    styled ? 4 : 1,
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
    if (styled) ...[
      null,
      [titleStyle, subtitleStyle, padding, height, headline, hide, spacing],
    ],
  ];
}

double? _rowDimension(double? value, String name) {
  if (value != null && (!value.isFinite || value < 0 || value > 65535)) {
    throw ArgumentError.value(value, name, 'must be between 0 and 65535');
  }
  return value;
}

List<Object?>? _styleFields(TextStyle? style, BuildContext context) {
  if (style == null) return null;
  if (style.overflow != null) {
    throw UnsupportedError(
      'A ListTile text style cannot set paragraph overflow.',
    );
  }
  final size = _rowDimension(style.fontSize, 'fontSize');
  final family = style.fontFamily;
  if (size == 0 ||
      (family != null &&
          (family.trim().isEmpty || utf8.encode(family).length > 512))) {
    throw ArgumentError('Invalid ListTile font size or family.');
  }
  final fields = [
    style.color == null
        ? null
        : projectColorForHost(style.color!, context).toColorRecord(),
    size,
    style.fontWeight?.value,
    style.fontStyle == null ? null : style.fontStyle == FontStyle.italic,
    family,
  ];
  return fields.any((field) => field != null) ? fields : null;
}

Text? _textSlot(Widget? child, String slot) {
  if (child == null) return null;
  if (child is Text && child.key == null && _canProjectPlainText(child)) {
    return child;
  }
  throw UnsupportedError('ListTile $slot needs plain Text.');
}

List<Object>? _iconSlot(
  BuildContext context,
  ConfiguredButtonMeasurementContext native,
  Widget? child,
  String slot, {
  bool actionable = false,
  required bool supportsColor,
}) {
  if (child == null) return null;
  if (child is! Icon || !_canProjectListIcon(child, actionable: actionable)) {
    throw UnsupportedError(
      'ListTile $slot needs a default adaptive Icon with '
      '${actionable ? 'an accessible action label' : 'decorative semantics'}.',
    );
  }
  final resource = child.resolveResource(context, native)!;
  final tint = supportsColor && !actionable
      ? plainIconThemeColor(context)
      : null;
  if (resource.symbol case final name?) {
    return [
      1,
      name,
      if (tint != null) projectColorForHost(tint, context).toColorRecord(),
    ];
  }
  final glyph = resource.glyph!;
  return [
    2,
    glyph.selector(FontWeight.normal),
    glyph.codePoint,
    child.mirrored(context),
    if (tint != null) projectColorForHost(tint, context).toColorRecord(),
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
    child.style == null && _canProjectPlainText(child);

bool _canProjectPlainText(Text child) =>
    child.runtimeType == Text &&
    child.data != null &&
    child.textAlign == null &&
    child.textDirection == null &&
    child.maxLines == null &&
    child.softWrap == null &&
    child.overflow == null &&
    child.textScaleFactor == null &&
    child.textScaler == null;

class _ListTileElement extends NativeControlElement {
  _ListTileElement(super.widget);

  ListTile get _row => widget as ListTile;

  bool get _trailingIsLive => listTileComposesTrailing(_row, this, root);

  bool get _hasTrailingAnchor {
    final slots = child?.widget;
    return slots is ListTileSlots &&
        slots.children.any(
          (anchor) =>
              anchor is ListTileChildAnchor &&
              anchor.side == ListTileSide.trailing,
        );
  }

  @override
  Widget? get controlChild => _row._slotWidgets(_trailingIsLive);

  @override
  Map<String, Function> get callbacks => {
    if (_row.onTap case final tap? when _row.enabled) 'onTap': tap,
    if (_row._trailingTap case final tap? when !_hasTrailingAnchor)
      'onTrailingTap': tap,
  };

  @override
  void performRebuild() {
    if (_hasTrailingAnchor != _trailingIsLive) {
      reconcileControlChild();
      root.markEventsChanged(nativeId);
    }
    super.performRebuild();
  }

  @override
  void update(NativeControl newWidget) {
    final hadTrailingAnchor = _hasTrailingAnchor;
    super.update(newWidget);
    if (hadTrailingAnchor != _hasTrailingAnchor) {
      root.markEventsChanged(nativeId);
    }
  }

  @override
  void Function(Element?)? prepareIncompatibleChildReplacement(
    Element? oldChild,
    Widget? newWidget,
  ) {
    if (newWidget == null &&
        oldChild?.parent == this &&
        oldChild?.widget is ListTileSlots) {
      return null;
    }
    return super.prepareIncompatibleChildReplacement(oldChild, newWidget);
  }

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

enum ListTileSide { leading, trailing }

class ListTileSlots extends Stack {
  const ListTileSlots({required super.children})
    : super(alignment: Alignment.topLeft);

  @override
  StackElement createElement() => _ListTileSlotsElement(this);
}

class _ListTileSlotsElement extends StackElement {
  _ListTileSlotsElement(super.widget);

  @override
  void Function(Element?)? prepareIncompatibleChildReplacement(
    Element? oldChild,
    Widget? newWidget,
  ) {
    // The row/list owner moves or retires these anchors in its normal
    // acknowledged batch, like the retained range of an ordinary lazy list.
    if (newWidget == null &&
        oldChild?.parent == this &&
        oldChild?.widget is ListTileChildAnchor) {
      return null;
    }
    return super.prepareIncompatibleChildReplacement(oldChild, newWidget);
  }
}

class ListTileChildAnchor extends NativeControl {
  ListTileChildAnchor({
    required this.side,
    required Widget super.child,
    this.rowID,
  }) : super(key: ValueKey((rowID, side)));

  final ListTileSide side;
  final int? rowID;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    if (!(context as NativeControlElement).root.supportsListTileChildSlots) {
      return const {};
    }
    return {
      if (rowID case final id?)
        'groupedListRowSlot': NativeValue.int(id * 2 + side.index)
      else
        'listTileChildSlot': NativeValue.int(side.index),
    };
  }

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      ProxyLayoutNode();

  @override
  NativeControlElement createElement() => _ListTileChildElement(this);
}

class _ListTileChildElement extends NativeControlElement {
  _ListTileChildElement(super.widget);

  @override
  Element? scopedChildElement(Widget candidate) {
    if (!root.supportsListTileChildSlots &&
        candidate is NativeControl &&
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
  bool _leading = false;
  bool _trailing = false;
  bool _taggedSlots = false;

  String get fittedConfiguration => _fitted ?? _configuration!;

  void configure(
    int serial,
    String configuration, {
    required bool leading,
    required bool trailing,
    required bool taggedSlots,
  }) {
    if (_serial == serial &&
        _configuration == configuration &&
        _leading == leading &&
        _trailing == trailing &&
        _taggedSlots == taggedSlots) {
      return;
    }
    _serial = serial;
    _configuration = configuration;
    _leading = leading;
    _trailing = trailing;
    _taggedSlots = taggedSlots;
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
    if (_leading || _trailing) {
      final slots = child! as StackLayoutNode;
      slots.layout(
        BoxConstraints(maxWidth: limits.maxWidth, maxHeight: limits.maxHeight),
        parentUsesSize: true,
      );
      final fields = jsonDecode(configuration) as List<dynamic>;
      List<double> dimensions(LayoutNode node) => [
        node.size.width,
        node.size.height,
      ];
      final leading = _leading ? dimensions(slots.children.first) : null;
      final trailing = _trailing ? dimensions(slots.children.last) : null;
      if (_taggedSlots) {
        final style = fields[0] == 4 ? fields[14] : null;
        fields
          ..[0] = 5
          ..removeRange(13, fields.length)
          ..addAll([leading, trailing, style]);
      } else if (fields[0] == 4) {
        fields[13] = leading;
      } else {
        fields[0] = 3;
        fields.addAll(leading!);
      }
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
