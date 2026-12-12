import 'package:natively_framework/natively_framework.dart';

import 'list_tile.dart'
    show NativeSectionLabel, SectionLabelRole, canProjectListText;
import 'native_control.dart' show NativeControlElement;
import 'section_row_scope.dart';
import 'sliver_child_delegate.dart';
import 'text.dart';

/// Groups an optional header, rows, and an optional footer in a ListView.
///
/// Put sections directly in the `children` of the ordinary ListView
/// constructor. The header, each row and the footer have separate indices in
/// the same lazy viewport. An empty section still includes any header or footer.
/// A plain [Text] header receives a native heading trait on current hosts.
/// Other headers and footers keep their ordinary accessibility semantics.
class Section extends StatelessWidget {
  const Section({
    super.key,
    this.header,
    this.footer,
    required List<Widget> children,
    // Only the builder constructor can store a null children list.
    // ignore: prefer_initializing_formals
  }) : _children = children,
       _builder = null;

  /// Builds a finite group one row at a time. [itemBuilder] receives a local
  /// row index, excluding the header and footer. When keyed rows reorder,
  /// [findChildIndexCallback] can map each existing key to its new row index.
  Section.builder({
    super.key,
    this.header,
    this.footer,
    required int itemCount,
    required IndexedWidgetBuilder itemBuilder,
    ChildIndexGetter? findChildIndexCallback,
  }) : _children = null,
       _builder = SliverChildBuilderDelegate(
         itemBuilder,
         childCount: itemCount,
         findChildIndexCallback: findChildIndexCallback,
       );

  final Widget? header;
  final Widget? footer;
  final List<Widget>? _children;
  final SliverChildBuilderDelegate? _builder;

  SliverChildDelegate get _rowDelegate =>
      _builder ?? SliverChildListDelegate(_children!);

  int get _rowCount => _children?.length ?? _builder!.childCount!;
  int get _headerCount => header == null ? 0 : 1;
  int get _slotCount => _headerCount + _rowCount + (footer == null ? 0 : 1);

  @override
  Widget build(BuildContext context) {
    throw UnsupportedError(
      'Section must be a direct entry in ListView(children: ...). '
      'A builder or nested child must contribute exactly one lazy slot.',
    );
  }
}

/// Keeps the standard delegate when there are no section entries.
SliverChildDelegate sectionAwareListDelegate(
  List<Widget> children, {
  bool materialGrouping = false,
}) => children.any((child) => child is Section)
    ? _SectionListDelegate(children, materialGrouping: materialGrouping)
    : SliverChildListDelegate(children);

List<Widget>? directSectionRows(Section section) => section._children;

bool drawsGroupedSections(SliverChildDelegate delegate) =>
    delegate is _SectionListDelegate && delegate.materialGrouping;

class _SectionListDelegate extends SliverChildDelegate {
  _SectionListDelegate(this._children, {required this.materialGrouping}) {
    for (final (index, widget) in _children.indexed) {
      if (widget is Section) {
        final section = widget;
        final scope = section.key ?? index;
        final range = _ListRange(section, _count, scope, section._rowDelegate);
        if (_sections.containsKey(scope)) {
          throw ArgumentError('Duplicate Section key ${section.key}.');
        }
        _sections[scope] = range;
        if (section._slotCount == 0) continue;
        _ranges.add(range);
        _count += section._slotCount;
      } else {
        if (widget.key case final key?) {
          _ordinaryKeys.putIfAbsent(key, () => _count);
        }
        _ranges.add(_ListRange(widget, _count, index));
        _count++;
      }
    }
  }

  final List<Widget> _children;
  final bool materialGrouping;
  final List<_ListRange> _ranges = [];
  final Map<Object, _ListRange> _sections = {};
  final Map<Key, int> _ordinaryKeys = {};
  int _count = 0;

  @override
  int get estimatedChildCount => _count;

  @override
  bool shouldRebuild(covariant _SectionListDelegate oldDelegate) =>
      !identical(oldDelegate._children, _children) ||
      oldDelegate.materialGrouping != materialGrouping;

