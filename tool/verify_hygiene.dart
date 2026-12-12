// tool/verify_hygiene.dart
//
// Repository hygiene and integrity validator.
// Enforces:
// - Approved external production dependency policy
// - Package skeleton metadata & workspace resolution
// - Phase -1 pre-implementation gate status in spikes/flutter_zero/RESULTS.md
// - Phase 0 boundary guardrails (prohibits premature production framework/layout implementation)

import 'dart:io';

import 'format.dart' as canonical_format;
import 'src/pubspec_dependencies.dart';

class HygieneViolation {
  HygieneViolation({
    required this.check,
    required this.target,
    required this.details,
  });

  final String check;
  final String target;
  final String details;

  @override
  String toString() {
    return '[HYGIENE VIOLATION]\n'
        '  Check   : $check\n'
        '  Target  : $target\n'
        '  Details : $details\n';
  }
}

/// Approved external production dependencies for Natively packages.
/// Adding a new production dependency requires deliberate architectural review.
/// Internal package dependencies (natively_*) are validated by tool/verify_architecture.dart.
const Map<String, Set<String>> approvedExternalProductionDependencies = {
  'natively_foundation': {},
  'natively_geometry': {},
  'natively_framework': {},
  'natively_layout': {},
  'natively_native_model': {},
  'natively_widgets': {
    'characters', // Grapheme segmentation; ADR-0022.
    'material_color_utilities', // Seeded semantic palettes; ADR-0054.
  },
  'natively_engine': {},
  'natively_runtime': {},
  'natively_ffi': {},
  'natively_plugins': {},
  'natively_cli': {},
  'natively': {},
};

/// Canonical repository / CI Dart SDK.
const String canonicalDartSdkVersion = '3.13.2';

/// Documented minimum supported Dart SDK tested in CI.
const String expectedMinimumDartSdkVersion = '3.12.0';

/// Documented minimum supported Dart SDK constraint across all packages.
const String expectedPackageSdkConstraint = '^3.12.0';

/// Pinned Flutter compatibility oracle versions per docs/COMPATIBILITY_BASELINE.md.
const String expectedOracleFlutterVersion = '3.47.2';
const String expectedOracleDartVersion = '3.13.2';

/// Pinned Flutter Zero runtime substrate provenance per spikes/flutter_zero/RESULTS.md.
const String expectedFlutterZeroRemote =
    'https://github.com/knopp/flutter_zero.git';
const String expectedFlutterZeroRevision =
    '851a7be53b09c99a7ca52a5f32e5b627592ba1de';

/// Pinned analysis exclusion for Phase -1 Flutter Zero runtime spike app.
/// The spike app requires the pinned Flutter Zero runtime toolchain and contains
/// Flutter-engine-specific code (dart:ui, PlatformDispatcher, flutter_lints)
/// that must not be analysed by the canonical standalone Dart SDK.
const String expectedSpikeAppExclude = 'spikes/flutter_zero/spike_app/**';

/// Exact repository-owned Dart roots formatted by the canonical formatter.
const List<String> expectedCanonicalDartSourcePaths = [
  'packages',
  'test',
  'tool',
];

const List<String> expectedPackages = [
  'natively_foundation',
  'natively_geometry',
  'natively_framework',
  'natively_layout',
  'natively_native_model',
  'natively_widgets',
  'natively_engine',
  'natively_runtime',
  'natively_ffi',
  'natively_plugins',
  'natively_cli',
  'natively',
];

void main(List<String> args) {
  stdout.writeln('====================================================');
  stdout.writeln('  Natively Repository Hygiene & Integrity Validator');
  stdout.writeln(
    '  Checks: approved dependencies, metadata, gate bar, phase bounds, toolchain',
  );
  stdout.writeln('====================================================\n');

  final violations = <HygieneViolation>[];
  final repoRoot = Directory.current;

  // 1. Verify Approved Dependencies: only authorised external production dependencies
  _checkApprovedDependencies(repoRoot, violations);

  // 2. Verify Pre-Implementation Gate in spikes/flutter_zero/RESULTS.md
  _checkPreImplementationGate(repoRoot, violations);

  // 3. Verify Package Skeleton Metadata
  _checkPackageMetadata(repoRoot, violations);

  // 4. Verify Phase Boundary (No Phase 1/2 production framework/layout implementation)
  _checkPhaseBoundaries(repoRoot, violations);

  // 5. Verify Toolchain Reproducibility (pinned CI Dart SDK, consistent constraints, oracle & substrate)
  _checkToolchainReproducibility(repoRoot, violations);

  // 6. Keep ordinary Android page motion under FragmentManager ownership.
  _checkAndroidPageMotionOwnership(repoRoot, violations);

  if (violations.isEmpty) {
    stdout.writeln('SUCCESS: Repository hygiene and integrity checks passed.');
    stdout.writeln('All 6 hygiene suites passed with 0 violations.\n');
    exit(0);
  } else {
    stderr.writeln(
      'FAILURE: ${violations.length} hygiene violations detected:\n',
    );
    for (final v in violations) {
      stderr.writeln(v);
    }
    exit(1);
  }
}

