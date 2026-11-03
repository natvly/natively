# Bootstrap regression fixtures

`fixtures/async_document_results.dart` belongs to the `natively` composition-root
tests. It supplies application-owned async requests and a keyed StatefulWidget;
the framework still owns reconciliation, State retention/disposal and publication.
The fixture imports only `dart:async` and `package:natively/natively.dart`.

The two platform cases named `query builder async fixture…` in
`bootstrap_test.dart` cover loading, populated, empty and error composition;
out-of-order success/error and post-disposal completion protection; unchanged-query
request deduplication; hidden completion and latest-query delivery on reopening;
retained State/root identity; retention policy changes; controller replacement;
and session cleanup. Their existing native-event and STAGED/PUBLISHED
acknowledgement sequence stays in the bootstrap test. The neighboring publication
and lifecycle tests retain their callback and acknowledgement-order assertions.

This is package regression coverage, not proof that the executable Counter
example remains equivalent. `examples/counter/lib/search_query_retention_acceptance.dart`
remains a separate runnable application. Its Android
`SearchQueryRetentionAcceptanceTest` and the iOS Control tests
`testSearchQueryRetentionComposition` / `testSearchQueryRetainedOwnerRemoval`
exercise application-level acceptance, including actual native result taps. Keep
that coverage separate; passing bootstrap tests does not replace running it.
