# Invariant & Property Tests (`test/invariants/`)

Property-based tests ensuring core mathematical and architectural invariants always hold across random/exhaustive inputs.

## Key Invariants
- `LAYOUT-001`: For any valid `BoxConstraints c` and child `n`, `c.minWidth <= n.width <= c.maxWidth` and `c.minHeight <= n.height <= c.maxHeight`.
- `RECON-001`: Compatible widget updates must never discard mounted `State`.
- `NODE-001`: Native view flattening must preserve observable semantic bounds.
