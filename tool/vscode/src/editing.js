const vscode = require('vscode');
const { findApp } = require('./project');
const { registerRefactorWorkers } = require('./refactor-worker');

const importLine = "import 'package:natively/natively.dart';";
const referenceWrappers = ['Center', 'Container', 'Padding', 'Column', 'Row'];
const actions = [
  ['natively.extractWidget', 'Extract Widget', 'extract'],
  ['natively.wrapWidget', 'Wrap with widget...', 'wrap'],
  ['natively.moveWidgetDown', 'Move widget down', 'moveDown'],
  ['natively.moveWidgetUp', 'Move widget up', 'moveUp'],
  ['natively.removeWidget', 'Remove widget', 'remove'],
  ['natively.swapWidgetWithParent', 'Swap with Parent', 'swapParent'],
  ['natively.swapWidgetWithChild', 'Swap with Child', 'swapChild'],
  ['natively.convertToStatefulWidget', 'Convert to StatefulWidget', 'stateful'],
];

function widgetSnippet(includeImport) {
  return new vscode.SnippetString([
    ...(includeImport ? [importLine, ''] : []),
    'class ${1:ExampleWidget} extends StatelessWidget {',
    '  const ${1:ExampleWidget}({super.key});',
    '',
    '  @override',
    '  Widget build(BuildContext context) {',
    '    return ${2:const SizedBox()};',
    '  }',
    '}',
    '$0',
  ].join('\n'));
}

