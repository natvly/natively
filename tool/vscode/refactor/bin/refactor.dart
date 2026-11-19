import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:analyzer/diagnostic/diagnostic.dart';
import 'package:analyzer/file_system/overlay_file_system.dart';
import 'package:analyzer/file_system/physical_file_system.dart';

const _publicImport = 'package:natively/natively.dart';
const _widgetLibrary = 'package:natively_framework/src/widget.dart';
const _flexLibrary = 'package:natively_widgets/src/flex.dart';
const _simpleWrappers = [
  'Center',
  'Container',
  'Padding',
  'Column',
  'Row',
  'SizedBox',
];
final _trivia = RegExp(r'^[\s,]*$');

typedef Edit = ({int start, int end, String text});
typedef Capture = ({String type, String name});

Future<void> main(List<String> args) async {
  _Analysis? analysis;
  try {
    final lines = stdin.transform(utf8.decoder).transform(const LineSplitter());
    await for (final line in lines) {
      final request = jsonDecode(line) as Map<String, dynamic>;
      final root = request['root'] as String;
      final sdk = args.isEmpty ? request['sdkPath'] as String : args.single;
      analysis ??= _Analysis(root, sdk);

      Map<String, Object?> response;
      try {
        if (request['operation'] == 'invalidate') {
          analysis.invalidate(request['file'] as String);
          response = {};
        } else {
          response = await _refactor(analysis, request);
        }
      } on FormatException catch (error) {
        response = {'error': error.message};
      } catch (error, stack) {
        stderr.writeln('$error\n$stack');
        response = {
          'error':
              'Dart could not analyze the widget edit. See the Natively output channel.',
        };
      }
      stdout.writeln(jsonEncode({'id': request['id'], ...response}));
    }
  } finally {
    await analysis?.collection.dispose();
  }
}

class _Analysis {
  _Analysis(String root, String sdk) {
    collection = AnalysisContextCollection(
      includedPaths: [root],
      resourceProvider: provider,
      sdkPath: sdk,
    );
  }

  final provider = OverlayResourceProvider(PhysicalResourceProvider.INSTANCE);
  late final AnalysisContextCollection collection;
  String? _file;
  String? _source;
  int _stamp = 0;

  void invalidate(String file) {
    if (file != _file) collection.contextFor(file).changeFile(file);
  }

  void update(String file, String source) {
    if (_file == file && _source == source) return;
    final previous = _file;
    if (previous != null && previous != file) {
      provider.removeOverlay(previous);
      collection.contextFor(previous).changeFile(previous);
    }
    _file = file;
    _source = source;
    provider.setOverlay(file, content: source, modificationStamp: ++_stamp);
    collection.contextFor(file).changeFile(file);
  }

  Future<ResolvedUnitResult> resolve(String file) async {
    final context = collection.contextFor(file);
    await context.applyPendingFileChanges();
    final result = await context.currentSession.getResolvedUnit(file);
    if (result is! ResolvedUnitResult) {
      throw const FormatException(
        'Run natively pub get before editing widgets.',
      );
    }
    return result;
  }

  Future<Map<String, bool>> wrapperConstructors(String file) async {
    final session = collection.contextFor(file).currentSession;
    final library = await session.getLibraryByUri(_publicImport);
    if (library is! LibraryElementResult) return {};
    final exports = library.element.exportNamespace;
    final constructors = <String, bool>{};
    for (final name in [..._simpleWrappers, 'Expanded', 'Flexible']) {
      final element = exports.get2(name);
      if (element is! ClassElement) continue;
      final constructor = element.unnamedConstructor;
      if (constructor == null) continue;

      final slot = name == 'Column' || name == 'Row' ? 'children' : 'child';
      final supportedArguments = {
        'key',
        slot,
        if (name == 'Padding') 'padding',
      };
      final parameters = constructor.formalParameters;
      if (parameters.any(
            (parameter) => parameter.name == slot && parameter.isNamed,
          ) &&
          parameters.every(
            (parameter) =>
                !parameter.isRequired ||
                (parameter.isNamed &&
                    supportedArguments.contains(parameter.name)),
          )) {
        constructors[name] = constructor.isConst;
      }
    }
    return constructors;
  }
}

