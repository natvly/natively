import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';

Future<void> main(List<String> arguments) async {
  if (arguments.isEmpty ||
      arguments.length > 2 ||
      (arguments.length == 2 && arguments[1] != '--members')) {
    throw ArgumentError(
      'Run from the repository root with an output JSON path and optional --members.',
    );
  }
  final includeMembers = arguments.length == 2;
  final root = Directory.current.path;
  final collection = AnalysisContextCollection(
    includedPaths: ['$root/packages'],
  );
  final rows = <Map<String, Object?>>[];
  for (final package in Directory(
    '$root/packages',
  ).listSync().whereType<Directory>()) {
    final lib = Directory('${package.path}/lib');
    if (!lib.existsSync()) continue;
    for (final file in lib.listSync().whereType<File>().where(
      (f) => f.path.endsWith('.dart'),
    )) {
      final result = await collection
          .contextFor(file.path)
          .currentSession
          .getLibraryByUri(file.uri.toString());
      if (result is! LibraryElementResult) continue;
      final entries =
          result.element.exportNamespace.definedNames2.entries.toList()
            ..sort((a, b) => a.key.compareTo(b.key));
      rows.add({
        'library': file.path.substring(root.length + 1),
        'exports': entries
            .map(
              (e) => {
                'name': e.key,
                if (includeMembers) 'declaration': memberRecord(e.value),
                if (includeMembers && e.value is InterfaceElement)
                  'members': publicMembers(e.value as InterfaceElement),
                'documented': declarationComment(e.value) != null,
              },
            )
            .toList(),
      });
    }
  }
  rows.sort(
    (a, b) => (a['library']! as String).compareTo(b['library']! as String),
  );
  File(arguments.first).writeAsStringSync(
    includeMembers
        ? jsonEncode(rows)
        : const JsonEncoder.withIndent('  ').convert(rows),
  );
  for (final row in rows) {
    final entries = row['exports']! as List<Map<String, Object?>>;
    print(
      '${row['library']}: ${entries.length} exports, ${entries.where((e) => e['documented'] == false).length} without declaration docs',
    );
  }
}

String? declarationComment(Element element) =>
    element.documentationComment ??
    (element is PropertyAccessorElement
        ? element.variable.documentationComment
        : null);

String? formalDocumentationSource(FormalParameterElement parameter) {
  if (parameter.documentationComment != null) return 'parameter';
  if (parameter is FieldFormalParameterElement) {
    final field = parameter.field;
    if (field != null && declarationComment(field) != null) {
      return '${field.enclosingElement.name}.${field.name}';
    }
  }
  if (parameter is SuperFormalParameterElement) {
    final forwarded = parameter.superConstructorParameter;
    if (forwarded != null) return formalDocumentationSource(forwarded);
  }
  return null;
}

Map<String, Object?> parameterRecord(FormalParameterElement parameter) {
  final documentationSource = formalDocumentationSource(parameter);
  return {
    'name': parameter.name,
    'type': parameter.type.getDisplayString(),
    'required': parameter.isRequired,
    'named': parameter.isNamed,
    'default': parameter.defaultValueCode,
    'documentationSource': ?documentationSource,
  };
}

Map<String, Object?> memberRecord(Element element) {
  final owner = element.enclosingElement?.name;
  final documentation = declarationComment(element);
  final inheritedDocumentation = <String>{};
  final enclosing = element.enclosingElement;
  if (documentation == null &&
      enclosing is InterfaceElement &&
      element is! ConstructorElement &&
      !(element is ExecutableElement && element.isStatic) &&
      !(element is FieldElement && element.isStatic)) {
    for (final parent in enclosing.allSupertypes) {
      final candidates = <Element>[
        ...parent.element.fields,
        ...parent.element.getters,
        ...parent.element.setters,
        ...parent.element.methods,
      ];
      for (final candidate in candidates) {
        if (memberSlot(candidate) == memberSlot(element) &&
            declarationComment(candidate) != null) {
          inheritedDocumentation.add(
            '${parent.element.name}.${candidate.name}',
          );
        }
      }
    }
  }
  final alias = element is TypeAliasElement ? element.aliasedType : null;
  return {
    'name': element.name,
    'owner': owner,
    'kind': element.kind.name,
    'source': element.firstFragment.libraryFragment?.source.uri.toString(),
    'signature': element.displayString(),
    'documentation': documentation != null
        ? 'declared'
        : inheritedDocumentation.isNotEmpty
        ? 'inherited'
        : 'missing',
    if (inheritedDocumentation.isNotEmpty)
      'documentationSources': inheritedDocumentation.toList(),
    if (element is FunctionTypedElement)
      'parameters': element.formalParameters.map(parameterRecord).toList(),
    if (alias is FunctionType)
      'parameters': alias.formalParameters.map(parameterRecord).toList(),
  };
}

List<Map<String, Object?>> publicMembers(InterfaceElement element) {
  final declared = <Element>[
    if (element is! EnumElement) ...element.constructors,
    ...element.fields.where(
      (field) => !field.isOriginGetterSetter && !field.isOriginEnumValues,
    ),
    ...element.getters.where((getter) => !getter.isOriginVariable),
    ...element.setters.where((setter) => !setter.isOriginVariable),
    ...element.methods,
  ].where((member) => !member.isPrivate).toList();
  final result = declared.map(memberRecord).toList();
  final names = declared.map(memberSlot).toSet();
  final inherited = <String, Element>{};
  for (final parent in element.allSupertypes) {
    if (parent.element.name == 'Object') continue;
    for (final member in <Element>[
      ...parent.element.fields.where(
        (field) => !field.isStatic && !field.isOriginGetterSetter,
      ),
      ...parent.element.getters.where(
        (getter) => !getter.isStatic && !getter.isOriginVariable,
      ),
      ...parent.element.setters.where(
        (setter) => !setter.isStatic && !setter.isOriginVariable,
      ),
      ...parent.element.methods.where((method) => !method.isStatic),
    ]) {
      final slot = memberSlot(member);
      if (member.name == null || member.isPrivate || names.contains(slot)) {
        continue;
      }
      inherited.putIfAbsent(slot, () => member);
    }
  }
  for (final member in inherited.values) {
    result.add({...memberRecord(member), 'inheritedMember': true});
  }
  return result;
}

String memberSlot(Element element) => switch (element) {
  SetterElement() => 'set:${element.name}',
  ConstructorElement() => 'constructor:${element.name}',
  _ => 'member:${element.name}',
};
