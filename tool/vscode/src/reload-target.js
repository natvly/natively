const fs = require('node:fs/promises');
const path = require('node:path');
const { fileURLToPath, pathToFileURL } = require('node:url');
const { findApp, includesPath } = require('./project');

async function ownsReloadFile(app, file, workspaceFolders = []) {
  if (includesPath(path.join(app, '.dart_tool'), file)) return false;
  if (includesPath(app, file) && await findApp(file, app) === app) return true;

  const configPath = path.join(app, '.dart_tool', 'package_config.json');
  let config;
  try {
    config = JSON.parse(await fs.readFile(configPath, 'utf8'));
  } catch (error) {
    if (error.code === 'ENOENT' || error instanceof SyntaxError) return false;
    throw error;
  }
  if (!Array.isArray(config?.packages)) return false;

  const configUri = pathToFileURL(configPath);
  return config.packages.some((entry) => {
    if (typeof entry?.rootUri !== 'string' || typeof entry.packageUri !== 'string') return false;

    try {
      const rootUri = new URL(entry.rootUri.replace(/\/?$/, '/'), configUri);
      const root = fileURLToPath(rootUri);
      const library = fileURLToPath(new URL(entry.packageUri, rootUri));
      // Pub records local paths as relative URIs. Absolute file URIs are also
      // relevant when the package is itself open in this workspace.
      const local = !/^[a-z][a-z\d+.-]*:/i.test(entry.rootUri) ||
        workspaceFolders.some((folder) => includesPath(folder, root));
      return local && includesPath(root, library) && includesPath(library, file);
    } catch {
      return false;
    }
  });
}

module.exports = { ownsReloadFile };