Future<Map<String, Object?>> _refactor(
  _Analysis analysis,
  Map<String, dynamic> request,
) async {
  final file = request['file'] as String;
  final source = request['text'] as String;
  analysis.update(file, source);
  final resolved = await analysis.resolve(file);
  final start = request['start'] as int;
  final end = request['end'] as int;
  final operation = request['operation'] as String;
  final selection = resolved.unit.nodeCovering(
    offset: start,
    length: end - start,
  );
  final converted = operation == 'available' || operation == 'stateful'
      ? _asStateful(source, resolved.unit, selection)
      : null;
  final widget = _selectedWidget(selection);
  final wrappers =
      widget != null && (operation == 'available' || operation == 'wrap')
      ? await analysis.wrapperConstructors(file)
      : const <String, bool>{};
  if (operation == 'available') {
    return {
      'actions': [
        if (converted != null) 'stateful',
        if (widget != null)
          ..._available(source, resolved.unit, widget, wrappers),
      ],
    };
  }
  if (widget == null && operation != 'stateful') {
    throw const FormatException('Select a Natively widget constructor.');
  }

  final edits = switch (operation) {
    'stateful' =>
      converted ??
          (throw const FormatException(
            'Select a concrete Natively StatelessWidget class.',
          )),
    'moveUp' => _move(source, widget!, -1),
    'moveDown' => _move(source, widget!, 1),
    'wrap' => _wrap(
      source,
      resolved.unit,
      widget!,
      request['name'] as String,
      wrappers,
    ),
    'remove' => _remove(source, widget!),
    'swapParent' => _swap(source, widget!, withParent: true),
    'swapChild' => _swap(source, widget!, withParent: false),
    'extract' => _extract(
      source,
      resolved.unit,
      widget!,
      request['name'] as String,
    ),
    _ => throw const FormatException('Unknown widget edit.'),
  };

  var changed = source;
  for (final edit in [...edits]..sort((a, b) => b.start.compareTo(a.start))) {
    changed = changed.replaceRange(edit.start, edit.end, edit.text);
  }
  analysis.update(file, changed);
  try {
    final updated = await analysis.resolve(file);
    _checkNewErrors(resolved.diagnostics, updated.diagnostics);
  } finally {
    analysis.update(file, source);
  }
  final cursor = switch (operation) {
    'moveUp' => edits.first.start,
    'moveDown' =>
      edits.last.start +
          edits.first.text.length -
          (edits.first.end - edits.first.start),
    _ => null,
  };
  return {
    'edits': [
      for (final edit in edits)
        {'start': edit.start, 'end': edit.end, 'text': edit.text},
    ],
    'cursor': cursor,
  };
}

List<String> _available(
  String source,
  CompilationUnit unit,
  InstanceCreationExpression widget,
  Map<String, bool> wrappers,
) {
  bool accepts(List<Edit> Function() operation) {
    try {
      operation();
      return true;
    } on FormatException {
      return false;
    }
  }

  return [
    if (accepts(() => _move(source, widget, -1))) 'moveUp',
    if (accepts(() => _move(source, widget, 1))) 'moveDown',
    if (accepts(() => _extract(source, unit, widget, '_NativelyExtraction')))
      'extract',
    if (accepts(() => _remove(source, widget))) 'remove',
    if (accepts(() => _swap(source, widget, withParent: true))) 'swapParent',
    if (accepts(() => _swap(source, widget, withParent: false))) 'swapChild',
    for (final name in wrappers.keys)
      if (accepts(() => _wrap(source, unit, widget, name, wrappers)))
        'wrap:$name',
  ];
}

void _checkNewErrors(List<Diagnostic> before, List<Diagnostic> after) {
  final counts = <String, int>{};
  for (final diagnostic in before.where(
    (item) => item.severity == Severity.error,
  )) {
    counts.update(diagnostic.message, (count) => count + 1, ifAbsent: () => 1);
  }

  for (final diagnostic in after.where(
    (item) => item.severity == Severity.error,
  )) {
    final count = counts[diagnostic.message] ?? 0;
    if (count == 0) {
      throw FormatException(
        'This edit would introduce a Dart error: ${diagnostic.message}',
      );
    }
    counts[diagnostic.message] = count - 1;
  }
}

InstanceCreationExpression? _selectedWidget(AstNode? node) {
  while (node != null) {
    if (node is InstanceCreationExpression && _isWidget(node.staticType)) {
      return node;
    }
    node = node.parent;
  }
  return null;
}

