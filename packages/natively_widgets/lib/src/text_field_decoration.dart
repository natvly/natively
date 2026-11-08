part of 'text_field.dart';

const _fieldDecorationProperties = {
  'backgroundColor',
  'borderWidth',
  'borderColor',
  'borderStyle',
  'borders',
  'borderRadius',
  'borderRadiusCorners',
};

/// Structural composition stays compatible when a trailing accessory is cleared.
/// Each child retains its native interaction bounds; only decoration is shared.
class _TextFieldDecoration extends NativeControl {
  const _TextFieldDecoration({required this.textField, required super.child});

  final TextField textField;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  NativeControlElement createElement() => _TextFieldDecorationElement(this);
}

class _TextFieldDecorationElement extends NativeControlElement {
  _TextFieldDecorationElement(_TextFieldDecoration super.widget);

  @override
  Map<String, NativeValue> get properties {
    final field = (widget as _TextFieldDecoration).textField;
    if (field.decoration?.suffixIcon == null) return const {};

    // This is the fixed Row -> Expanded -> editor branch, not an accessory scan.
    Element? branch = child;
    while (branch != null && branch is! _TextFieldElement) {
      Element? first;
      branch.visitChildren((element) => first ??= element);
      branch = first;
    }
    if (branch is! _TextFieldElement) return const {};

    final properties = field.computeProperties(branch)
      ..removeWhere((name, _) => !_fieldDecorationProperties.contains(name));
    final node = branch.layoutNode;
    if (field.tapTargetSize != null &&
        node is IntrinsicLeafLayoutNode &&
        node.hasSize) {
      properties['editorVisualHeight'] = NativeDoubleValue(node.fittedHeight);
    }
    return properties;
  }
}

class _TextFieldRow extends Row {
  const _TextFieldRow({
    super.textDirection,
    super.crossAxisAlignment,
    super.children,
  });

  @override
  LayoutNode createLayoutNode() => _TextFieldRowLayout();
}

class _TextFieldRowLayout extends FlexLayoutNode {
  _TextFieldRowLayout() : super(direction: Axis.horizontal);

  @override
  void performLayout() {
    if (children.length != 1) {
      super.performLayout();
      return;
    }

    // An absent suffix must preserve the original editor's parent constraints,
    // including tight cross-axis minima and unconstrained horizontal fitting.
    final editor = children.single;
    editor.layout(constraints!, parentUsesSize: true);
    size = editor.size;
    (editor.parentData! as FlexParentData).offset = Offset.zero;
  }
}