void _checkAndroidPageMotionOwnership(
  Directory repoRoot,
  List<HygieneViolation> violations,
) {
  const path =
      'native/android/src/main/kotlin/com/natively/android/NativelyPageNavigation.kt';
  final source = File('${repoRoot.path}/$path').readAsStringSync();
  final pageTransition = RegExp(
    r'if \(committed\.isNotEmpty\(\) && route\.kind == 0\) \{([^}]*)\}',
  ).firstMatch(source);
  final pageBody = pageTransition?.group(1) ?? '';

  if (!pageBody.contains(
    'setTransition(FragmentTransaction.TRANSIT_FRAGMENT_OPEN)',
  )) {
    violations.add(
      HygieneViolation(
        check: 'Android page motion ownership',
        target: path,
        details:
            'Later page pushes must declare AndroidX Fragment OPEN semantics.',
      ),
    );
  }

  const authoredMotion = [
    'Slide(',
    'Fade(',
    'ObjectAnimator',
    'setCustomAnimations(',
    'translationX',
    'translationY',
    'scaleX',
    'scaleY',
  ];
  if (authoredMotion.any(pageBody.contains) ||
      source.contains('Slide(Gravity.END)')) {
    violations.add(
      HygieneViolation(
        check: 'Android page motion ownership',
        target: path,
        details:
            'Ordinary page motion must not select a Natively-authored visual effect.',
      ),
    );
  }
}

/// Validates external production dependencies in a package pubspec against approved policy.
/// Internal `natively_*` dependencies are validated by `verify_architecture.dart`.
List<HygieneViolation> validatePackageDependenciesContent(
  String pkgName,
  String pubspecContent,
  String targetPath,
) {
  final violations = <HygieneViolation>[];
  final allowedExternal =
      approvedExternalProductionDependencies[pkgName] ?? <String>{};
  final parsed = parseProductionDependencies(pubspecContent);

  if (!parsed.isValid) {
    violations.add(
      HygieneViolation(
        check: 'Approved dependency policy',
        target: targetPath,
        details:
            'Could not structurally parse production dependencies for $pkgName: ${parsed.error}',
      ),
    );
    return violations;
  }

  for (final dependency in parsed.dependencies) {
    final depName = dependency.name;

    // Internal dependencies are validated by verify_architecture.dart.
    if (depName.startsWith('natively_')) continue;

    if (!allowedExternal.contains(depName)) {
      violations.add(
        HygieneViolation(
          check: 'Approved dependency policy',
          target: '$targetPath:${dependency.line}',
          details:
              'Unapproved external production dependency "$depName" in $pkgName. '
              'Approved external production dependencies: '
              '${allowedExternal.isEmpty ? 'none' : allowedExternal.join(', ')}. '
              'Adding a new production dependency requires deliberate architectural review.',
        ),
      );
    }
  }

  return violations;
}

void _checkApprovedDependencies(
  Directory repoRoot,
  List<HygieneViolation> violations,
) {
  final packagesDir = Directory('${repoRoot.path}/packages');
  if (!packagesDir.existsSync()) return;

  for (final pkgName in expectedPackages) {
    final pubspecFile = File('${packagesDir.path}/$pkgName/pubspec.yaml');
    if (!pubspecFile.existsSync()) continue;

    final content = pubspecFile.readAsStringSync();
    violations.addAll(
      validatePackageDependenciesContent(pkgName, content, pubspecFile.path),
    );
  }
}

void _checkPreImplementationGate(
  Directory repoRoot,
  List<HygieneViolation> violations,
) {
  final resultsFile = File('${repoRoot.path}/spikes/flutter_zero/RESULTS.md');
  if (!resultsFile.existsSync()) {
    violations.add(
      HygieneViolation(
        check: 'Pre-implementation gate',
        target: 'spikes/flutter_zero/RESULTS.md',
        details: 'Missing Flutter Zero feasibility spike results file.',
      ),
    );
    return;
  }

  final content = resultsFile.readAsStringSync();
  violations.addAll(validateGateDecisionContent(content, resultsFile.path));
}

List<HygieneViolation> validateGateDecisionContent(
  String content,
  String targetPath,
) {
  final violations = <HygieneViolation>[];

  // Parse the anchored ## Decision section.
  // Requires an exact level-2 heading "## Decision" at the start of a line.
  // Supports both fenced (```...```) and unfenced forms across LF and CRLF.
  final decisionMatch = RegExp(
    r'^[ \t]*##[ \t]+Decision[ \t]*(?:\r?\n)+(?:[ \t]*```[a-zA-Z]*[ \t]*(?:\r?\n))?[ \t]*(GATE:[^\r\n`]+)',
    multiLine: true,
  ).firstMatch(content);

  if (decisionMatch == null) {
    violations.add(
      HygieneViolation(
        check: 'Pre-implementation gate',
        target: targetPath,
        details:
            'Missing or unparseable "## Decision" section in RESULTS.md. Expected exact level-2 heading "## Decision" followed by "GATE: <STATUS>".',
      ),
    );
    return violations;
  }

  final parsedDecision = decisionMatch
      .group(1)!
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  const validDecisions = {
    'GATE: PASSED',
    'GATE: PASSED WITH ACCEPTED LIMITATIONS',
  };

  if (!validDecisions.contains(parsedDecision)) {
    violations.add(
      HygieneViolation(
        check: 'Pre-implementation gate',
        target: targetPath,
        details:
            'Gate decision is "$parsedDecision". Pre-implementation gate requires "GATE: PASSED" or "GATE: PASSED WITH ACCEPTED LIMITATIONS".',
      ),
    );
  }

  // Also verify anchored header if present: **Gate:** <STATUS>
  // When present, the top-level **Gate:** header must agree with the ## Decision value.
  final headerMatch = RegExp(
    r'^[ \t]*\*\*Gate:\*\*[ \t]*(.+)$',
    multiLine: true,
  ).firstMatch(content);

  if (headerMatch != null) {
    final headerStatus = headerMatch
        .group(1)!
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    final String expectedHeader;
    if (parsedDecision == 'GATE: PASSED') {
      expectedHeader = 'PASSED';
    } else if (parsedDecision == 'GATE: PASSED WITH ACCEPTED LIMITATIONS') {
      expectedHeader = 'PASSED WITH ACCEPTED LIMITATIONS';
    } else {
      expectedHeader = parsedDecision.startsWith('GATE:')
          ? parsedDecision.substring('GATE:'.length).trim()
          : parsedDecision;
    }

    final matches = headerStatus == expectedHeader;

    if (!matches) {
      violations.add(
        HygieneViolation(
          check: 'Pre-implementation gate consistency',
          target: targetPath,
          details:
              'Top-level header (**Gate:** $headerStatus) disagrees with ## Decision value ($parsedDecision).',
        ),
      );
    }
  }

  return violations;
}

