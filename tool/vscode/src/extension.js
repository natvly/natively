const vscode = require('vscode');
const { registerDebug } = require('./debug');
const { registerEditing } = require('./editing');

exports.activate = function activate(context) {
  const output = vscode.window.createOutputChannel('Natively');
  context.subscriptions.push(output);
  registerDebug(context, output);
  registerEditing(context, output);
};
