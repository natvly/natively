# Hosted framework release

The initial target is macOS with stable Dart 3.12 or newer in the Dart 3
series. Android and iOS use the managed runtime pinned by the CLI. The
distribution target is https://github.com/natvly/natively/releases.

## Rehearsal

Run from the workspace root with dependencies resolved. The test uses a
disposable Pub cache and loopback server. No public upload is performed.

```sh
dart tool/distribution/verify.dart --publish-check --build
```

The test installs the archive, repeats installation, rejects a bad checksum,
changes generations, creates two projects and resolves hosted dependencies.
It checks lockfile reuse offline and rejects an incompatible framework.
It builds the first app for Android debug and iOS Simulator. Local registry
ports produce percent-escaped cache names that the managed kernel compiler
double-decodes. The test uses a simple cache alias for those builds after
iOS configuration. Run the real pub.dev build separately before declaring
the public installation verified.

## Prepare a candidate

Use a reviewed revision. The staging tools include local working-tree changes
and untracked source files. Keep the output outside the checkout.

```sh
out=$(mktemp -d)
dart tool/distribution/stage.dart "$out/packages" > "$out/order"
bash tool/distribution/archive.sh "$out/release"
```

Review package contents and notices, the staged SDK, installer, checksum and
source revision together. Publish in the order listed in `order`. Allow each
version to resolve on pub.dev before publishing dependants. The ten hosted workspace
manifests must match the public repository metadata. Publish the three files `install.dart`,
`natively-sdk.tar.gz` and `natively-sdk.tar.gz.sha256` together on the
corresponding stable GitHub release. Do not upload the staging tree.

## After publication

Download and inspect the release's install.dart. Run `dart install.dart`
and add `$HOME/.natively/sdk/current/bin` to PATH. Check `natively --version`,
`natively doctor`, `natively create hello`, then run `natively pub get`,
`natively build apk --debug` and `natively build ios --simulator --debug`
in hello. Subsequent `natively upgrade` updates the shared SDK. Existing
projects retain their package pins. Align the app's natively and
natively_widgets versions with the installed release and run
`natively pub get` before building. Older vendored projects still use
their own hosts and require a separate migration.