void _checkPackageMetadata(
  Directory repoRoot,
  List<HygieneViolation> violations,
) {
  final packagesDir = Directory('${repoRoot.path}/packages');
  if (!packagesDir.existsSync()) {
    violations.add(
      HygieneViolation(
        check: 'Package skeleton',
        target: packagesDir.path,
        details: 'Missing packages/ directory.',
      ),
    );
    return;
  }

  for (final pkgName in expectedPackages) {
    final pkgDir = Directory('${packagesDir.path}/$pkgName');
    if (!pkgDir.existsSync()) {
      violations.add(
        HygieneViolation(
          check: 'Package existence',
          target: pkgDir.path,
          details: 'Missing expected package directory "$pkgName".',
        ),
      );
      continue;
    }

    final pubspec = File('${pkgDir.path}/pubspec.yaml');
    if (!pubspec.existsSync()) {
      violations.add(
        HygieneViolation(
          check: 'Package metadata',
          target: pubspec.path,
          details: 'Missing pubspec.yaml for package "$pkgName".',
        ),
      );
    } else {
      final content = pubspec.readAsStringSync();
      final private =
          pkgName == 'natively_cli' || pkgName == 'natively_plugins';
      final valid = private
          ? content.contains('publish_to: none')
          : !content.contains('publish_to:') &&
                content.contains(
                  'repository: https://github.com/natvly/natively',
                );
      if (!valid) {
        violations.add(
          HygieneViolation(
            check: 'Package metadata',
            target: pubspec.path,
            details: private
                ? 'Package "$pkgName" must have "publish_to: none".'
                : 'Package "$pkgName" needs its repository URL and no publish_to.',
          ),
        );
      }
      if (!content.contains('resolution: workspace')) {
        violations.add(
          HygieneViolation(
            check: 'Workspace resolution',
            target: pubspec.path,
            details: 'Package "$pkgName" must declare "resolution: workspace".',
          ),
        );
      }
    }

    final readme = File('${pkgDir.path}/README.md');
    if (!readme.existsSync()) {
      violations.add(
        HygieneViolation(
          check: 'Package documentation',
          target: readme.path,
          details:
              'Missing README.md describing ownership and boundaries for "$pkgName".',
        ),
      );
    }
  }
}

/// Packages legitimately activated for production implementation.
/// Phase 1 activates `natively_foundation` and `natively_framework`.
/// Phase 2 activates `natively_geometry`, `natively_layout`, and `natively_widgets`.
/// Phase 3 activates `natively_native_model` and `natively_engine`.
/// Phase 4 activates `natively_ffi` and minimal `natively_runtime` coordination.
/// Pre-Phase-6 activates `natively` (canonical composition root) and `natively_cli`.
/// Untouched future packages remain strictly protected by Phase 0 boundary checks until their respective phases.
const Set<String> activatedPackages = {
  'natively_foundation',
  'natively_framework',
  'natively_geometry',
  'natively_layout',
  'natively_widgets',
  'natively_native_model',
  'natively_engine',
  'natively_ffi',
  'natively_runtime',
  'natively',
  'natively_cli',
};

