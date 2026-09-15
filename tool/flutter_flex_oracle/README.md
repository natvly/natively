# Flutter Flex Oracle Generator

Tool for generating and validating Natively Flex conformance fixtures against the authoritative Flutter oracle baseline.

## Baseline Specification

Per `docs/COMPATIBILITY_BASELINE.md`, the Natively Flutter behavioural reference is pinned to:
- **Flutter:** `3.47.2`
- **Dart:** `3.13.2`

## Usage

The generator requires a Flutter 3.47.2 binary to execute tests in an isolated, disposable Flutter project:

```bash
python3 tool/flutter_flex_oracle/generate.py --flutter /path/to/flutter_3_47_2/bin/flutter
```

## Local Environment Note

The host environment currently has Flutter 3.44.8 / Dart 3.12.2 installed (`/Users/binemmanuel/development/flutter/bin/flutter`).
Attempting to run `generate.py` with this local Flutter binary will intentionally fail with:
```text
Wrong oracle SDK: {'frameworkVersion': '3.44.8', 'dartSdkVersion': '3.12.2 ...'}
```
because `generate.py` strictly enforces the pinned baseline (Flutter 3.47.2 / Dart 3.13.2) to prevent version drift.

When updating or regenerating fixtures, point `--flutter` to a verified Flutter 3.47.2 installation or CI environment.
