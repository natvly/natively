const fs = require('node:fs/promises');
const { constants } = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawn } = require('node:child_process');
const vscode = require('vscode');

async function nativelyExecutable(uri) {
  const configured = vscode.workspace.getConfiguration('natively', uri).get('executablePath');
  if (configured) {
    if (!path.isAbsolute(configured)) throw new Error('Set natively.executablePath to an absolute path.');
    await fs.access(configured, constants.X_OK);
    return configured;
  }

  const pubCache = process.env.PUB_CACHE || path.join(os.homedir(), '.pub-cache');
  const directories = [...(process.env.PATH || '').split(path.delimiter), path.join(pubCache, 'bin')];
  for (const directory of directories.filter(Boolean)) {
    const candidate = path.resolve(directory, 'natively');
    try {
      await fs.access(candidate, constants.X_OK);
      if ((await fs.stat(candidate)).isFile()) return candidate;
    } catch {
      // Continue through PATH when an entry has no Natively executable.
    }
  }
  throw new Error('Install the Natively CLI or set natively.executablePath.');
}

function runProcess(executable, args, { cwd, env, input, onErrorOutput } = {}) {
  return new Promise((resolve, reject) => {
    const child = spawn(executable, args, { cwd, env, stdio: ['pipe', 'pipe', 'pipe'] });
    let stdout = '';
    let stderr = '';
    child.stdout.setEncoding('utf8').on('data', (chunk) => { stdout += chunk; });
    child.stderr.setEncoding('utf8').on('data', (chunk) => {
      stderr += chunk;
      onErrorOutput?.(chunk);
    });
    child.stdin.on('error', (error) => {
      if (error.code !== 'EPIPE') reject(error);
    });
    child.on('error', reject);
    child.on('close', (code, signal) => {
      if (code === 0) resolve(stdout);
      else reject(new Error((stderr || stdout).trim() || `Command exited with ${signal || code}.`));
    });
    child.stdin.end(input);
  });
}

async function runJson(executable, args, options) {
  const output = await runProcess(executable, args, options);
  // A pub global executable can print dependency resolution before its JSON reply.
  for (const line of output.trimEnd().split('\n').reverse()) {
    try {
      return JSON.parse(line);
    } catch {
      // Continue until the machine response is found.
    }
  }
  throw new Error('Expected a machine-readable response. Update the Natively CLI.');
}

async function runtimeInfo(executable, cwd, output) {
  const info = await runJson(executable, ['runtime', 'info', '--machine', '--ensure'], {
    cwd,
    onErrorOutput: (chunk) => output.append(chunk),
  });
  if (!info?.verified || typeof info.sdkPath !== 'string' || !path.isAbsolute(info.sdkPath)) {
    throw new Error('Natively did not return a verified runtime.');
  }
  return info;
}

module.exports = { nativelyExecutable, runProcess, runJson, runtimeInfo };
