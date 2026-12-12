const { spawn } = require('node:child_process');
const path = require('node:path');

const headerEnd = Buffer.from('\r\n\r\n');

function encode(message) {
  const body = Buffer.from(JSON.stringify(message), 'utf8');
  return Buffer.concat([Buffer.from(`Content-Length: ${body.length}\r\n\r\n`), body]);
}

function decode(onMessage) {
  let buffer = Buffer.alloc(0);
  let length;

  return (chunk) => {
    buffer = Buffer.concat([buffer, chunk]);
    while (buffer.length) {
      if (length === undefined) {
        const boundary = buffer.indexOf(headerEnd);
        if (boundary < 0) return;
        const header = buffer.toString('ascii', 0, boundary);
        const contentLength = /^Content-Length: (\d+)\r?$/im.exec(header);
        if (!contentLength) throw new Error('The managed debug adapter sent an invalid message header.');
        length = Number(contentLength[1]);
        if (!Number.isSafeInteger(length) || length < 1) {
          throw new Error('The managed debug adapter sent an invalid message size.');
        }
        buffer = buffer.subarray(boundary + headerEnd.length);
      }

      if (buffer.length < length) return;
      const message = JSON.parse(buffer.toString('utf8', 0, length));
      buffer = buffer.subarray(length);
      length = undefined;
      onMessage(message);
    }
  };
}

function nativelyProgress(message) {
  if (message.type === 'event' && message.event === 'progressStart' && message.body?.title === 'Flutter') {
    return { ...message, body: { ...message.body, title: 'Natively' } };
  }
  return message;
}

function managedAdapter(vscode, info, cwd, output) {
  const events = new vscode.EventEmitter();
  const processAdapter = spawn(path.join(info.sdkPath, 'bin', 'flutter'), ['debug-adapter'], {
    cwd,
    env: { ...process.env, ...info.environment },
    stdio: ['pipe', 'pipe', 'pipe'],
  });

  let disposed = false;
  let terminated = false;
  function finish() {
    if (disposed || terminated) return;
    terminated = true;
    events.fire({ seq: 0, type: 'event', event: 'terminated' });
  }
  function fail(error) {
    if (disposed) return;
    output.appendLine(error.message);
    finish();
  }

  const receive = decode((message) => {
    if (disposed) return;
    if (message.type === 'event' && message.event === 'terminated') terminated = true;
    events.fire(nativelyProgress(message));
  });
  processAdapter.stdout.on('data', (chunk) => {
    try {
      receive(chunk);
    } catch (error) {
      fail(error);
      processAdapter.kill();
    }
  });
  processAdapter.stderr.setEncoding('utf8').on('data', (chunk) => output.append(chunk));
  processAdapter.stdin.on('error', (error) => {
    if (error.code !== 'EPIPE') fail(error);
  });
  processAdapter.on('error', fail);
  processAdapter.on('close', finish);

  return new vscode.DebugAdapterInlineImplementation({
    onDidSendMessage: events.event,
    handleMessage(message) {
      if (!disposed && processAdapter.stdin.writable) processAdapter.stdin.write(encode(message));
    },
    dispose() {
      disposed = true;
      processAdapter.stdin.end();
      events.dispose();
      // The adapter receives terminate/disconnect first. Closing stdin also
      // lets the managed tool exit when VS Code disposes it during startup.
    },
  });
}

module.exports = { decode, encode, nativelyProgress, managedAdapter };