function registerEditing(context, output) {
  const selector = { language: 'dart', scheme: 'file' };
  const refactorKind = vscode.CodeActionKind.Refactor.append('natively');
  const extractKind = vscode.CodeActionKind.RefactorExtract.append('natively');
  const rootFor = (document) => {
    const folder = vscode.workspace.getWorkspaceFolder(document.uri);
    return folder && findApp(document.uri.fsPath, folder.uri.fsPath);
  };

  const workers = registerRefactorWorkers(context, output);

  function widgetRequest(document, range, root, operation) {
    return {
      operation, root,
      file: document.uri.fsPath,
      text: document.getText(),
      start: document.offsetAt(range.start),
      end: document.offsetAt(range.end),
    };
  }

  function availableWrappers(result) {
    const names = (result.actions || []).filter((action) => action.startsWith('wrap:'))
      .map((action) => action.slice('wrap:'.length));
    return [
      ...referenceWrappers.filter((name) => names.includes(name)),
      ...names.filter((name) => !referenceWrappers.includes(name)),
    ];
  }

  async function refactor(operation, suppliedRange, wrapper, shownWrappers) {
    const editor = vscode.window.activeTextEditor;
    if (editor?.document.languageId !== 'dart') return;
    const document = editor.document;
    const root = await rootFor(document);
    if (!root) throw new Error('Open a Dart file in a Natively app.');
    const range = suppliedRange || editor.selection;
    const version = document.version;
    const request = widgetRequest(document, range, root, operation);

    const worker = await workers.get(root, document.uri);
    if (operation === 'wrap') {
      const names = wrapper ? [wrapper] : shownWrappers ??
        availableWrappers(await worker.request({ ...request, operation: 'available' }));
      if (!names.length) throw new Error('No Natively wrapper fits this widget context.');
      request.name = wrapper ?? await vscode.window.showQuickPick(names, {
        placeHolder: 'Select a widget to wrap the selection',
      });
      if (!request.name) return;
    }
    if (operation === 'extract') {
      request.name = await vscode.window.showInputBox({
        value: '_ExtractedWidget',
        prompt: 'Name the extracted StatelessWidget',
        validateInput: (value) => /^_?[A-Z][A-Za-z0-9]*$/.test(value) ? undefined : 'Use an UpperCamelCase widget name.',
      });
      if (!request.name) return;
    }

    const result = await vscode.window.withProgress({
      location: vscode.ProgressLocation.Window,
      title: 'Preparing Natively widget edit',
    }, () => worker.request(request));
    if (result.error) throw new Error(result.error);
    if (document.version !== version) throw new Error('The file changed during analysis. Run the action again.');
    const applied = await editor.edit((edit) => {
      for (const change of result.edits) {
        edit.replace(new vscode.Range(document.positionAt(change.start), document.positionAt(change.end)), change.text);
      }
    });
    if (!applied) throw new Error('VS Code could not apply the widget edit.');
    if (result.cursor !== null) {
      const position = document.positionAt(result.cursor);
      editor.selection = new vscode.Selection(position, position);
      editor.revealRange(new vscode.Range(position, position));
    }
  }

  function report(error) {
    void vscode.window.showErrorMessage(`Natively: ${error.message}`);
  }

  async function updateContext() {
    const document = vscode.window.activeTextEditor?.document;
    const root = document?.uri.scheme === 'file' && await rootFor(document);
    if (document === vscode.window.activeTextEditor?.document) {
      await Promise.all([
        vscode.commands.executeCommand('setContext', 'natively.isApp', Boolean(root)),
        vscode.commands.executeCommand('setContext', 'natively.activeDartApp',
          Boolean(root && document.languageId === 'dart')),
      ]);
    }
  }

  context.subscriptions.push(
    ...actions.map(([id, , operation]) =>
      vscode.commands.registerCommand(id, (range, wrapper, names) =>
        refactor(operation, range, wrapper, names).catch(report))),
    vscode.commands.registerCommand('natively.insertStatelessWidget', () => {
      const editor = vscode.window.activeTextEditor;
      if (editor?.document.languageId !== 'dart') return;
      const source = editor.document.getText();
      if (source.trim() && !source.split('\n').some((line) => line.trim() === importLine)) {
        return report(new Error('Use a blank Dart file or add the unprefixed Natively import first.'));
      }
      return editor.insertSnippet(widgetSnippet(!source.trim()));
    }),
    vscode.languages.registerCodeActionsProvider(selector, {
      async provideCodeActions(document, range, _context, token) {
        const root = await rootFor(document);
        if (!root || token.isCancellationRequested) return [];
        const line = document.lineAt(range.start.line).text;
        if (range.isEmpty && !line.trim()) return [];
        try {
          const worker = await workers.get(root, document.uri);
          const result = await worker.request(widgetRequest(document, range, root, 'available'));
          if (token.isCancellationRequested || !result.actions) return [];
          const offered = new Set(result.actions);
          const wrappers = availableWrappers(result);

          const items = [];
          const namedWrap = (name) =>
            codeAction('natively.wrapWidget', `Wrap with ${name}`, refactorKind.append(`wrap.${name}`), [range, name]);
          for (const [id, title, operation] of actions) {
            if (operation === 'wrap') {
              if (wrappers.length) {
                items.push(codeAction(id, title, refactorKind.append(operation), [range, undefined, wrappers]));
                items.push(...wrappers.filter((name) => referenceWrappers.includes(name)).map(namedWrap));
              }
            } else if (offered.has(operation)) {
              const kind = operation === 'extract' ? extractKind : refactorKind.append(operation);
              items.push(codeAction(id, title, kind, [range]));
            }
          }
          items.push(...wrappers.filter((name) => !referenceWrappers.includes(name)).map(namedWrap));
          return items;
        } catch (error) {
          output.appendLine(`Widget actions: ${error.message}`);
          return [];
        }
      },
    }, { providedCodeActionKinds: [extractKind, refactorKind] }),
    vscode.languages.registerCompletionItemProvider(selector, {
      async provideCompletionItems(document, position) {
        const text = document.getText();
        const range = document.getWordRangeAtPosition(position);
        const prefix = range ? document.getText(range) : '';
        if (!prefix || !'nstless'.startsWith(prefix) || text.trim() !== prefix || !await rootFor(document)) return;
        const item = new vscode.CompletionItem('nstless', vscode.CompletionItemKind.Snippet);
        item.detail = 'Natively StatelessWidget with import';
        item.insertText = widgetSnippet(true);
        item.range = range;
        return [item];
      },
    }),
    vscode.window.onDidChangeActiveTextEditor(() => { void updateContext().catch(report); }),
  );
  void updateContext().catch(report);
}

function codeAction(command, title, kind, args) {
  const action = new vscode.CodeAction(title, kind);
  action.command = { command, title, arguments: args };
  return action;
}

module.exports = { registerEditing };