/// Validates that during Phase 0, a package's lib/ directory contains ONLY
/// the single canonical package barrel (e.g. `lib/<pkgName>.dart`), with NO
/// implementation files in lib/ or lib/src/.
///
/// NOTE: This is specifically a Phase 0 guardrail for unactivated packages.
List<HygieneViolation> validatePhase0LibFiles(
  String pkgName,
  Iterable<String> relativeDartFilePaths,
  String packagePath,
) {
  final violations = <HygieneViolation>[];
  final canonicalBarrel = 'lib/$pkgName.dart';

  for (final path in relativeDartFilePaths) {
    final normalized = path.replaceAll(r'\', '/');
    if (normalized != canonicalBarrel) {
      violations.add(
        HygieneViolation(
          check: 'Phase 0 Boundary',
          target: '$packagePath/$normalized',
          details:
              'Unexpected Dart file "$normalized" in $pkgName during Phase 0. '
              'Phase 0 package shells must contain only the canonical barrel '
              '($canonicalBarrel). Production implementation files anywhere in lib/ '
              'or lib/src/ are prohibited until the owning phase '
              '(Phase 2 for natively_layout, Phase 3 for natively_engine).',
        ),
      );
    }
  }
  return violations;
}

/// Validates package library source files based on phase activation status.
///
/// For activated packages (Phase 1: `natively_foundation`, `natively_framework`):
/// - Implementation files must reside under `lib/src/`.
/// - Only the canonical barrel and the explicit widgets testing barrel are permitted in `lib/`.
///
/// For unactivated packages (all 9 remaining packages):
/// - Strict Phase 0 boundary protection applies: zero files in `lib/src/`, only the canonical barrel.
List<HygieneViolation> validatePackageLibFiles(
  String pkgName,
  Iterable<String> relativeDartFilePaths,
  String packagePath,
) {
  final violations = <HygieneViolation>[];
  final canonicalBarrel = 'lib/$pkgName.dart';

  if (activatedPackages.contains(pkgName)) {
    for (final path in relativeDartFilePaths) {
      final normalized = path.replaceAll(r'\', '/');
      final isTestingBarrel =
          (pkgName == 'natively_widgets' || pkgName == 'natively') &&
          normalized == 'lib/testing.dart';
      if (normalized != canonicalBarrel &&
          !isTestingBarrel &&
          !normalized.startsWith('lib/src/')) {
        violations.add(
          HygieneViolation(
            check: 'Package source organization',
            target: '$packagePath/$normalized',
            details:
                'Unexpected Dart file "$normalized" directly under lib/ in activated package $pkgName. '
                'Implementation files must be located under lib/src/ and only the '
                'canonical package barrel ($canonicalBarrel) is permitted directly under lib/.',
          ),
        );
      }
    }
  } else {
    violations.addAll(
      validatePhase0LibFiles(pkgName, relativeDartFilePaths, packagePath),
    );
  }

  return violations;
}

/// Validates that a Phase 0 package barrel contains ONLY:
/// - Comments and documentation (single-line `//`, `///`, or multi-line `/* ... */`)
/// - `library;` or `library <name>;` directive
/// - (Optional directive declarations like import/export, without statement packing)
///
/// Rejects any top-level declaration (classes, mixins, enums, extensions,
/// typedefs, top-level functions such as `void reconcile()`, top-level variables/constants
/// such as `final scheduler = ...` or `const something = ...`, getters, setters).
///
/// NOTE: This is specifically a Phase 0 guardrail. When beginning Phase 1,
/// Phase 1 tasks will intentionally evolve/replace the natively_framework check.
/// When beginning Phase 2, Phase 2 tasks will intentionally evolve/replace the natively_layout check.
List<HygieneViolation> validatePhase0BarrelContent(
  String pkgName,
  String content,
  String targetPath,
) {
  final violations = <HygieneViolation>[];
  final directiveStartPattern = RegExp(r'^(?:library|import|export)\b');
  final deprecatedExportMetadata = RegExp(
    r"""^@Deprecated\((?:'[^']*'|"[^"]*")\)$""",
  );

  bool inBlockComment = false;
  bool inDirective = false;
  bool inUnpermittedBlock = false;
  int unpermittedBraceDepth = 0;

  final lines = content.split('\n');
  for (int i = 0; i < lines.length; i++) {
    String line = lines[i].trim();

    // Handle multi-line block comments
    if (inBlockComment) {
      final endCommentIdx = line.indexOf('*/');
      if (endCommentIdx != -1) {
        inBlockComment = false;
        line = line.substring(endCommentIdx + 2).trim();
      } else {
        continue;
      }
    }

    // Strip comments (inline block comments and line comments)
    while (line.contains('/*')) {
      final startIdx = line.indexOf('/*');
      final endIdx = line.indexOf('*/', startIdx + 2);
      if (endIdx != -1) {
        line = (line.substring(0, startIdx) + line.substring(endIdx + 2))
            .trim();
      } else {
        inBlockComment = true;
        line = line.substring(0, startIdx).trim();
        break;
      }
    }

    line = _stripComments(line);
    if (line.isEmpty) {
      continue;
    }

    // Handle continuation of multi-line directive
    if (inDirective) {
      final semiIdx = _findFirstUnquotedSemicolon(line);
      if (semiIdx != -1) {
        inDirective = false;
        final afterSemi = line.substring(semiIdx + 1).trim();
        if (afterSemi.isNotEmpty) {
          violations.add(
            HygieneViolation(
              check: 'Phase 0 Boundary',
              target: '$targetPath:${i + 1}',
              details:
                  'Prohibited content after directive semicolon in $pkgName barrel: "${lines[i].trim()}". '
                  'Directives must be on their own line with nothing following the terminating semicolon.',
            ),
          );
        }
      }
      continue;
    }

    // Handle inside unpermitted block (avoid emitting duplicate violations for every inner line)
    if (inUnpermittedBlock) {
      String cleaned = _stripCommentsAndStrings(line);
      for (int c = 0; c < cleaned.length; c++) {
        if (cleaned[c] == '{') {
          unpermittedBraceDepth++;
        } else if (cleaned[c] == '}') {
          unpermittedBraceDepth--;
          if (unpermittedBraceDepth <= 0) {
            inUnpermittedBlock = false;
            break;
          }
        }
      }
      continue;
    }

    // An annotated re-export remains a directive. Metadata attached to a
    // declaration still falls through to the Phase 0 violation below.
    if (deprecatedExportMetadata.hasMatch(line) &&
        i + 1 < lines.length &&
        lines[i + 1].trimLeft().startsWith('export ')) {
      continue;
    }

    // Top-level: directive check
    if (directiveStartPattern.hasMatch(line)) {
      final semiIdx = _findFirstUnquotedSemicolon(line);
      if (semiIdx != -1) {
        final afterSemi = line.substring(semiIdx + 1).trim();
        if (afterSemi.isNotEmpty) {
          violations.add(
            HygieneViolation(
              check: 'Phase 0 Boundary',
              target: '$targetPath:${i + 1}',
              details:
                  'Prohibited content after directive semicolon in $pkgName barrel: "${lines[i].trim()}". '
                  'Directives must be on their own line with nothing following the terminating semicolon.',
            ),
          );
        }
      } else {
        inDirective = true;
      }
      continue;
    }

    // Top-level: any code or declaration outside comments and directives is forbidden in Phase 0!
    violations.add(
      HygieneViolation(
        check: 'Phase 0 Boundary',
        target: '$targetPath:${i + 1}',
        details:
            'Found prohibited top-level declaration or statement in $pkgName barrel during Phase 0: "${lines[i].trim()}". '
            'Phase 0 barrels must be documentation/directive-only shells. '
            'Classes, functions, variables, constants, layout, or widget declarations are forbidden until their respective phases.',
      ),
    );

    String cleaned = _stripCommentsAndStrings(line);
    for (int c = 0; c < cleaned.length; c++) {
      if (cleaned[c] == '{') {
        unpermittedBraceDepth++;
      } else if (cleaned[c] == '}') {
        unpermittedBraceDepth--;
      }
    }
    if (unpermittedBraceDepth > 0) {
      inUnpermittedBlock = true;
    }
  }

  return violations;
}

int _findFirstUnquotedSemicolon(String line) {
  bool inSingleQuote = false;
  bool inDoubleQuote = false;
  for (int i = 0; i < line.length; i++) {
    final char = line[i];
    if (char == "'" && !inDoubleQuote) {
      if (i == 0 || line[i - 1] != r'\') {
        inSingleQuote = !inSingleQuote;
      }
    } else if (char == '"' && !inSingleQuote) {
      if (i == 0 || line[i - 1] != r'\') {
        inDoubleQuote = !inDoubleQuote;
      }
    } else if (char == ';' && !inSingleQuote && !inDoubleQuote) {
      return i;
    }
  }
  return -1;
}

String _stripComments(String line) {
  bool inSingleQuote = false;
  bool inDoubleQuote = false;
  for (int i = 0; i < line.length - 1; i++) {
    final char = line[i];
    if (char == "'" && !inDoubleQuote) {
      if (i == 0 || line[i - 1] != r'\') {
        inSingleQuote = !inSingleQuote;
      }
    } else if (char == '"' && !inSingleQuote) {
      if (i == 0 || line[i - 1] != r'\') {
        inDoubleQuote = !inDoubleQuote;
      }
    } else if (char == '/' &&
        line[i + 1] == '/' &&
        !inSingleQuote &&
        !inDoubleQuote) {
      return line.substring(0, i).trim();
    }
  }
  return line.trim();
}

String _stripCommentsAndStrings(String line) {
  var result = _stripComments(line);
  while (result.contains('/*')) {
    final start = result.indexOf('/*');
    final end = result.indexOf('*/', start + 2);
    if (end != -1) {
      result = result.substring(0, start) + result.substring(end + 2);
    } else {
      result = result.substring(0, start);
      break;
    }
  }
  return result.trim();
}

void _checkPhaseBoundaries(
  Directory repoRoot,
  List<HygieneViolation> violations,
) {
  // PHASE 0 GUARDRAIL:
  // These checks prevent premature implementation across all package shells during Phase 0.
  // Each package shell must contain only its canonical barrel, with no premature production files.
  // In future phases, owning tasks will intentionally evolve/replace the corresponding checks.
  for (final pkgName in expectedPackages) {
    final pkgDir = Directory('${repoRoot.path}/packages/$pkgName');
    if (!pkgDir.existsSync()) continue;

    final libDir = Directory('${pkgDir.path}/lib');
    if (!libDir.existsSync()) continue;

    final dartFiles = libDir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .map((f) => f.path.substring(pkgDir.path.length + 1))
        .toList();

    violations.addAll(validatePackageLibFiles(pkgName, dartFiles, pkgDir.path));

    final barrelFile = File('${libDir.path}/$pkgName.dart');
    if (barrelFile.existsSync()) {
      final content = barrelFile.readAsStringSync();
      violations.addAll(
        validatePhase0BarrelContent(pkgName, content, barrelFile.path),
      );
    }
  }
}

String? _extractCiJobContent(String ciContent, String jobName) {
  final jobStartMatch = RegExp(
    r'(?:^|\n)([ \t]*)' + RegExp.escape(jobName) + r':[ \t]*(?:\r?\n)',
  ).firstMatch(ciContent);
  if (jobStartMatch == null) return null;

  final indent = jobStartMatch.group(1)!.length;
  final startIndex = jobStartMatch.end;
  final lines = ciContent.substring(startIndex).split('\n');
  final jobLines = <String>[];

  for (final line in lines) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) {
      jobLines.add(line);
      continue;
    }
    final lineIndent = line.indexOf(trimmed);
    if (lineIndent <= indent &&
        trimmed.contains(':') &&
        !trimmed.startsWith('-')) {
      break;
    }
    jobLines.add(line);
  }

  return jobLines.join('\n');
}

