# Flutter Flex Oracle Generator

Tool for generating and validating Natively Flex conformance fixtures against the authoritative Flutter oracle baseline.

## Baseline Specification

Per `docs/COMPATIBILITY_BASELINE.md`, the Natively Flutter behavioural reference is pinned to:
- **Flutter:** `3.47.2`
- **Dart:** `3.13.2`

## Usage

The generator requires a Flutter 3.47.2 binary to execute tests in an isolated, disposable Flutter project:

```bash
dart run tool/evidence/oracle.dart flex --flutter /path/to/flutter_3_47_2/bin/flutter /tmp/natively-oracle-output
```

## SDK verification

The generator checks the actual SDK version before running. Pass a verified matching SDK; local installation versions may change. Output must be a new directory. Review candidates before replacing repository fixtures.