List<Edit>? _asStateful(
  String source,
  CompilationUnit unit,
  AstNode? selection,
) {
  AstNode? node = selection;
  while (node != null && node is! ClassDeclaration) {
    node = node.parent;
  }
  if (node is! ClassDeclaration ||
      selection == null ||
      selection.end > node.body.offset ||
      node.abstractKeyword != null ||
      node.withClause != null ||
      node.implementsClause != null) {
    return null;
  }

  final declaration = node;
  final element = declaration.declaredFragment?.element;
  final superclass = declaration.extendsClause?.superclass;
  final parent = element?.supertype?.element;
  if (element == null ||
      superclass == null ||
      parent?.name != 'StatelessWidget' ||
      parent?.library.uri.toString() !=
          'package:natively_framework/src/stateless_widget.dart' ||
      element.typeParameters.isNotEmpty) {
    return null;
  }

  final methods = declaration.body.members.whereType<MethodDeclaration>();
  final build = methods
      .where((method) => method.name.lexeme == 'build' && !method.isStatic)
      .firstOrNull;
  if (build == null ||
      methods.any((method) => method.name.lexeme == 'createState')) {
    return null;
  }
  final name = element.name!;
  final state = '_${name.replaceFirst(RegExp(r'^_+'), '')}State';
  if (unit.declarations.whereType<ClassDeclaration>().any(
    (item) => item.declaredFragment?.element.name == state,
  )) {
    return null;
  }
  final visitor = _MovedBuild(element);
  build.body.accept(visitor);
  if (visitor.usesSuper) return null;

  var body = _slice(source, build);
  for (final edit in visitor.edits.reversed) {
    body = body.replaceRange(
      edit.start - build.offset,
      edit.end - build.offset,
      edit.text,
    );
  }
  final imports = _nativelyImports(unit);
  final prefix = imports.prefix;
  return [
    ...imports.edits,
    (
      start: superclass.offset,
      end: superclass.end,
      text: '${prefix}StatefulWidget',
    ),
    (
      start: build.offset,
      end: build.end,
      text: '@override\n  ${prefix}State<$name> createState() => $state();',
    ),
    (
      start: declaration.end,
      end: declaration.end,
      text: '\n\nclass $state extends ${prefix}State<$name> {\n  $body\n}',
    ),
  ];
}

class _MovedBuild extends RecursiveAstVisitor<void> {
  _MovedBuild(this.owner);

  final ClassElement owner;
  final List<Edit> edits = [];
  bool usesSuper = false;

  @override
  void visitThisExpression(ThisExpression node) {
    edits.add((start: node.offset, end: node.end, text: 'widget'));
  }

  @override
  void visitSuperExpression(SuperExpression node) {
    usesSuper = true;
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final parent = node.parent;
    final implicitCall = parent is MethodInvocation && parent.target == null;
    if (node.inDeclarationContext() || (node.isQualified && !implicitCall)) {
      return;
    }

    final member = node.element;
    final declaringType = member?.enclosingElement;
    if (declaringType is! InterfaceElement) return;
    if (declaringType != owner &&
        !owner.allSupertypes.any((type) => type.element == declaringType)) {
      return;
    }
    final isStatic = switch (member) {
      PropertyAccessorElement(:final isStatic) => isStatic,
      MethodElement(:final isStatic) => isStatic,
      _ => null,
    };
    if (isStatic == null) return;
    final prefix = isStatic ? '${declaringType.name}.' : 'widget.';
    edits.add((start: node.offset, end: node.offset, text: prefix));
  }
}

bool _isWidget(DartType? type) {
  if (type is! InterfaceType) return false;

  bool isBase(InterfaceElement element) =>
      element.name == 'Widget' &&
      element.library.uri.toString() == _widgetLibrary;

  return isBase(type.element) ||
      type.allSupertypes.any((type) => isBase(type.element));
}

