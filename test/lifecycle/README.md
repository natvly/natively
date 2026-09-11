# Lifecycle Tests (`test/lifecycle/`)

Validates Element and State lifecycle state machines without native platform hosts.

## Target Areas
- `Widget -> Element -> State -> initState -> didUpdateWidget -> dispose`
- Dirty-element marking and frame scheduling
- Compatible versus incompatible widget replacement
- Key preservation across tree movements
