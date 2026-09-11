# Mutation & Diff Tests (`test/mutation/`)

Validates canonical `MutationBatch` generation between previous and next native logical states.

## Target Areas
- `CREATE_NODE`, `DELETE_NODE`, `INSERT_CHILD`, `MOVE_CHILD`, `REMOVE_CHILD`
- `SET_FRAME`, `SET_PROPERTY`, `REGISTER_EVENT`, `UNREGISTER_EVENT`
- Single mutation pipeline compliance (ADR-0003)
- In-memory fake host execution
