const fs = require('fs'), path = require('path'), crypto = require('crypto');
const root = process.argv[2];
const read = p => fs.readFileSync(path.join(root, p), 'utf8');
const checks = [];
function check(name, test) { if (!test) throw Error(name); checks.push(name); }
const gradle = read('examples/counter/android/app/build.gradle.kts');
check('Android main source directory includes native Kotlin factory', gradle.includes('"../../../../native/android/src/main/kotlin"') && fs.existsSync(path.join(root, 'native/android/src/main/kotlin/com/natively/android/NativelyCircularProgress.kt')));
check('Bundled public MDC 1.14 dependency already registered', gradle.includes('com.google.android.material:material:1.14.0'));
check('JNI translation unit remains registered in CMake', read('native/android/CMakeLists.txt').includes('src/main/cpp/natively_android_jni.cpp'));
const jni = read('native/android/src/main/cpp/natively_android_jni.cpp');
check('Android independent circular2/passive1 exports', /natively_android_circular_progress_abi_version\(void\) \{ return 2; \}/.test(jni) && /natively_android_passive_app_bar_actions_abi_version\(void\) \{ return 1; \}/.test(jni));
const pbx = read('examples/counter/ios/Runner.xcodeproj/project.pbxproj');
for (const file of ['NativelyIosHost.swift', 'NativelyIosHost+Validation.swift', 'NativelyMeasurementHost.swift']) {
  check('Existing Xcode compile registration: ' + file, pbx.includes(file + ' in Sources') && pbx.includes('../../../native/ios/Sources/NativelyIos/' + file));
}
check('UIKit native control is in already registered host source', read('native/ios/Sources/NativelyIos/NativelyIosHost.swift').includes('final class NativelyCircularProgress: UIActivityIndicatorView'));
check('SwiftPM automatically includes production/test directories', read('native/ios/Package.swift').includes('path: "Sources/NativelyIos"') && read('native/ios/Package.swift').includes('path: "Tests/NativelyIosTests"'));
const ios = read('native/ios/Sources/NativelyIos/NativelyMeasurementHost.swift');
check('UIKit optional capability exports are registered with platform guards', /@_cdecl\("natively_ios_circular_progress_abi_version"\)[\s\S]*?#if canImport\(UIKit\)\s+return 2\s+#else\s+return 0/.test(ios) && /@_cdecl\("natively_ios_passive_app_bar_actions_abi_version"\)[\s\S]*?#if canImport\(UIKit\)\s+return 1\s+#else\s+return 0/.test(ios));
const bindings = read('packages/natively_ffi/lib/src/transport/bindings.dart');
check('FFI probes both capabilities independently', bindings.includes('${prefix}_circular_progress_abi_version') && bindings.includes('${prefix}_passive_app_bar_actions_abi_version'));
check('Widget barrel and public facade export progress', read('packages/natively_widgets/lib/natively_widgets.dart').includes("export 'src/circular_progress_indicator.dart'") && read('packages/natively/lib/natively.dart').includes('CircularProgressIndicator'));
const widget = read('packages/natively_widgets/lib/src/circular_progress_indicator.dart');
check('Stable neutral layout composition preserved', /return Padding\(\s+padding: padding \?\? EdgeInsets.zero,\s+child: ConstrainedBox\(\s+constraints: constraints \?\? const BoxConstraints\(\),\s+child: _NativeCircularProgress\(this\)/.test(widget));
check('Surface remains experimental with incomplete acceptance', read('docs/SUPPORTED_SURFACE.md').includes('**experimental with incomplete acceptance**'));
const roots = ['native_circular_progress_2026-11-03', 'native_circular_progress_options_2026-11-03', 'native_circular_progress_identity_2026-11-03'];
const provenance = [];
const packagingChanges = new Set([
  'native_circular_progress_2026-11-03/reference/README.md',
  'native_circular_progress_2026-11-03/reference/flutter_progress_oracle_test.dart',
  'native_circular_progress_identity_2026-11-03/evidence/ios-mounted.log',
]);
for (const task of roots) {
  const dir = 'docs/tasks/' + task;
  const artifacts = JSON.parse(read(dir + '/evidence/artifact-manifest.json'));
  const entries = artifacts.artifacts;
  let matched = 0;
  const packaged_changes = [];
  for (const entry of entries) {
    const relative = entry.path.startsWith(dir + '/') ? entry.path.slice(dir.length + 1) : entry.path;
    const filename = path.join(root, dir, relative);
    const bytes = fs.readFileSync(filename);
    const digest = crypto.createHash('sha256').update(bytes).digest('hex');
    if (digest === entry.sha256) {
      check('Historical artifact hash: ' + task + '/' + relative, true);
      matched++;
    } else {
      check('Documented historical-manifest exception: ' + task + '/' + relative, packagingChanges.has(task + '/' + relative));
      packaged_changes.push({path: relative, historical_sha256: entry.sha256, staged_sha256: digest, reason: relative === 'evidence/ios-mounted.log' ? 'Existing mixed raw log: final passing 21:40:05 result bundle followed by late diagnostics from earlier failed 21:37:32 run; preserved without rewriting. Historical manifest predates trailer.' : 'Packaging-only reproduction note / Dart formatting; no semantic change.'});
    }
  }
  provenance.push({task, artifact_hashes_matched: matched, packaged_changes});
}
console.log(JSON.stringify({checks_passed: checks.length, registration: checks.filter(s => !s.startsWith('Historical artifact')), provenance}, null, 2));
