# Unit Tests (`test/unit/`)

Unit tests target small, isolated, deterministic framework components.

## Target Areas
- Scalar geometry utilities (`Size`, `Offset`, `Rect`)
- Key comparison and identity
- Wire encoding/decoding helpers
- State diffing units

## Requirements
- Must execute in <10ms per test
- Zero native host dependencies
- Zero network or file I/O dependencies