bool _hasCiJob(String ciContent, String jobName) {
  return _extractCiJobContent(ciContent, jobName) != null;
}

String? _extractJobSdk(String ciContent, String jobName) {
  final jobContent = _extractCiJobContent(ciContent, jobName);
  if (jobContent == null) return null;
  final sdkMatch = RegExp(r'sdk:\s*([^\s\r\n#]+)').firstMatch(jobContent);
  return sdkMatch?.group(1)?.trim();
}

List<HygieneViolation> validateCiSdkContent(
  String ciContent,
  String targetPath,
) {
  final violations = <HygieneViolation>[];

  // 1. Disallow floating channels anywhere in CI.
  const floatingChannels = ['stable', 'latest', 'beta', 'dev'];
  for (final channel in floatingChannels) {
    final pattern = RegExp(r'sdk:\s*' + channel + r'\b');
    if (pattern.hasMatch(ciContent)) {
      violations.add(
        HygieneViolation(
          check: 'Toolchain reproducibility',
          target: targetPath,
          details:
              'CI workflow must not use unpinned floating channel "sdk: $channel". '
              'Canonical CI must be pinned to exact Dart version "$canonicalDartSdkVersion" '
              'and minimum CI to "$expectedMinimumDartSdkVersion".',
        ),
      );
    }
  }

  // 2. Require canonical job to specify exact pinned Dart version.
  if (!_hasCiJob(ciContent, 'validate')) {
    violations.add(
      HygieneViolation(
        check: 'Toolchain reproducibility',
        target: targetPath,
        details:
            'Canonical CI job "validate" missing in $targetPath. '
            'Expected "validate" job pinned to "sdk: $canonicalDartSdkVersion".',
      ),
    );
  } else {
    final pinnedSdk = _extractJobSdk(ciContent, 'validate');
    if (pinnedSdk == null) {
      violations.add(
        HygieneViolation(
          check: 'Toolchain reproducibility',
          target: targetPath,
          details:
              'Canonical CI job "validate" missing Dart SDK pin. '
              'Expected "sdk: $canonicalDartSdkVersion".',
        ),
      );
    } else if (pinnedSdk != canonicalDartSdkVersion) {
      violations.add(
        HygieneViolation(
          check: 'Toolchain reproducibility',
          target: targetPath,
          details:
              'Canonical CI job "validate" pins Dart SDK to "$pinnedSdk", '
              'but canonical repository version is "$canonicalDartSdkVersion".',
        ),
      );
    }
  }

  // 3. Require lower-bound compatibility job "min-sdk" to specify exact pinned Dart version.
  if (!_hasCiJob(ciContent, 'min-sdk')) {
    violations.add(
      HygieneViolation(
        check: 'Toolchain reproducibility',
        target: targetPath,
        details:
            'CI workflow missing required "min-sdk" compatibility job. '
            'Expected "min-sdk" job pinned to "sdk: $expectedMinimumDartSdkVersion".',
      ),
    );
  } else {
    final pinnedMinSdk = _extractJobSdk(ciContent, 'min-sdk');
    if (pinnedMinSdk == null) {
      violations.add(
        HygieneViolation(
          check: 'Toolchain reproducibility',
          target: targetPath,
          details:
              'CI job "min-sdk" missing Dart SDK pin. '
              'Expected "sdk: $expectedMinimumDartSdkVersion".',
        ),
      );
    } else if (pinnedMinSdk != expectedMinimumDartSdkVersion) {
      violations.add(
        HygieneViolation(
          check: 'Toolchain reproducibility',
          target: targetPath,
          details:
              'CI job "min-sdk" pins Dart SDK to "$pinnedMinSdk", '
              'but minimum supported SDK version is "$expectedMinimumDartSdkVersion".',
        ),
      );
    }
  }

  return violations;
}

