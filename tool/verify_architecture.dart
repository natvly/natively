// tool/verify_architecture.dart
//
// Machine-enforceable validator for Natively module boundaries.
// Enforces rules defined in docs/MODULE_BOUNDARIES.md and ARCHITECTURE.md.

import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';

import 'src/pubspec_dependencies.dart';

/// Allowed internal package dependencies per docs/MODULE_BOUNDARIES.md.
const Map<String, Set<String>> allowedPackageDependencies = {
  'natively_foundation': {},
  'natively_geometry': {'natively_foundation'},
  'natively_framework': {'natively_foundation'},
  'natively_layout': {'natively_foundation', 'natively_geometry'},
  'natively_native_model': {'natively_foundation', 'natively_geometry'},
  'natively_widgets': {
    'natively_foundation',
    'natively_framework',
    'natively_layout',
    'natively_native_model',
  },
  'natively_engine': {
    'natively_foundation',
    'natively_framework',
    'natively_layout',
    'natively_native_model',
  },
  'natively_ffi': {'natively_foundation', 'natively_native_model'},
  'natively_plugins': {
    'natively_foundation',
    'natively_framework',
    'natively_native_model',
  },
  'natively_runtime': {'natively_foundation', 'natively_engine'},
  'natively_cli': {'natively_foundation'},
  'natively': {
    'natively_foundation',
    'natively_geometry',
    'natively_framework',
    'natively_layout',
    'natively_native_model',
    'natively_widgets',
    'natively_engine',
    'natively_runtime',
    'natively_ffi',
  },
};

/// Packages permitted to import dart:ffi (only FFI transport packages).
const Set<String> packagesAllowedFfi = {'natively_ffi'};

/// Packages permitted to import dart:ui (pure framework packages must not).
const Set<String> packagesAllowedDartUi = {'natively'};

/// Validates that all production packages under packages/ match the authoritative set.
///
/// Disallows rogue or unexpected packages (such as common/, utils/, helpers/, or
/// experimental_runtime/) from being added without an explicit architectural decision
/// and ADR where required.
List<Violation> validateProductionPackageNames(
  Iterable<String> actualPackageNames,
  Set<String> authoritativePackageNames,
) {
  final violations = <Violation>[];
  for (final pkgName in actualPackageNames) {
    if (!authoritativePackageNames.contains(pkgName)) {
      violations.add(
        Violation(
          package: pkgName,
          file: 'packages/$pkgName',
          line: 1,
          forbiddenTarget: pkgName,
          rule:
              'Unknown production package "$pkgName" found under packages/. '
              'Adding a production package requires an explicit architecture decision, '
              'documentation in ARCHITECTURE.md and docs/MODULE_BOUNDARIES.md, '
              'and an approved ADR where required. Arbitrary utility packages '
              '(such as common/, utils/, helpers/) are strictly prohibited per '
              'the "No utility dumping ground" rule in docs/MODULE_BOUNDARIES.md.',
        ),
      );
    }
  }
  return violations;
}

class Violation {
  Violation({
    required this.package,
    required this.file,
    required this.line,
    required this.forbiddenTarget,
    required this.rule,
  });

  final String package;
  final String file;
  final int line;
  final String forbiddenTarget;
  final String rule;

  @override
  String toString() {
    return '[ARCHITECTURE VIOLATION]\n'
        '  Offending package : $package\n'
        '  File              : $file:$line\n'
        '  Forbidden target  : $forbiddenTarget\n'
        '  Violated rule     : $rule\n';
  }
}

