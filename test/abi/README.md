# ABI Tests (`test/abi/`)

Direct tests of the stable C ABI wire protocol and memory ownership contracts.

## Target Areas
- `natively_abi_version()` negotiation
- Binary mutation serialization and unpacking
- String encoding and ownership lifetime
- Unknown opcode and malformed payload rejection
- Error code handling