  @override
  Widget? build(BuildContext context, int index) {
    final range = _rangeAt(index);
    if (range == null) return null;
    final widget = range.widget;
    if (widget is! Section) return widget;

    final local = index - range.start - widget._headerCount;
    if (local < 0) {
      return _headerOrFooter(
        context,
        range,
        widget.header!,
        _SectionRole.header,
      );
    }
    if (local == widget._rowCount) {
      return _headerOrFooter(
        context,
        range,
        widget.footer!,
        _SectionRole.footer,
      );
    }

    final child = range.rows!.build(context, local)!;
    if (child is Section) {
      throw UnsupportedError('A Section row cannot contain a nested Section.');
    }
    final position = switch ((local, widget._rowCount)) {
      (0, 1) => SectionRowPosition.single,
      (0, _) => SectionRowPosition.first,
      (final row, final count) when row == count - 1 => SectionRowPosition.last,
      _ => SectionRowPosition.middle,
    };
    return SectionRowScope(
      key: _SectionKey(range.scope, _SectionRole.row, child.key, local),
      position: materialGrouping ? position : null,
      heading: false,
      child: child,
    );
  }

  SectionRowScope _headerOrFooter(
    BuildContext context,
    _ListRange range,
    Widget child,
    _SectionRole role,
  ) {
    if (child is Section) {
      throw UnsupportedError('Section headers and footers cannot be Sections.');
    }
    return SectionRowScope(
      key: _SectionKey(range.scope, role, child.key, 0),
      position: null,
      heading:
          role == _SectionRole.header && child is Text && child.data != null,
      child:
          materialGrouping &&
              context is NativeControlElement &&
              context.root.supportsMaterialGroupedList &&
              child is Text &&
              canProjectListText(child)
          ? NativeSectionLabel(
              child,
              role == _SectionRole.footer
                  ? SectionLabelRole.footer
                  : range.start == 0
                  ? SectionLabelRole.firstHeader
                  : SectionLabelRole.header,
            )
          : child,
    );
  }

  @override
  Key? keyForIndex(int index) {
    final range = _rangeAt(index);
    if (range == null) return null;
    final widget = range.widget;
    if (widget is! Section) return widget.key;
    final local = index - range.start - widget._headerCount;
    if (local < 0) {
      return _SectionKey(
        range.scope,
        _SectionRole.header,
        widget.header!.key,
        0,
      );
    }
    if (local == widget._rowCount) {
      return _SectionKey(
        range.scope,
        _SectionRole.footer,
        widget.footer!.key,
        0,
      );
    }
    final rows = range.rows!;
    if (rows is SliverChildBuilderDelegate) return null;
    return _SectionKey(
      range.scope,
      _SectionRole.row,
      rows.keyForIndex(local),
      local,
    );
  }

  @override
  int? findIndexByKey(Key key) {
    if (key is! _SectionKey) return _ordinaryKeys[key];
    final range = _sections[key.scope];
    if (range == null) return null;
    final section = range.widget as Section;
    switch (key.role) {
      case _SectionRole.header:
        final header = section.header;
        return header != null && header.key == key.childKey
            ? range.start
            : null;
      case _SectionRole.footer:
        final footer = section.footer;
        return footer != null && footer.key == key.childKey
            ? range.start + section._slotCount - 1
            : null;
      case _SectionRole.row:
        final rows = range.rows!;
        final childKey = key.childKey;
        final int? local;
        if (childKey == null ||
            rows is SliverChildBuilderDelegate &&
                rows.findChildIndexCallback == null) {
          local = key.local;
        } else {
          local = rows.findIndexByKey(childKey);
        }
        if (local == null || local < 0 || local >= section._rowCount) {
          return null;
        }
        return range.start + section._headerCount + local;
    }
  }

  _ListRange? _rangeAt(int index) {
    if (index < 0 || index >= _count) return null;
    var first = 0;
    var last = _ranges.length - 1;
    while (first < last) {
      final next = (first + last + 1) ~/ 2;
      if (_ranges[next].start <= index) {
        first = next;
      } else {
        last = next - 1;
      }
    }
    return _ranges[first];
  }
}

class _ListRange {
  const _ListRange(this.widget, this.start, this.scope, [this.rows]);

  final Widget widget;
  final int start;
  final Object scope;
  final SliverChildDelegate? rows;
}

enum _SectionRole { header, row, footer }

class _SectionKey extends LocalKey {
  const _SectionKey(this.scope, this.role, this.childKey, this.local);

  final Object scope;
  final _SectionRole role;
  final Key? childKey;
  final int local;

  Object get _identity => childKey ?? local;

  @override
  bool operator ==(Object other) =>
      other is _SectionKey &&
      scope == other.scope &&
      role == other.role &&
      _identity == other._identity;

  @override
  int get hashCode => Object.hash(scope, role, _identity);
}
