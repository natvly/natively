# Application API learning coverage

The [usage inventory](http://localhost:4178/contracts/api-usage/) covers the current
working tree. `scripts/api-usage.mjs` checks every name exported from
`package:natively/natively.dart` against the application barrel and the generated
declaration inventory. Each family records its corresponding sections of
`docs/SUPPORTED_SURFACE.md`. The ledger determines whether a feature is supported,
experimental, deprecated, or unavailable and which platforms and hosts apply.

| Inventory | Entries | What the site provides |
| --- | ---: | --- |
| Application export names | 259 | 180 recipe or edit routes, 57 behavior and options routes, 18 integration or framework routes, and 4 legacy entries. |
| Members and constructors | 2,079 | Option pages with the current declaration, behavior notes and a link to the appropriate guide. Includes inherited and framework members, and the 101 options with a direct recipe or option-table search result. |
| Arguments and record fields | 2,108 | Search by exact name, such as `ListView.builder.findChildIndexCallback` or `TextField.new.onSubmitted`. Includes named callback inputs and testing arguments. |
| Public testing declarations | 22 | The five roots and seventeen members of `package:natively/testing.dart`, in the testing and integration section. |
| Named icons | 18,349 | 8,825 Material constants and 9,524 SF Symbols names. Search the full name and read the iOS introduction version where applicable. |

The build reads its current Dart declarations, checks that option rows have
behavior notes, and checks internal links and fragments. The existing Dartdoc
site and its 1,854 search entries are retained. The separate usage results go to
the relevant example, option, callback, or audience-specific walkthrough.

## Practical walkthroughs

| Area | What a reader tries |
| --- | --- |
| Native tabs | Standalone detached Search with a fallback and shared playback action, paired browse-first Search, retained detail history and Back, iPad Edit/Reset, Android appearance, and badge, prominence and older-accessory edits. |
| Lazy scrolling | End-anchored message history, an append while reading older messages, and a flagged variable-height row that follows its key through a reorder. The sample supplies a finite child delegate to `ListView.custom`. |
| Decoration and hosted images | Stretch the middle of a managed PNG, display encoded bytes or a local file as a decoration, and put a bundled raster inside a labeled native action with an error fallback. |
| Editors and selection | Restore a draft and select a range without counting it as a user edit, use native IME and secure-field checks, and select styled read-only text. |
| Native actions | Share state between grouped iOS toolbar items and a body action with independent platform appearance. Choose an older SF Symbol for the same command on older iOS. |
| Extensions and testing | Observe committed routes through a `RouterDriver`, run the existing fake-driver fixture, replace and reset the clipboard backend, and inject deterministic measurement and ingress configuration into a bootstrap fixture. |
| Release | Configure Android or iOS signing and verify the artifact. Match Android App Links and iOS Universal Links to the distributed app identity, then check cold and warm links and Back. |

Feature limitations remain visible in the guides. For example, an application
cannot use `Image.file` or `Image.memory` for a standalone image, while file and
memory providers can paint a decoration. The grouped UIKit toolbar example
requires iOS 26 or later, and paired browse-first requires its native Search
host support. Generic `Button` remains a legacy export and is planned for removal.

## Evidence boundaries

The 35 Dart files under `examples/` passed format and analysis checks with
Dart 3.13.2. The clipboard sample, four configured-button bootstrap tests and
three mounted-routing tests passed headlessly. The full site build checked the
application barrel and both generated libraries. Browser checks covered exact
search, option links, a 390-pixel layout, and the rendered and downloaded
sources for all eight new examples.

On an Android API 37 emulator, driven checks confirmed end-follow and
preserved reading position, keyed row state after reorder, selection
replacement and the edit count, paired Search fallback filtering, standalone
Search fallback with draft retention, branch history and Back, shared Save
state, and the hosted-image action. Visual inspection confirmed the nine-slice,
memory, and file decoration output. An iPhone 17e simulator on iOS 27.0
rendered the examples' opening screens, including the grouped toolbar, detached
Search launcher and accessory. That iOS evidence is limited to startup.

The remaining device checks include iOS Search dismissal and accessory use,
iPad customization persistence, older-host behavior, IME and secure-input
matrices, and spoken accessibility. Production association requires a signed
build installed on a device and a publicly controlled domain.

During maintenance, check the application export, the ledger, and the owning
Dart declaration together. Update the usage route whenever a recipe, option or
platform limit changes. Keep contributor specifications and framework decisions
in the repository's existing specification tree.
