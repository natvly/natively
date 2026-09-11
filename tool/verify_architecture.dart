// tool/verify_architecture.dart
//
// Machine-enforceable validator for Natively module boundaries.
// Enforces rules defined in docs/MODULE_BOUNDARIES.md and ARCHITECTURE.md.

import 'dart:io';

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
};

/// Packages permitted to import dart:ffi (only FFI transport packages).
const Set<String> packagesAllowedFfi = {'natively_ffi'};

/// Packages permitted to import dart:ui (pure framework packages must not).
const Set<String> packagesAllowedDartUi = {
  // In Phase 0, no package is permitted to import dart:ui.
};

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

  final lines = pubspecFile.readAsLinesSync();
  bool inDependencies = false;
  final allowed = allowedPackageDependencies[pkgName] ?? <String>{};

  for (int i = 0; i < lines.length; i++) {
    final line = lines[i];
    final trimmed = line.trim();

    if (trimmed.startsWith('#') || trimmed.isEmpty) continue;

    if (line.startsWith('dependencies:')) {
      inDependencies = true;
      continue;
    } else if (line.startsWith('dev_dependencies:') ||
        line.startsWith('dependency_overrides:')) {
      inDependencies = false;
      continue;
    } else if (line.isNotEmpty &&
        !line.startsWith(' ') &&
        !line.startsWith('\t')) {
      inDependencies = false;
    }

    if (inDependencies && (line.startsWith('  ') && !line.startsWith('    '))) {
      final depName = trimmed.split(':').first.trim();
      // Check if it's an internal package dependency
      if (depName.startsWith('natively_') && !allowed.contains(depName)) {
        violations.add(
          Violation(
            package: pkgName,
            file: pubspecFile.path,
            line: i + 1,
            forbiddenTarget: depName,
            rule:
                '$pkgName must NOT depend on $depName (allowed: ${allowed.isEmpty ? 'none' : allowed.join(', ')})',
          ),
        );
      }
    }
  }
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

  final allowed = allowedPackageDependencies[pkgName] ?? <String>{};

  for (final file in dartFiles) {
    final relativePath = file.path.substring(pkgDir.path.length + 1);
    final lines = file.readAsLinesSync();

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (!line.startsWith('import ') && !line.startsWith('export ')) {
        continue;
      }

      // Extract URI from import/export statement
      final match = RegExp(
        r'''^(?:import|export)\s+['"]([^'"]+)['"]''',
      ).firstMatch(line);
      if (match == null) continue;

      final uri = match.group(1)!;

      // 1. Check dart:ffi import
      if (uri == 'dart:ffi' && !packagesAllowedFfi.contains(pkgName)) {
        violations.add(
          Violation(
            package: pkgName,
            file: relativePath,
            line: i + 1,
            forbiddenTarget: uri,
            rule:
                'Only FFI transport packages (${packagesAllowedFfi.join(', ')}) may import dart:ffi',
          ),
        );
      }

      // 2. Check dart:ui import
      if (uri == 'dart:ui' && !packagesAllowedDartUi.contains(pkgName)) {
        violations.add(
          Violation(
            package: pkgName,
            file: relativePath,
            line: i + 1,
            forbiddenTarget: uri,
            rule:
                'Pure framework packages must NOT import dart:ui (Natively renders real native platform UI)',
          ),
        );
      }

      // 3. Check cross-package src imports (e.g. package:foo/src/...)
      if (uri.startsWith('package:') && uri.contains('/src/')) {
        final importedPkg = uri.substring('package:'.length).split('/').first;
        if (importedPkg != pkgName) {
          violations.add(
            Violation(
              package: pkgName,
              file: relativePath,
              line: i + 1,
              forbiddenTarget: uri,
              rule:
                  'Cross-package internal imports (lib/src/) are forbidden. Import public barrel package:$importedPkg/$importedPkg.dart',
            ),
          );
        }
      }

      // 4. Check internal package dependency graph in imports
      if (uri.startsWith('package:natively_')) {
        final importedPkg = uri.substring('package:'.length).split('/').first;
        if (importedPkg != pkgName && !allowed.contains(importedPkg)) {
          violations.add(
            Violation(
              package: pkgName,
              file: relativePath,
              line: i + 1,
              forbiddenTarget: uri,
              rule:
                  '$pkgName must NOT import $importedPkg (allowed packages: ${allowed.isEmpty ? 'none' : allowed.join(', ')})',
            ),
          );
        }
      }
    }
  }
}
