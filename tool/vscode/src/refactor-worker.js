const fs = require('node:fs/promises');
const path = require('node:path');
const { spawn } = require('node:child_process');
const readline = require('node:readline');
const { nativelyExecutable, runtimeInfo, runProcess } = require('./toolchain');

function analyzerWorker(dart, source, cwd, sdkPath, output, onExit) {
  const child = spawn(dart, [source, sdkPath], {
    cwd, stdio: ['pipe', 'pipe', 'pipe'],
  });
  const pending = new Map();
  let sequence = 0;

  const reader = readline.createInterface({ input: child.stdout });
  reader.on('line', (line) => {
    try {
      const response = JSON.parse(line);
      const request = pending.get(response.id);
      pending.delete(response.id);
      request?.resolve(response);
    } catch (error) {
      stop(error);
      child.kill();
    }
  });
  child.stderr.setEncoding('utf8').on('data', (chunk) => output.append(chunk));
  child.stdin.on('error', stop);
  child.on('error', stop);
  child.on('close', () => stop(new Error('The Natively widget analysis process exited.')));

  function stop(error) {
    for (const request of pending.values()) request.reject(error);
    pending.clear();
    onExit();
  }

  return {
    request(args) {
      if (!child.stdin.writable) return Promise.reject(new Error('Widget analysis is unavailable.'));
      return new Promise((resolve, reject) => {
        const id = ++sequence;
        pending.set(id, { resolve, reject });
        child.stdin.write(JSON.stringify({ ...args, id }) + '\n');
      });
    },
    dispose() {
      child.stdin.end();
    },
  };
}

function registerRefactorWorkers(context, output) {
  const workers = new Map();

  async function start(root, uri) {
    const cli = await nativelyExecutable(uri);
    const runtime = await runtimeInfo(cli, root, output);
    const sdkPath = path.join(runtime.sdkPath, 'bin', 'cache', 'dart-sdk');
    const dart = path.join(sdkPath, 'bin', 'dart');
    const destination = path.join(context.globalStorageUri.fsPath, 'refactor-0.1.0');
    const source = context.asAbsolutePath('refactor');

    for (const file of ['pubspec.yaml', 'pubspec.lock', 'bin/refactor.dart']) {
      const target = path.join(destination, file);
      await fs.mkdir(path.dirname(target), { recursive: true });
      await fs.copyFile(path.join(source, file), target);
    }
    try {
      await fs.access(path.join(destination, '.dart_tool', 'package_config.json'));
    } catch {
      await runProcess(dart, ['pub', 'get', '--enforce-lockfile'], { cwd: destination });
    }
    return analyzerWorker(
      dart, path.join(destination, 'bin', 'refactor.dart'), destination, sdkPath,
      output, () => workers.delete(root),
    );
  }

  function get(root, uri) {
    if (!workers.has(root)) {
      workers.set(root, start(root, uri).catch((error) => {
        workers.delete(root);
        throw error;
      }));
    }
    return workers.get(root);
  }

  context.subscriptions.push({
    dispose() {
      for (const worker of workers.values()) {
        void worker.then((value) => value.dispose(), () => {});
      }
      workers.clear();
    },
  });

  return { get };
}

module.exports = { registerRefactorWorkers };