List<Edit> _move(
  String source,
  InstanceCreationExpression widget,
  int direction,
) {
  final siblings = widget.parent;
  final owner = siblings?.parent;
  final constructor = owner?.parent?.parent;
  if (siblings is! ListLiteral ||
      owner is! NamedArgument ||
      owner.name.lexeme != 'children' ||
      constructor is! InstanceCreationExpression ||
      !_isWidget(constructor.staticType)) {
    throw const FormatException(
      'Select a direct widget in a Natively children list.',
    );
  }

  final index = siblings.elements.indexOf(widget);
  final adjacentIndex = index + direction;
  if (adjacentIndex < 0 || adjacentIndex >= siblings.elements.length) {
    throw const FormatException('There is no widget in that direction.');
  }
  final adjacent = siblings.elements[adjacentIndex];
  if (adjacent is! InstanceCreationExpression ||
      !_isWidget(adjacent.staticType)) {
    throw const FormatException(
      'The adjacent list entry must be a widget constructor.',
    );
  }

  final first = direction < 0 ? adjacent : widget;
  final second = direction < 0 ? widget : adjacent;
  if (!_trivia.hasMatch(source.substring(first.end, second.offset))) {
    throw const FormatException(
      'Move the surrounding comment explicitly before swapping these widgets.',
    );
  }
  return [
    (start: first.offset, end: first.end, text: _slice(source, second)),
    (start: second.offset, end: second.end, text: _slice(source, first)),
  ];
}

NamedArgument? _argument(InstanceCreationExpression widget, String name) {
  for (final argument
      in widget.argumentList.arguments.whereType<NamedArgument>()) {
    if (argument.name.lexeme == name) return argument;
  }
  return null;
}

InstanceCreationExpression? _listOwner(InstanceCreationExpression widget) {
  final list = widget.parent;
  final slot = list?.parent;
  final owner = slot?.parent?.parent;
  return list is ListLiteral &&
          slot is NamedArgument &&
          slot.name.lexeme == 'children' &&
          owner is InstanceCreationExpression &&
          _isWidget(owner.staticType)
      ? owner
      : null;
}

List<Edit> _remove(String source, InstanceCreationExpression widget) {
  _checkMultilineLiteral(source, widget);
  final child = _argument(widget, 'child')?.argumentExpression;
  if (child != null && _isWidget(child.staticType)) {
    return [_promoteChild(source, widget, child)];
  }

  final children = _argument(widget, 'children')?.argumentExpression;
  if (children is ListLiteral && children.elements.isNotEmpty) {
    final entries = children.elements;
    final only = entries.length == 1 ? entries.single : null;
    if (only is Expression && _isWidget(only.staticType)) {
      return [_promoteChild(source, widget, only)];
    }
    if (_listOwner(widget) == null ||
        _keyArgument(widget) != null ||
        entries.any(
          (entry) => entry is! Expression || !_isWidget(entry.staticType),
        )) {
      throw const FormatException(
        'Only an unkeyed wrapper in a children list can promote several direct widgets.',
      );
    }
    final first = entries.first;
    final last = entries.last;
    _checkTrivia(source.substring(children.leftBracket.end, first.offset));
    _checkTrivia(source.substring(last.end, children.rightBracket.offset));
    final indent = _indent(source, widget.offset);
    final result = _indented(
      source.substring(first.offset, last.end),
      _indent(source, first.offset),
      indent,
    ).trimLeft();
    return [(start: widget.offset, end: widget.end, text: result)];
  }

  if (_listOwner(widget) == null) {
    throw const FormatException(
      'Remove a wrapper with a child or a direct entry in a children list.',
    );
  }
  final list = widget.parent! as ListLiteral;
  final entries = list.elements;
  final index = entries.indexOf(widget);
  final next = index + 1 < entries.length ? entries[index + 1] : null;
  if (next != null) {
    _checkTrivia(source.substring(widget.end, next.offset));
    return [(start: widget.offset, end: next.offset, text: '')];
  }

  final tail = list.rightBracket.offset;
  _checkTrivia(source.substring(widget.end, tail));
  final comma = source.indexOf(',', widget.end);
  final end = comma >= 0 && comma < tail ? comma + 1 : widget.end;
  return [(start: widget.offset, end: end, text: '')];
}

Edit _promoteChild(
  String source,
  InstanceCreationExpression widget,
  Expression child,
) {
  var childSource = _slice(source, child);
  final parentKey = _keyArgument(widget);
  final childConstructor = child is InstanceCreationExpression ? child : null;
  if (parentKey != null) {
    if (childConstructor == null || _keyArgument(childConstructor) != null) {
      throw const FormatException(
        'Both widget keys cannot occupy the same slot after removing this wrapper.',
      );
    }
    final close = childConstructor.argumentList.rightParenthesis.offset;
    final arguments = childConstructor.argumentList.arguments;
    final insertion = arguments.isEmpty ? close : arguments.last.end;
    final tail = source.substring(insertion, close);
    _checkTrivia(tail);
    final separator = arguments.isEmpty ? '' : ', ';
    childSource = childSource.replaceRange(
      insertion - child.offset,
      insertion - child.offset,
      '${separator}key: ${_liftKey(source, widget, forceExplicitConst: !childConstructor.isConst)}',
    );
  }
  if (childConstructor != null &&
      childConstructor.isConst &&
      childConstructor.keyword == null &&
      !widget.inConstantContext) {
    childSource = 'const $childSource';
  }
  final promoted = _indented(
    childSource,
    _indent(source, child.offset),
    _indent(source, widget.offset),
  ).trimLeft();
  return (start: widget.offset, end: widget.end, text: promoted);
}

