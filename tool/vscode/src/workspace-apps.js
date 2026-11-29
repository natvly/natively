const path = require('node:path');
const vscode = require('vscode');
const { findApp } = require('./project');

async function appForDocument(folder, document) {
  if (folder && document?.uri.scheme === 'file') {
    return findApp(document.uri.fsPath, folder.uri.fsPath);
  }
}

function rootWorkspaceApp(folder) {
  const workspace = folder.uri.fsPath;
  return findApp(path.join(workspace, 'lib', 'main.dart'), workspace);
}

async function appForDefaultLaunch(folder, document) {
  if (folder) return await rootWorkspaceApp(folder) ?? await appForDocument(folder, document);
}

async function workspaceApps(folder) {
  const rootApp = await rootWorkspaceApp(folder);
  if (rootApp) return [rootApp];

  const pattern = new vscode.RelativePattern(folder, '**/lib/main.dart');
  const entries = await vscode.workspace.findFiles(pattern, '**/{.dart_tool,build,node_modules}/**');
  const apps = await Promise.all(entries.map((entry) => {
    const directory = path.dirname(path.dirname(entry.fsPath));
    return findApp(entry.fsPath, directory);
  }));
  return apps.filter(Boolean).sort();
}

module.exports = { appForDocument, appForDefaultLaunch, workspaceApps };