List<HygieneViolation> validateCiFormatContent(
  String ciContent,
  String targetPath,
) {
  final violations = <HygieneViolation>[];
  final validateJob = _extractCiJobContent(ciContent, 'validate');

  if (validateJob == null) {
    violations.add(
      HygieneViolation(
        check: 'Formatting scope isolation',
        target: targetPath,
        details:
            'Canonical CI job "validate" is missing, so the canonical formatter check cannot be verified.',
      ),
    );
    return violations;
  }

  final canonicalHelperPattern = RegExp(
    r'^[ \t]*(?:-[ \t]+)?run:[ \t]*dart[ \t]+run[ \t]+tool/format\.dart[ \t]+--check[ \t]*$',
    multiLine: true,
  );
  if (!canonicalHelperPattern.hasMatch(validateJob)) {
    violations.add(
      HygieneViolation(
        check: 'Formatting scope isolation',
        target: targetPath,
        details:
            'Canonical CI job "validate" must run exactly "dart run tool/format.dart --check".',
      ),
    );
  }

  final directFormatPattern = RegExp(r'dart\s+format\b', multiLine: true);
  if (directFormatPattern.hasMatch(validateJob)) {
    violations.add(
      HygieneViolation(
        check: 'Formatting scope isolation',
        target: targetPath,
        details:
            'Canonical CI job "validate" must not invoke "dart format" directly. '
            'Use the canonical "dart run tool/format.dart --check" helper so formatter scope remains fail-closed.',
      ),
    );
  }

  return violations;
}