List<Edit> _swap(
  String source,
  InstanceCreationExpression widget, {
  required bool withParent,
}) {
  final outer = withParent && widget.parent is NamedArgument
      ? widget.parent?.parent?.parent
      : widget;
  if (outer is! InstanceCreationExpression || !_isWidget(outer.staticType)) {
    throw const FormatException(
      'Select a widget with a direct widget parent or child.',
    );
  }
  final inner = _argument(outer, 'child')?.argumentExpression;
  if (inner is! InstanceCreationExpression ||
      !_isWidget(inner.staticType) ||
      (withParent && !identical(inner, widget))) {
    throw const FormatException('Both wrappers must have a direct child.');
  }
  final content = _argument(inner, 'child')?.argumentExpression;
  if (content == null ||
      !_isWidget(content.staticType) ||
      _keyArgument(outer) != null ||
      _keyArgument(inner) != null ||
      outer.isConst != inner.isConst) {
    throw const FormatException(
      'Swapping requires unkeyed single-child wrappers with matching const semantics.',
    );
  }
  _checkParentData(outer);
  _checkParentData(inner);
  _checkMultilineLiteral(source, outer);
  final outerIndent = _indent(source, outer.offset);
  final innerIndent = _indent(source, inner.offset);

  final shell =
      source.substring(outer.offset, inner.offset) +
      _slice(source, content) +
      source.substring(inner.end, outer.end);
  final movedShell = _indented(
    shell,
    outerIndent,
    _indent(source, content.offset),
  ).trimLeft();
  var swapped =
      source.substring(inner.offset, content.offset) +
      movedShell +
      source.substring(content.end, inner.end);
  swapped = _indented(swapped, innerIndent, outerIndent).trimLeft();
  if (outer.keyword?.lexeme == 'const' && inner.keyword == null) {
    swapped = 'const $swapped';
  }
  return [(start: outer.offset, end: outer.end, text: swapped)];
}

void _checkTrivia(String source) {
  if (!_trivia.hasMatch(source)) {
    throw const FormatException(
      'Move the surrounding comment before editing the widget.',
    );
  }
}

String? _liftKey(
  String source,
  InstanceCreationExpression widget, {
  required bool forceExplicitConst,
}) {
  final expression = _keyArgument(widget)?.argumentExpression;
  if (expression == null) return null;
  final needsConst =
      forceExplicitConst &&
      expression is InstanceCreationExpression &&
      expression.isConst &&
      expression.keyword == null;
  return '${needsConst ? 'const ' : ''}${_slice(source, expression)}';
}

List<Edit> _wrap(
  String source,
  CompilationUnit unit,
  InstanceCreationExpression widget,
  String name,
  Map<String, bool> wrappers,
) {
  _checkParentData(widget);
  _checkMultilineLiteral(source, widget);
  final canUseConst = wrappers[name];
  if (canUseConst == null || (!canUseConst && widget.inConstantContext)) {
    throw FormatException('$name is unavailable in this widget context.');
  }
  final selectedType = widget.staticType;
  if (selectedType is InterfaceType &&
      selectedType.element.name == name &&
      selectedType.element.library.uri.toString().startsWith(
        'package:natively_widgets/',
      )) {
    throw FormatException('This widget is already a $name.');
  }
  if (name == 'Expanded' || name == 'Flexible') {
    final owner = _listOwner(widget);
    final type = owner?.staticType;
    if (type is! InterfaceType ||
        ![type, ...type.allSupertypes].any(
          (item) =>
              item.element.name == 'Flex' &&
              item.element.library.uri.toString() == _flexLibrary,
        )) {
      throw FormatException(
        '$name requires a direct child of Row, Column, or Flex.',
      );
    }
  }
  final useConst = canUseConst && widget.isConst;
  final imports = _nativelyImports(unit);
  final (:body, :key) = _separateKey(source, widget);
  final indent = _indent(source, widget.offset);
  final prefix = imports.prefix;
  final children = name == 'Row' || name == 'Column';
  final child = _indented(body, indent, children ? '    ' : '  ').split('\n');
  child[child.length - 1] += ',';
  final slots = [
    if (key != null)
      '  key: ${_liftKey(source, widget, forceExplicitConst: !useConst)},',
    if (name == 'Padding') '  padding: const ${prefix}EdgeInsets.all(8),',
    if (name == 'Padding' || (key != null && children)) '',
    if (children) ...[
      '  children: [',
      ...child,
      '  ],',
    ] else ...[
      '  child: ${child.first.trimLeft()}',
      ...child.skip(1),
    ],
  ];
  final code = ['${useConst ? 'const ' : ''}$prefix$name(', ...slots, ')']
      .indexed
      .map((entry) {
        final (index, line) = entry;
        return index == 0 || line.isEmpty ? line : '$indent$line';
      })
      .join('\n');
  return [
    ...imports.edits,
    (start: widget.offset, end: widget.end, text: code),
  ];
}