void main(List<String> args) {
  final repoRoot = Directory.current;
  final packagesDir = Directory('${repoRoot.path}/packages');

  if (!packagesDir.existsSync()) {
    stderr.writeln(
      'Error: packages directory not found at ${packagesDir.path}',
    );
    exit(1);
  }

  final violations = <Violation>[];
  final packageDirs = packagesDir.listSync().whereType<Directory>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  stdout.writeln('====================================================');
  stdout.writeln('  Natively Architecture & Boundary Validator');
  stdout.writeln('  Specification: docs/MODULE_BOUNDARIES.md');
  stdout.writeln('====================================================\n');

  final actualPkgNames = packageDirs
      .map((d) => d.uri.pathSegments.where((s) => s.isNotEmpty).last)
      .toList();

  violations.addAll(
    validateProductionPackageNames(
      actualPkgNames,
      allowedPackageDependencies.keys.toSet(),
    ),
  );

  for (final pkgDir in packageDirs) {
    final pkgName = pkgDir.uri.pathSegments.where((s) => s.isNotEmpty).last;
    if (!allowedPackageDependencies.containsKey(pkgName)) {
      // Already recorded as an unknown production package violation above.
      continue;
    }

    _validatePubspec(pkgName, pkgDir, violations);
    _validateDartSources(pkgName, pkgDir, violations);
  }

  if (violations.isEmpty) {
    stdout.writeln(
      'SUCCESS: All packages adhere to docs/MODULE_BOUNDARIES.md.',
    );
    stdout.writeln(
      'Validated ${packageDirs.length} packages. 0 violations found.\n',
    );
    exit(0);
  } else {
    stderr.writeln(
      'FAILURE: ${violations.length} architecture violations detected:\n',
    );
    for (final v in violations) {
      stderr.writeln(v);
    }
    stderr.writeln('See docs/MODULE_BOUNDARIES.md for dependency rules.');
    exit(1);
  }
}

/// Validates production dependencies declared in a package pubspec.
///
/// YAML is parsed structurally so legal indentation changes, inline maps, and
/// nested dependency configuration cannot bypass internal package boundaries.
List<Violation> validatePubspecDependencyContent(
  String pkgName,
  String pubspecContent,
  String targetPath,
) {
  final violations = <Violation>[];
  final allowed = allowedPackageDependencies[pkgName] ?? <String>{};
  final parsed = parseProductionDependencies(pubspecContent);

  if (!parsed.isValid) {
    violations.add(
      Violation(
        package: pkgName,
        file: targetPath,
        line: 1,
        forbiddenTarget: 'invalid pubspec dependencies',
        rule:
            'Could not structurally parse production dependencies in $targetPath: ${parsed.error}',
      ),
    );
    return violations;
  }

  for (final dependency in parsed.dependencies) {
    final depName = dependency.name;
    if (depName.startsWith('natively_') && !allowed.contains(depName)) {
      violations.add(
        Violation(
          package: pkgName,
          file: targetPath,
          line: dependency.line,
          forbiddenTarget: depName,
          rule:
              '$pkgName must NOT depend on $depName (allowed: ${allowed.isEmpty ? 'none' : allowed.join(', ')})',
        ),
      );
    }
  }

  return violations;
}

void _validatePubspec(
  String pkgName,
  Directory pkgDir,
  List<Violation> violations,
) {
  final pubspecFile = File('${pkgDir.path}/pubspec.yaml');
  if (!pubspecFile.existsSync()) {
    violations.add(
      Violation(
        package: pkgName,
        file: pubspecFile.path,
        line: 1,
        forbiddenTarget: 'missing pubspec.yaml',
        rule: 'Every package must have a valid pubspec.yaml',
      ),
    );
    return;
  }

  violations.addAll(
    validatePubspecDependencyContent(
      pkgName,
      pubspecFile.readAsStringSync(),
      pubspecFile.path,
    ),
  );
}

class _DirectiveReference {
  const _DirectiveReference({required this.uri, required this.line});

  final String uri;
  final int line;
}

