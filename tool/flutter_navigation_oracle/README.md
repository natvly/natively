# Public Navigator subset oracle

Run using Flutter 3.47.2 / Dart 3.13.2, framework revision
`d3b14c876900e553bc736ca19295fc09e3853e8e`:

```sh
cd tool/flutter_navigation_oracle
/path/to/pinned/flutter/bin/flutter test
```

The two tests independently check explicit initial routes, nearest/root/missing
scope lookup, metadata, settled route queries, and typed push/pop results using
Flutter's public widgets. Natively's corresponding assertions live in
`packages/natively/test/bootstrap_test.dart` (the `public Navigator` tests).

The comparison deliberately uses settled routes. Natively keeps incoming routes
out of committed queries until native settlement, unlike Flutter's immediate
logical push. Missing scope throws Natively StateError rather than FlutterError.
NativePageRoute does not claim Flutter PageRouteBuilder animation/overlay APIs.
See `docs/tasks/phase_14_api_audit.md` for the full inventory and exclusions.