List<Edit> _extract(
  String source,
  CompilationUnit unit,
  InstanceCreationExpression widget,
  String name,
) {
  _checkParentData(widget);
  _checkMultilineLiteral(source, widget);
  final imports = _nativelyImports(unit);
  final keyArgument = _keyArgument(widget);
  final visitor = _CaptureVisitor(widget, keyArgument);
  widget.accept(visitor);

  final captures = visitor.captures.values;
  final values = [
    if (keyArgument != null)
      'key: ${_slice(source, keyArgument.argumentExpression)}',
    for (final capture in captures) '${capture.name}: ${capture.name}',
  ];
  final parameters = [
    'super.key',
    for (final capture in captures) 'required this.${capture.name}',
  ];
  final fields = [
    for (final capture in captures) '  final ${capture.type} ${capture.name};',
    if (captures.isNotEmpty) '',
  ];

  final withKeyRemoved = _separateKey(source, widget).body;
  final body = captures.isNotEmpty && withKeyRemoved.startsWith('const ')
      ? withKeyRemoved.substring(6)
      : withKeyRemoved;
  var contextName = 'context';
  while (visitor.captures.containsKey(contextName)) {
    contextName = '_$contextName';
  }
  final prefix = imports.prefix;
  final declaration = [
    '',
    '',
    'class $name extends ${prefix}StatelessWidget {',
    '  const $name({${parameters.join(', ')}});',
    '',
    ...fields,
    '  @override',
    '  ${prefix}Widget build(${prefix}BuildContext $contextName) {',
    '    return ${_indented(body, _indent(source, widget.offset), '    ').trimLeft()};',
    '  }',
    '}',
    '',
  ].join('\n');
  final use = '${widget.isConst ? 'const ' : ''}$name(${values.join(', ')})';
  return [
    ...imports.edits,
    (start: widget.offset, end: widget.end, text: use),
    (start: source.trimRight().length, end: source.length, text: declaration),
  ];
}

class _CaptureVisitor extends RecursiveAstVisitor<void> {
  _CaptureVisitor(this.widget, this.keyArgument);

  final InstanceCreationExpression widget;
  final NamedArgument? keyArgument;

  final Map<String, Capture> captures = {};

  @override
  void visitNamedArgument(NamedArgument node) {
    if (!identical(node, keyArgument)) super.visitNamedArgument(node);
  }

  @override
  void visitThisExpression(ThisExpression node) {
    throw const FormatException(
      'Pass values into the subtree explicitly before extracting a reference to this.',
    );
  }

