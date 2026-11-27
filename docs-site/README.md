# Natively developer documentation website

The site helps app developers create a project, build screens, and look up
application APIs. Its guides and reference pages are written for the website.
The repository's specifications and architecture decisions remain under
`docs/` for contributors.

## Build and preview

Use Node.js 22 or newer, npm, and the repository's pinned stable Dart 3.13.2.
From the repository root, run:

```sh
dart pub get
npm --prefix docs-site ci
npm --prefix docs-site run build
npm --prefix docs-site run check
npm --prefix docs-site run dev
```

Open [the local preview](http://localhost:4178/). Set `PORT` on the preview
command if that port is occupied. Set `DART` to the exact Dart executable on
the build command if your PATH uses a different SDK. The generated static
site lives in `docs-site/build/site/`. Rerun the build after editing source
or docs, then refresh the preview. The previous site remains available
while the new build runs.

For a quick preview without Dart, run `npm --prefix docs-site run build:guides`.
This builds the guide and topic pages. The full build adds the API entries.

## Maintain the content

- Check [developer documentation coverage](COVERAGE.md) before planning new
  guides. It records which API families have runnable material and which still
  need a recipe or platform verification.
- Edit `pages/` for guide text and `pages/reference/` for app reference topics.
  Use `scripts/pages.mjs` for titles, URLs, and links that need to keep working
  after a heading or page moves.
- Keep the homepage and Getting Started CLI commands in the shared `quickStart`
  block in `scripts/pages.mjs`.
- Refresh `assets/getting-started/counter-ios.webp` from the running
  `examples/first_app.dart` app if its opening screen changes. Keep the capture's
  platform caption and alternative text in `pages/start.md` in sync.
- Keep complete runnable Dart examples in `examples/`. The build embeds the
  same source and provides a download. Run
  `dart analyze --fatal-infos docs-site/examples` with the pinned Dart version.
- The widget layout guide uses cropped Simulator captures in `assets/layout-guide/`.
  To refresh one, copy `layout_capture.dart`, `layout_steps.dart`, `contact_row.dart`,
  and `task_list.dart` into a generated app's `lib/` directory. Build with
  `--target lib/layout_capture.dart --dart-define=NATIVELY_LAYOUT_CASE=<case>`
  or write the case name to `tmp/natively-layout-case` in the installed app's
  Simulator data container and relaunch it. Cases are named in `layout_capture.dart`
  and match the image filenames. Crop to the rendered example and update the
  caption and dimensions in `scripts/layout-guide.mjs` if the result changes.
- The full build runs `dart doc --validate-links` and serves its output at
  `/api/reference/`. The usage index also reads the generated declaration list
  to check coverage and link arguments, callbacks and members to guide context.
  Edit the app guide mapping in `scripts/api-usage.mjs`, the option notes in
  `scripts/api-members.mjs` and the public reference topics in `pages/reference/`.
  Icon names load only when a reader searches for `Icons.` or `SFSymbols.`.
- Run `npm --prefix docs-site run check` to verify the rendered links, heading
  targets, and search results. Check feature-specific claims against the owning
  specification and the application's SDK before updating the public guidance.
