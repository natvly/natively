#!/usr/bin/env python3
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path.cwd()


def read(rel: str) -> tuple[Path, str]:
    p = ROOT / rel
    if not p.is_file():
        raise SystemExit(f'Missing expected file: {rel}')
    return p, p.read_text()


def write_if_changed(p: Path, old: str, new: str) -> bool:
    if old == new:
        return False
    p.write_text(new)
    print(f'updated {p.relative_to(ROOT)}')
    return True


def replace_all(s: str, pairs: list[tuple[str, str]]) -> str:
    for old, new in pairs:
        s = s.replace(old, new)
    return s


def sync_service_signatures(s: str) -> str:
    # Interface declarations / static facade declarations.
    s = replace_all(
        s,
        [
            ('Future<void> setData(ClipboardData data);', 'void setData(ClipboardData data);'),
            ('Future<ClipboardData?> getData(String format);', 'ClipboardData? getData(String format);'),
            ('Future<bool> hasStrings();', 'bool hasStrings();'),
            ('static Future<void> setData(ClipboardData data) =>', 'static void setData(ClipboardData data) =>'),
            ('static Future<ClipboardData?> getData(String format) =>', 'static ClipboardData? getData(String format) =>'),
            ('static Future<bool> hasStrings() =>', 'static bool hasStrings() =>'),
        ],
    )

    # Concrete implementations.
    s = re.sub(
        r'Future<void> setData\(ClipboardData data\) async\s*\{',
        'void setData(ClipboardData data) {',
        s,
    )
    s = re.sub(
        r'Future<ClipboardData\?> getData\(String format\) async\s*\{',
        'ClipboardData? getData(String format) {',
        s,
    )
    s = re.sub(
        r'Future<bool> hasStrings\(\) async\s*\{',
        'bool hasStrings() {',
        s,
    )

    # Expression-bodied test/mocks.
    s = re.sub(
        r'Future<ClipboardData\?> getData\(String format\) async\s*=>',
        'ClipboardData? getData(String format) =>',
        s,
    )
    s = re.sub(
        r'Future<bool> hasStrings\(\) async\s*=>',
        'bool hasStrings() =>',
        s,
    )
    s = re.sub(
        r'Future<void> setData\(ClipboardData data\) async\s*=>',
        'void setData(ClipboardData data) =>',
        s,
    )
    s = re.sub(
        r'Future<void> setData\(ClipboardData data\) async\s*\{\s*\}',
        'void setData(ClipboardData data) {}',
        s,
    )
    return s


changed = False

# ---------------------------------------------------------------------------
# Public foundation API + in-memory implementation.
# ---------------------------------------------------------------------------
p, s = read('packages/natively_foundation/lib/src/clipboard.dart')
new = sync_service_signatures(s)
new = new.replace('final data = await getData(Clipboard.kTextPlain);', 'final data = getData(Clipboard.kTextPlain);')
# Be explicit in the API docs about the intentional semantic choice.
marker = '/// Stores the given [data] on the clipboard.\n'
if marker in new and 'This operation is synchronous' not in new:
    new = new.replace(
        marker,
        marker + '  ///\n  /// This operation is synchronous and completes before returning.\n',
        1,
    )
changed |= write_if_changed(p, s, new)

# ---------------------------------------------------------------------------
# Direct FFI service. The ABI is already synchronous; only Dart wrappers change.
# ---------------------------------------------------------------------------
p, s = read('packages/natively_ffi/lib/src/transport/ffi_clipboard_service.dart')
new = sync_service_signatures(s)
new = new.replace('final data = await getData(Clipboard.kTextPlain);', 'final data = getData(Clipboard.kTextPlain);')
changed |= write_if_changed(p, s, new)

# ---------------------------------------------------------------------------
# Foundation tests.
# ---------------------------------------------------------------------------
p, s = read('packages/natively_foundation/test/clipboard_test.dart')
new = sync_service_signatures(s)
new = new.replace('await Clipboard.', 'Clipboard.')
# Clipboard tests no longer need async callbacks once all operations are sync.
new = re.sub(r"(test\([^\n]*, )\(\) async \{", r"\1() {", new)
# Handle multiline test declarations too.
new = new.replace('() async {', '() {')

if "test('Clipboard public API is synchronous'" not in new:
    marker = "  group('TextAlign', () {"
    guard = """  test('Clipboard public API is synchronous', () {\n    final void Function(ClipboardData) setData = Clipboard.setData;\n    final ClipboardData? Function(String) getData = Clipboard.getData;\n    final bool Function() hasStrings = Clipboard.hasStrings;\n\n    expect(setData, isNotNull);\n    expect(getData, isNotNull);\n    expect(hasStrings, isNotNull);\n  });\n\n"""
    if marker not in new:
        raise SystemExit('Could not locate TextAlign group in clipboard_test.dart')
    new = new.replace(marker, guard + marker, 1)
changed |= write_if_changed(p, s, new)

# ---------------------------------------------------------------------------
# FFI clipboard tests.
# ---------------------------------------------------------------------------
p, s = read('packages/natively_ffi/test/clipboard_service_test.dart')
new = sync_service_signatures(s)
# This file is dedicated to the synchronous clipboard service; remove obsolete awaits.
new = re.sub(r'\bawait\s+(?=(?:service|failingService|growingService)\.)', '', new)
new = new.replace('() async {', '() {')
changed |= write_if_changed(p, s, new)