List<_DirectiveReference> _extractImportExportDirectives(
  String source,
  String targetPath,
  List<Violation> violations,
  String pkgName,
) {
  final parseResult = parseString(
    content: source,
    path: targetPath,
    throwIfDiagnostics: false,
  );

  if (parseResult.errors.isNotEmpty) {
    final firstError = parseResult.errors.first;
    final location = parseResult.lineInfo.getLocation(firstError.offset);
    violations.add(
      Violation(
        package: pkgName,
        file: targetPath,
        line: location.lineNumber,
        forbiddenTarget: 'unparseable Dart source',
        rule:
            'Dart source contains parse diagnostics, so import/export boundaries cannot be verified fail-closed: ${firstError.message}',
      ),
    );
    return const [];
  }

  final directives = <_DirectiveReference>[];

  void addUri(String? uri, int offset) {
    if (uri == null) {
      final location = parseResult.lineInfo.getLocation(offset);
      violations.add(
        Violation(
          package: pkgName,
          file: targetPath,
          line: location.lineNumber,
          forbiddenTarget: 'import/export directive',
          rule:
              'Unable to resolve an import/export URI. Directive URIs must be structurally parseable so package-boundary checks cannot be bypassed.',
        ),
      );
      return;
    }

    directives.add(
      _DirectiveReference(
        uri: uri,
        line: parseResult.lineInfo.getLocation(offset).lineNumber,
      ),
    );
  }

  for (final directive in parseResult.unit.directives) {
    if (directive is ImportDirective) {
      addUri(directive.uri.stringValue, directive.offset);
      for (final configuration in directive.configurations) {
        addUri(configuration.uri.stringValue, configuration.offset);
      }
    } else if (directive is ExportDirective) {
      addUri(directive.uri.stringValue, directive.offset);
      for (final configuration in directive.configurations) {
        addUri(configuration.uri.stringValue, configuration.offset);
      }
    }
  }

  return directives;
}

/// Validates import/export directives in one Dart library.
///
/// Directives are parsed through the Dart analyzer AST so legal newlines,
/// comments, and conditional URIs cannot hide forbidden package edges.
List<Violation> validateDartSourceContent(
  String pkgName,
  String source,
  String targetPath,
) {
  final violations = <Violation>[];
  final allowed = allowedPackageDependencies[pkgName] ?? <String>{};

  final directives = _extractImportExportDirectives(
    source,
    targetPath,
    violations,
    pkgName,
  );

  for (final directive in directives) {
    final uri = directive.uri;

    // 1. Check dart:ffi import/export.
    if (uri == 'dart:ffi' && !packagesAllowedFfi.contains(pkgName)) {
      violations.add(
        Violation(
          package: pkgName,
          file: targetPath,
          line: directive.line,
          forbiddenTarget: uri,
          rule:
              'Only FFI transport packages (${packagesAllowedFfi.join(', ')}) may import/export dart:ffi',
        ),
      );
    }

    // 2. Check dart:ui import/export.
    if (uri == 'dart:ui' && !packagesAllowedDartUi.contains(pkgName)) {
      violations.add(
        Violation(
          package: pkgName,
          file: targetPath,
          line: directive.line,
          forbiddenTarget: uri,
          rule:
              'Pure framework packages must NOT import/export dart:ui (Natively renders real native platform UI)',
        ),
      );
    }

    // 3. Check cross-package src imports/exports.
    if (uri.startsWith('package:') && uri.contains('/src/')) {
      final importedPkg = uri.substring('package:'.length).split('/').first;
      if (importedPkg != pkgName) {
        violations.add(
          Violation(
            package: pkgName,
            file: targetPath,
            line: directive.line,
            forbiddenTarget: uri,
            rule:
                'Cross-package internal imports/exports (lib/src/) are forbidden. Import the public barrel package:$importedPkg/$importedPkg.dart',
          ),
        );
      }
    }

    // 4. Check internal package dependency graph in imports/exports.
    if (uri.startsWith('package:natively_') ||
        uri.startsWith('package:natively/')) {
      final importedPkg = uri.substring('package:'.length).split('/').first;
      if (importedPkg != pkgName && !allowed.contains(importedPkg)) {
        violations.add(
          Violation(
            package: pkgName,
            file: targetPath,
            line: directive.line,
            forbiddenTarget: uri,
            rule:
                '$pkgName must NOT import/export $importedPkg (allowed packages: ${allowed.isEmpty ? 'none' : allowed.join(', ')})',
          ),
        );
      }
    }
  }

  return violations;
}

void _validateDartSources(
  String pkgName,
  Directory pkgDir,
  List<Violation> violations,
) {
  final libDir = Directory('${pkgDir.path}/lib');
  if (!libDir.existsSync()) return;

  final dartFiles = libDir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'));

  for (final file in dartFiles) {
    final relativePath = file.path.substring(pkgDir.path.length + 1);
    violations.addAll(
      validateDartSourceContent(pkgName, file.readAsStringSync(), relativePath),
    );
  }
}
