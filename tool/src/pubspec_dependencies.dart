// Shared pubspec dependency parsing for repository validators.
//
// Uses YAML structure rather than indentation heuristics so valid formatting
// cannot bypass production dependency policy or package-boundary checks.

import 'package:yaml/yaml.dart';

class PubspecDependencyEntry {
  const PubspecDependencyEntry({required this.name, required this.line});

  final String name;
  final int line;
}

class PubspecDependencyParseResult {
  const PubspecDependencyParseResult({required this.dependencies, this.error});

  final List<PubspecDependencyEntry> dependencies;
  final String? error;

  bool get isValid => error == null;
}

PubspecDependencyParseResult parseProductionDependencies(String content) {
  final YamlNode document;
  try {
    document = loadYamlNode(content);
  } on YamlException catch (error) {
    return PubspecDependencyParseResult(
      dependencies: const [],
      error: 'Invalid YAML: $error',
    );
  }

  if (document is! YamlMap) {
    return const PubspecDependencyParseResult(
      dependencies: [],
      error: 'Pubspec root must be a YAML mapping.',
    );
  }

  YamlNode? dependenciesNode;
  for (final entry in document.nodes.entries) {
    final key = _yamlKeyValue(entry.key);
    if (key == 'dependencies') {
      dependenciesNode = entry.value;
      break;
    }
  }

  if (dependenciesNode == null ||
      (dependenciesNode is YamlScalar && dependenciesNode.value == null)) {
    return const PubspecDependencyParseResult(dependencies: []);
  }

  if (dependenciesNode is! YamlMap) {
    return const PubspecDependencyParseResult(
      dependencies: [],
      error: 'The "dependencies" section must be a YAML mapping.',
    );
  }

  final dependencies = <PubspecDependencyEntry>[];
  for (final entry in dependenciesNode.nodes.entries) {
    final keyNode = entry.key;
    final rawName = _yamlKeyValue(keyNode);
    if (rawName is! String || rawName.isEmpty) {
      return const PubspecDependencyParseResult(
        dependencies: [],
        error: 'Every dependency key must be a non-empty string.',
      );
    }

    final line = keyNode is YamlNode
        ? keyNode.span.start.line + 1
        : entry.value.span.start.line + 1;

    dependencies.add(PubspecDependencyEntry(name: rawName, line: line));
  }

  return PubspecDependencyParseResult(dependencies: dependencies);
}

Object? _yamlKeyValue(Object? key) {
  if (key is YamlScalar) {
    return key.value;
  }
  return key;
}
