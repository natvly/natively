# ADR-0044 amendment · AppBar Search entry replacement

Accepted on 27 November 2026 by the coordinating reviewer under the owner's
delegated authority. This updates the entry identity contract in
[ADR-0044](0044-adaptive-native-appbar-search.md).

An unequal AppBarSearch entry replaces the Search child of the existing
AppBar during ordinary reconciliation, including debugger hot reload. The
same entry retains its native owner. Placement, styles, results
configuration, callbacks and controller updates keep their existing
retained semantics when the entry is unchanged.

The surrounding AppBar, route, branch and application State keep their
compatible identity. The app retains ownership of its controller. A
controller reused by the replacement stays attached and keeps its query
and valid selection. The retired editor's composition ends with that editor.
The replacement begins closed with its own native editor and results
lifetime, including when the old editor was opening, visible or dismissing.
Results from the retired owner follow removal semantics even when
retainResultsOnClose was enabled. Native event and release authority remains
scoped to the owner that issued it. The replacement reports its own actual
activity changes and the reused controller reports inactive at attachment.

This uses the existing search node, association and result teardown
contracts. The native batch guards still reject a different entry on an
existing node. Version 1 supports explicit entries on newly created nodes;
older hosts keep the existing adaptive fallback and capability diagnostic.
UIKit search tabs continue to use their fixed native tab entry owner.

The hidden-only proposal in ADR-0044 remains historical. On UIKit, logical
attachment can precede completion of the outgoing editor's native dismissal.
Opening remains a one-shot request under the existing native presenter
admission. A fresh explicit request after dismissal can open the replacement.
UIKit and Android continue to own search transitions, focus and the IME.
