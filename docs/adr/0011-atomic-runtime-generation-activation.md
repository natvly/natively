# ADR-0011: Atomic runtime generation activation

**Status: Accepted — explicitly approved by maintainer on 2026-09-13**

ADR-0009 requires atomic runtime repair. Two directory renames can restore a
previous runtime after an ordinary failure, but are not an atomic exchange and
can expose a missing path between renames.

## Proposed decision

Keep each complete runtime in a private generation directory under the same cache
filesystem. The public `<runtime-id>` entry is a relative symbolic link. Provision
and verify a new generation completely, create an independent temporary link,
then rename that link over the existing active link in a single filesystem
operation. Failed activation leaves the previous link and generation untouched.
Provisioning uses an interprocess cache lock and an in-process queue.

Keep superseded generations until explicit prune, so a running process retains
its resolved SDK directory. Return resolved generation paths to commands. Prune
protects the active generation and ignores staging/lock entries. Never follow
arbitrary external symlinks for deletion.

Legacy real-directory installations require explicit migration: after verifying
a replacement, move the legacy directory to a preserved backup and install the
link; restore that backup if activation fails. This one-time migration is
rollback-safe, not crash-atomic. On next invocation, recover a retained backup
if the active path is absent. No existing runtime is deleted before replacement
verification.

The new installation/repair path is atomic; the documented legacy migration
limitation is explicit. This changes cache representation only, not runtime
versions, compiler ownership, or the public command contract.

### Tooling correction generations

[ADR-0039](0039-wireless-debugger-runtime-correction.md) adds the approved tooling
patch digest to runtime identity. Patch application and tool-snapshot rebuilding
occur only in staging, before the existing verification and activation steps.
Previous generations remain preserved under the same retention rules.
