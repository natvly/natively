# Natively for Visual Studio Code

Launch a Natively app on iOS or Android, debug Dart, and edit Natively widget
trees. Launching requires the Natively CLI from this checkout. Use a Dart
language extension such as
[Dart Code](https://marketplace.visualstudio.com/items?itemName=Dart-Code.dart-code)
for Dart language support. **Dart & Natively** registers its own debugger and
launch generator.

## Install

Install the supplied VSIX in VS Code. In Extensions, open the menu and choose
**Install from VSIX…**, or run:

```sh
code --install-extension /path/to/natively-0.1.10.vsix
```

Install the Natively CLI if you have not already done so. The extension looks
for the executable on PATH and in the Dart pub cache. If your CLI lives
elsewhere, set **Natively: Executable Path** to its absolute path.

## Debug

1. Open the Natively app folder. In a repository with multiple apps, open a
   Dart file in the app you want to run.
2. Boot an existing simulator or emulator, or connect a device.
3. Click the device name or **Select Device** in the bottom status bar. Choose
   the target you want to run on.
4. Open a Dart file in the Natively app and press **F5**.

F5 reuses the Dart extension's selected device when its device service is
active and the target is connected and supports the launch mode. An explicit
`deviceId` overrides that selection. If the service is inactive, or its
selection is unavailable or incompatible, F5 offers connected devices for
that launch. Dart extensions may omit the device service in an app-only
workspace they recognize as Dart rather than Flutter.

When Dart-Code or DartNative provides both the device picker and its selection
command, its status item owns the selection. Otherwise Natively shows its own
status item for the app selected by the default launch. Opening a vendored
SDK source file in that app keeps the status bar on the app's device.
If an earlier extension version saved conflicting app and SDK picks, choose
the device once to clear the conflict. **Natively: Select Device** opens the
same picker from the Command Palette.

Natively resolves its pinned SDK automatically and runs the actual
`natively run` command, including asset and link preparation. Use your app's
existing dependencies. The first launch may download the managed toolchain.

In **Run and Debug**, choose **create a launch.json file**, then **Dart & Natively**.
VS Code creates `.vscode/launch.json` with debug, profile, and release
configurations named after the app folder. Select a Natively configuration in
the **Run and Debug** dropdown and press **F5**. In a Natively Dart editor with
no Natively configuration selected, **F5** uses the active app and offers any
matching Natively profiles.

The default entry point is `lib/main.dart`. Add `program` for a different
entry point or `deviceId` to pin a device. The generated configurations for an
app folder look like this:

```json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "my_app",
      "request": "launch",
      "type": "natively"
    },
    {
      "name": "my_app (profile mode)",
      "request": "launch",
      "type": "natively",
      "nativelyMode": "profile"
    },
    {
      "name": "my_app (release mode)",
      "request": "launch",
      "type": "natively",
      "nativelyMode": "release"
    }
  ]
}
```

From a repository workspace, open a Dart file in the nested app to generate
profiles for that app. With no app open, the generator looks for Natively apps
with a `lib/main.dart` entry point. It adds the app's relative directory (for
example, `"cwd": "examples/my_app"`) to each nested configuration.

Use debug mode on iOS simulators. For profile or release mode, choose an Android
target or a physical iOS device. The managed runner can launch all three modes
on supported Android emulators. Measure performance on a physical device.

In debug mode, use **Save** on a Dart file in the app or a resolved local
package to hot reload, even if autosave already wrote the file. The lightning
button in the debug toolbar saves dirty files and then reloads the app.
The toolbar icon comes from Dart-Code under its [MIT license](https://github.com/Dart-Code/Dart-Code/blob/d89a416/LICENSE),
which is bundled with the extension.
**Natively: Hot Reload On Save**
defaults to `manual`. Use `all` to include automatic saves or `never` to
disable reload on save. Existing explicit `true` and `false` settings keep
their `all` and `never` behavior. The Command Palette offers
**Natively: Hot Reload** and **Natively: Hot Restart**. Use the debugger's regular
Stop button to end a launch. Native source changes require a new launch.

For an existing Android app scaffolded before this extension, see
**Android launch breakpoints** in the Natively checkout's `docs/CLI.md`.
That migration lets the first engine honor a breakpoint at the first
statement of `main()`.

## Edit widget trees

Open Quick Fix with **⌘.** on macOS or **Ctrl+.** elsewhere. Put the cursor on a
widget constructor or select the constructor expression.

- **Move widget up / down** swaps adjacent constructors in a Natively
  `children` list. Use **⌥⌘↑ / ⌥⌘↓** on macOS or **Ctrl+Alt+↑ /
  Ctrl+Alt+↓** elsewhere.
- **Wrap with widget...** picks from the named wrappers available at the
  selection. Center, Container, Padding, SizedBox, Row and Column use the
  project's exported constructors. Expanded and Flexible require a direct
  child of a Flex, Row or Column. Container is omitted in a const context.
- **Extract Widget** creates a StatelessWidget class in the same file. It turns
  captured local values into typed constructor arguments. A key on the selected
  constructor moves to the new outer widget so the sibling slot retains the key.
  Nested keys remain on their widgets. Wrapping and extracting change the
  element tree, so use a fresh launch to evaluate any affected stateful subtree.
- **Remove widget** deletes a direct list item or promotes a wrapper's child
  or children. A single promoted constructor can take the removed wrapper's
  key if it has no key of its own.
- **Swap with Parent / Child** exchanges unkeyed single-child wrappers where
  their const semantics agree.
- **Convert to StatefulWidget** moves the build method of a concrete,
  nongeneric Natively StatelessWidget into a paired State class.

Dart Code continues to provide language actions such as Extract Method, Extract
Local Variable and Add a Name to the Constructor.

The actions validate the result with Dart analysis before editing the document.
The first action loads the helper's pinned analyzer packages into the Dart pub
cache. Run `natively pub get` so the helper can resolve the app. The first
version declines ambiguous sibling comments, collection-control entries,
part files for wrap/extract, parent-data roots for wrap/extract, inline multiline
strings for wrap/extract, and captures that would change the meaning of an
instance reference or a mutable closure. Select the child within a parent-data
widget to edit its contents.

Type **nstless** in a blank Dart file inside a Natively app to insert a
StatelessWidget and its Natively import. **Natively: Insert StatelessWidget**
also inserts the template in a file with an existing unprefixed Natively import.
Other snippets include **nimport**, **nmain**, **nstateful**, **nbutton** and
**ncolumn**.

## Package locally

From this directory, run:

```sh
npx --yes @vscode/vsce@4.1.1 package --no-dependencies --allow-missing-repository --skip-license
```

This builds a VSIX for local installation.