List<HygieneViolation> validateCanonicalFormatPaths(
  Iterable<String> actualPaths,
  String targetPath,
) {
  final violations = <HygieneViolation>[];
  final actual = actualPaths.toList(growable: false);
  final matchesExactly =
      actual.length == expectedCanonicalDartSourcePaths.length &&
      List.generate(
        expectedCanonicalDartSourcePaths.length,
        (index) => actual[index] == expectedCanonicalDartSourcePaths[index],
      ).every((matches) => matches);

  if (!matchesExactly) {
    violations.add(
      HygieneViolation(
        check: 'Formatting scope isolation',
        target: targetPath,
        details:
            'canonicalDartSourcePaths must be exactly '
            '${expectedCanonicalDartSourcePaths.join(', ')}; found '
            '${actual.isEmpty ? 'none' : actual.join(', ')}. '
            'The canonical formatter must not include "." or Phase -1 spike paths.',
      ),
    );
  }

  return violations;
}

List<HygieneViolation> validatePackageSdkConstraintContent(
  String pkgName,
  String pubspecContent,
  String targetPath,
) {
  final violations = <HygieneViolation>[];
  final sdkMatch = RegExp(
    r'environment:\s*\n\s*sdk:\s*([^\s\r\n#]+)',
  ).firstMatch(pubspecContent);

  if (sdkMatch == null) {
    violations.add(
      HygieneViolation(
        check: 'Package SDK constraint consistency',
        target: targetPath,
        details:
            'Package "$pkgName" pubspec.yaml missing "environment: sdk:" constraint.',
      ),
    );
  } else {
    final actualConstraint = sdkMatch.group(1)!.trim();
    if (actualConstraint != expectedPackageSdkConstraint) {
      violations.add(
        HygieneViolation(
          check: 'Package SDK constraint consistency',
          target: targetPath,
          details:
              'Package "$pkgName" declares SDK constraint "$actualConstraint", '
              'expected consistent minimum "$expectedPackageSdkConstraint".',
        ),
      );
    }
  }

  return violations;
}

List<HygieneViolation> validateCompatibilityBaselineContent(
  String content,
  String targetPath,
) {
  final violations = <HygieneViolation>[];

  if (!content.contains('Flutter: $expectedOracleFlutterVersion') ||
      !content.contains('Dart:    $expectedOracleDartVersion')) {
    violations.add(
      HygieneViolation(
        check: 'Compatibility baseline pinned',
        target: targetPath,
        details:
            'Compatibility baseline must remain pinned to Flutter $expectedOracleFlutterVersion and Dart $expectedOracleDartVersion in $targetPath.',
      ),
    );
  }

  return violations;
}

List<HygieneViolation> validateFlutterZeroProvenanceContent(
  String content,
  String targetPath,
) {
  final violations = <HygieneViolation>[];

  if (!content.contains('Flutter Zero remote: $expectedFlutterZeroRemote') ||
      !content.contains(
        'Flutter Zero revision: $expectedFlutterZeroRevision',
      )) {
    violations.add(
      HygieneViolation(
        check: 'Flutter Zero provenance',
        target: targetPath,
        details:
            'Flutter Zero provenance must remain remote "$expectedFlutterZeroRemote" and revision "$expectedFlutterZeroRevision" in $targetPath.',
      ),
    );
  }

  return violations;
}

String _stripYamlComment(String line) {
  bool inSingleQuote = false;
  bool inDoubleQuote = false;
  for (int i = 0; i < line.length; i++) {
    final char = line[i];
    if (char == "'" && !inDoubleQuote) {
      if (i == 0 || line[i - 1] != r'\') {
        inSingleQuote = !inSingleQuote;
      }
    } else if (char == '"' && !inSingleQuote) {
      if (i == 0 || line[i - 1] != r'\') {
        inDoubleQuote = !inDoubleQuote;
      }
    } else if (char == '#' && !inSingleQuote && !inDoubleQuote) {
      return line.substring(0, i).trim();
    }
  }
  return line.trim();
}