# ---------------------------------------------------------------------------
# Bootstrap test service double.
# ---------------------------------------------------------------------------
p, s = read('packages/natively/test/bootstrap_test.dart')
new = sync_service_signatures(s)
changed |= write_if_changed(p, s, new)

# ---------------------------------------------------------------------------
# Counter acceptance surface.
# ---------------------------------------------------------------------------
p, s = read('example/counter/lib/text_selection_surface.dart')
old_block = """  Future<void> _writeToClipboard() async {\n    await Clipboard.setData(\n      ClipboardData(\n        text: 'Programmatic Hello from Natively (#$_unrelatedCounter) 🚀',\n      ),\n    );\n    await _checkClipboard();\n  }\n\n  Future<void> _checkClipboard() async {\n    final [hasStr bool, data as ClipboardData?] = await Future.wait([\n      Clipboard.hasStrings(),\n      Clipboard.getData(Clipboard.kTextPlain),\n    ]);\n\n    setState(() {\n      _hasStrings = hasStr;\n      _clipboardContent = data?.text ?? '(empty)';\n    });\n  }\n"""
new_block = """  void _writeToClipboard() {\n    Clipboard.setData(\n      ClipboardData(\n        text: 'Programmatic Hello from Natively (#$_unrelatedCounter) 🚀',\n      ),\n    );\n    _checkClipboard();\n  }\n\n  void _checkClipboard() {\n    final hasStrings = Clipboard.hasStrings();\n    final data = Clipboard.getData(Clipboard.kTextPlain);\n\n    setState(() {\n      _hasStrings = hasStrings;\n      _clipboardContent = data?.text ?? '(empty)';\n    });\n  }\n"""
if old_block in s:
    new = s.replace(old_block, new_block, 1)
else:
    # Allow re-running the migration, but fail on an unexpected third shape.
    if new_block not in s:
        raise SystemExit('Unexpected clipboard callback shape in text_selection_surface.dart')
    new = s
changed |= write_if_changed(p, s, new)

# ---------------------------------------------------------------------------
# Architecture docs: explicitly record the intentional Flutter deviation.
# ---------------------------------------------------------------------------
p, s = read('docs/adr/0020-native-text-selection-and-platform-services.md')
new = s
adr_anchor = '2. **Public Static Surface**: `Clipboard` (in `natively_foundation`, exported by `package:natively/natively.dart`) delegates to `Clipboard.instance`.\n'
adr_note = ('   Clipboard operations are intentionally **synchronous**: `setData` returns `void`, '
            '`getData` returns `ClipboardData?`, and `hasStrings` returns `bool`. The iOS/Android APIs '
            'and Natively C ABI complete synchronously, so Natively does not introduce a `Future` boundary. '
            'This is an intentional API deviation from Flutter.\n')
if adr_anchor in new and adr_note not in new:
    new = new.replace(adr_anchor, adr_anchor + adr_note, 1)
changed |= write_if_changed(p, s, new)

p, s = read('docs/SUPPORTED_SURFACE.md')
new = s
surface_anchor = '  - Programmatic API: `Clipboard.setData(ClipboardData(text: ...))`, `Clipboard.getData(Clipboard.kTextPlain)`, `Clipboard.hasStrings()`.\n'
surface_note = ('  - Clipboard operations are synchronous by design (`void`, `ClipboardData?`, and `bool` respectively); '
                'this intentionally differs from Flutter\'s Future-based clipboard facade because Natively uses synchronous direct FFI to synchronous platform clipboard APIs.\n')
if surface_anchor in new and surface_note not in new:
    new = new.replace(surface_anchor, surface_anchor + surface_note, 1)
changed |= write_if_changed(p, s, new)

# ---------------------------------------------------------------------------
# Sanity scan: no Future-based clipboard service signatures should remain in
# production Dart code or the touched test doubles.
# ---------------------------------------------------------------------------
scan_files = [
    'packages/natively_foundation/lib/src/clipboard.dart',
    'packages/natively_ffi/lib/src/transport/ffi_clipboard_service.dart',
    'packages/natively_foundation/test/clipboard_test.dart',
    'packages/natively_ffi/test/clipboard_service_test.dart',
    'packages/natively/test/bootstrap_test.dart',
    'example/counter/lib/text_selection_surface.dart',
]
for rel in scan_files:
    text = (ROOT / rel).read_text()
    bad = [
        'Future<void> setData(ClipboardData data)',
        'Future<ClipboardData?> getData(String format)',
        'Future<bool> hasStrings()',
        'await Clipboard.setData',
        'await Clipboard.getData',
        'await Clipboard.hasStrings',
    ]
    hits = [item for item in bad if item in text]
    if hits:
        raise SystemExit(f'{rel}: stale async clipboard API remains: {hits}')

if changed:
    print('\nClipboard API converted to synchronous semantics.')
else:
    print('\nNo changes were needed; synchronous clipboard migration already appears applied.')

print('Next run:')
print('  dart format packages/natively_foundation/lib/src/clipboard.dart ')
print('    packages/natively_foundation/test/clipboard_test.dart ')
print('    packages/natively_ffi/lib/src/transport/ffi_clipboard_service.dart ')
print('    packages/natively_ffi/test/clipboard_service_test.dart ')
print('    packages/natively/test/bootstrap_test.dart ')
print('    example/counter/lib/text_selection_surface.dart')
print('  dart analyze --fatal-infos')
print('  dart test packages/natively_foundation')
print('  dart test packages/natively_ffi')
print('  dart test packages/natively')
print('  dart test .')
