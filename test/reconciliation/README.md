# Reconciliation Tests (`test/reconciliation/`)

Validates declarative tree diffing and update propagation.

## Target Areas
- Element reuse when widget runtimeType and key match
- State survival through compatible updates
- Clean unmounting and disposal for replaced widgets
- Sibling key reordering
- Dirty tree pruning