  @override
  void visitSuperExpression(SuperExpression node) {
    throw const FormatException(
      'Pass values into the subtree explicitly before extracting a reference to super.',
    );
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final element = node.element;
    if (node.inDeclarationContext()) return;
    if (element is! LocalVariableElement &&
        element is! FormalParameterElement) {
      if (!node.isQualified &&
          ((element is PropertyAccessorElement &&
                  !element.isStatic &&
                  element.enclosingElement is InterfaceElement) ||
              (element is MethodElement &&
                  !element.isStatic &&
                  element.enclosingElement is InterfaceElement))) {
        throw FormatException(
          'Pass "${node.name}" as a local value before extracting this instance member.',
        );
      }
      return;
    }

    final variable = element as VariableElement;
    final offset = variable.firstFragment.nameOffset;
    if (offset != null && widget.offset <= offset && offset < widget.end) {
      return;
    }
    if (node.inSetterContext()) {
      throw FormatException(
        'Extracting this widget would change writes to "${node.name}".',
      );
    }

    if (!variable.isFinal && !variable.isConst) {
      AstNode? parent = node.parent;
      while (parent != null && parent != widget) {
        if (parent is FunctionExpression) {
          throw FormatException(
            'Use a final value before capturing "${node.name}" in a callback.',
          );
        }
        parent = parent.parent;
      }
    }

    final inferred = node.staticType ?? variable.type;
    captures[node.name] = (type: inferred.getDisplayString(), name: node.name);
  }
}

void _checkParentData(InstanceCreationExpression widget) {
  final type = widget.staticType;
  if (type is InterfaceType &&
      [
        type,
        ...type.allSupertypes,
      ].any((type) => type.element.name == 'ParentDataWidget')) {
    throw const FormatException(
      'Select the child of this parent-data widget to preserve its placement.',
    );
  }
}

void _checkMultilineLiteral(String source, InstanceCreationExpression widget) {
  final body = _slice(source, widget);
  if (body.contains("'''") || body.contains('"""')) {
    throw const FormatException(
      'Move the multiline string into a local value before changing indentation.',
    );
  }
}

NamedArgument? _keyArgument(InstanceCreationExpression widget) {
  for (final argument
      in widget.argumentList.arguments.whereType<NamedArgument>()) {
    if (argument.name.lexeme == 'key') return argument;
  }
  return null;
}

({String body, String? key}) _separateKey(
  String source,
  InstanceCreationExpression widget,
) {
  final arguments = widget.argumentList.arguments;
  final key = _keyArgument(widget);
  if (key == null) return (body: _slice(source, widget), key: null);

  final index = arguments.indexOf(key);
  final start = index == 0 ? key.offset : arguments[index - 1].end;
  final end = index == 0
      ? index + 1 < arguments.length
            ? arguments[index + 1].offset
            : widget.argumentList.rightParenthesis.offset
      : key.end;
  if (!_trivia.hasMatch(source.substring(start, key.offset)) ||
      !_trivia.hasMatch(source.substring(key.end, end))) {
    throw const FormatException(
      'Move the comment beside the key before changing its parent.',
    );
  }
  return (
    body:
        source.substring(widget.offset, start) +
        source.substring(end, widget.end),
    key: _slice(source, key.argumentExpression),
  );
}

({String prefix, List<Edit> edits}) _nativelyImports(CompilationUnit unit) {
  if (unit.directives.any((item) => item is PartOfDirective)) {
    throw const FormatException(
      'Run this action in a library file rather than a part file.',
    );
  }
  for (final directive in unit.directives.whereType<ImportDirective>()) {
    if (directive.uri.stringValue == _publicImport &&
        directive.combinators.isEmpty) {
      final prefix = directive.prefix;
      return (prefix: prefix == null ? '' : '${prefix.name}.', edits: []);
    }
  }

  final imports = unit.directives.whereType<ImportDirective>();
  if (imports.isNotEmpty) {
    final offset = imports.last.end;
    return (
      prefix: '',
      edits: [(start: offset, end: offset, text: "\nimport '$_publicImport';")],
    );
  }
  final directives = unit.directives.where((item) => item is! LibraryDirective);
  final offset = directives.isNotEmpty
      ? directives.first.offset
      : unit.declarations.isEmpty
      ? 0
      : unit.declarations.first.offset;
  return (
    prefix: '',
    edits: [(start: offset, end: offset, text: "import '$_publicImport';\n\n")],
  );
}

String _slice(String source, AstNode node) =>
    source.substring(node.offset, node.end);

String _indent(String source, int offset) {
  final lineStart = offset == 0 ? 0 : source.lastIndexOf('\n', offset - 1) + 1;
  return RegExp(r'^[ \t]*').stringMatch(source.substring(lineStart, offset))!;
}

String _indented(String source, String base, String indent) {
  final lines = source.split('\n');
  return [
    '$indent${lines.first}',
    for (final line in lines.skip(1))
      if (line.isEmpty)
        ''
      else
        '$indent${line.startsWith(base) ? line.substring(base.length) : line}',
  ].join('\n');
}