List<HygieneViolation> validateAnalysisOptionsExcludeContent(
  String content,
  String targetPath,
) {
  final violations = <HygieneViolation>[];

  // 1. Ensure exactly one top-level 'analyzer:' section exists (no duplicate/conflicting sections)
  final analyzerMatches = RegExp(
    r'(?:^|\n)analyzer:[ \t]*(?:\r?\n)',
  ).allMatches(content).toList();

  if (analyzerMatches.isEmpty) {
    violations.add(
      HygieneViolation(
        check: 'Analysis exclusion',
        target: targetPath,
        details: 'Missing "analyzer:" section in $targetPath.',
      ),
    );
    return violations;
  }
  if (analyzerMatches.length > 1) {
    violations.add(
      HygieneViolation(
        check: 'Analysis exclusion',
        target: targetPath,
        details:
            'Duplicate or conflicting "analyzer:" sections found in $targetPath '
            '(${analyzerMatches.length} occurrences).',
      ),
    );
  }

  // Extract analyzer section lines
  final startIndex = analyzerMatches.first.end;
  final lines = content.substring(startIndex).split('\n');
  final analyzerLines = <String>[];
  for (final line in lines) {
    if (line.isNotEmpty &&
        !line.startsWith(' ') &&
        !line.startsWith('\t') &&
        !line.startsWith('#')) {
      // Reached next top-level section (e.g. linter:)
      break;
    }
    analyzerLines.add(line);
  }

  bool inExclude = false;
  int excludeIndent = 0;
  bool hasSpikeAppExclude = false;

  for (final rawLine in analyzerLines) {
    final line = _stripYamlComment(rawLine);
    if (line.isEmpty) continue;

    final trimmed = line.trim();
    if (trimmed.startsWith('exclude:')) {
      inExclude = true;
      excludeIndent = rawLine.indexOf('exclude:');
      continue;
    }

    if (inExclude) {
      final currentIndent = rawLine.indexOf(trimmed);
      if (currentIndent <= excludeIndent &&
          trimmed.contains(':') &&
          !trimmed.startsWith('-')) {
        inExclude = false;
      } else if (trimmed.startsWith('-')) {
        final item = trimmed.substring(1).trim();
        if (item == expectedSpikeAppExclude) {
          hasSpikeAppExclude = true;
        }
      }
    }
  }

  if (!hasSpikeAppExclude) {
    violations.add(
      HygieneViolation(
        check: 'Analysis exclusion',
        target: targetPath,
        details:
            'Missing required exclusion "$expectedSpikeAppExclude" under "analyzer.exclude" in $targetPath. '
            'The Phase -1 spike is validated with the pinned Flutter Zero runtime toolchain '
            'and contains Flutter/engine-specific code (e.g. dart:ui, PlatformDispatcher, '
            'flutter_lints). The canonical standalone Dart SDK must not analyse Flutter-engine-specific code.',
      ),
    );
  }

  return violations;
}

void _checkToolchainReproducibility(
  Directory repoRoot,
  List<HygieneViolation> violations,
) {
  // 1. Verify CI workflow pinning and formatting isolation
  final ciFile = File('${repoRoot.path}/.github/workflows/ci.yaml');
  if (ciFile.existsSync()) {
    final ciContent = ciFile.readAsStringSync();
    violations.addAll(validateCiSdkContent(ciContent, ciFile.path));
    violations.addAll(validateCiFormatContent(ciContent, ciFile.path));
  } else {
    violations.add(
      HygieneViolation(
        check: 'Toolchain reproducibility',
        target: '.github/workflows/ci.yaml',
        details: 'Missing CI workflow file .github/workflows/ci.yaml.',
      ),
    );
  }

  // 2. Verify Root pubspec SDK constraint
  final rootPubspecFile = File('${repoRoot.path}/pubspec.yaml');
  if (rootPubspecFile.existsSync()) {
    violations.addAll(
      validatePackageSdkConstraintContent(
        'natively_workspace',
        rootPubspecFile.readAsStringSync(),
        rootPubspecFile.path,
      ),
    );
  }

  // 3. Verify Package pubspec SDK constraints
  for (final pkgName in expectedPackages) {
    final pubspecFile = File('${repoRoot.path}/packages/$pkgName/pubspec.yaml');
    if (pubspecFile.existsSync()) {
      violations.addAll(
        validatePackageSdkConstraintContent(
          pkgName,
          pubspecFile.readAsStringSync(),
          pubspecFile.path,
        ),
      );
    }
  }

  // 4. Verify tool/conformance pubspec SDK constraint
  final conformancePubspec = File(
    '${repoRoot.path}/tool/conformance/pubspec.yaml',
  );
  if (conformancePubspec.existsSync()) {
    violations.addAll(
      validatePackageSdkConstraintContent(
        'natively_conformance',
        conformancePubspec.readAsStringSync(),
        conformancePubspec.path,
      ),
    );
  }

  // 5. Verify compatibility baseline pinned
  final baselineFile = File('${repoRoot.path}/docs/COMPATIBILITY_BASELINE.md');
  if (baselineFile.existsSync()) {
    violations.addAll(
      validateCompatibilityBaselineContent(
        baselineFile.readAsStringSync(),
        baselineFile.path,
      ),
    );
  }

  // 6. Verify Flutter Zero provenance
  final resultsFile = File('${repoRoot.path}/spikes/flutter_zero/RESULTS.md');
  if (resultsFile.existsSync()) {
    violations.addAll(
      validateFlutterZeroProvenanceContent(
        resultsFile.readAsStringSync(),
        resultsFile.path,
      ),
    );
  }

  // 7. Verify analysis options excludes Flutter Zero spike app from canonical standalone analyzer
  final analysisOptionsFile = File('${repoRoot.path}/analysis_options.yaml');
  if (analysisOptionsFile.existsSync()) {
    violations.addAll(
      validateAnalysisOptionsExcludeContent(
        analysisOptionsFile.readAsStringSync(),
        analysisOptionsFile.path,
      ),
    );
  } else {
    violations.add(
      HygieneViolation(
        check: 'Analysis exclusion',
        target: 'analysis_options.yaml',
        details: 'Missing root analysis_options.yaml file.',
      ),
    );
  }

  // 8. Verify the formatter helper's actual authoritative paths.
  violations.addAll(
    validateCanonicalFormatPaths(
      canonical_format.canonicalDartSourcePaths,
      'tool/format.dart',
    ),
  );
}
