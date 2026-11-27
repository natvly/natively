import {execFileSync} from 'node:child_process';
import {copyFileSync, cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync} from 'node:fs';
import {dirname, join} from 'node:path';
import {fileURLToPath} from 'node:url';
import hljs from 'highlight.js/lib/core';
import bash from 'highlight.js/lib/languages/bash';
import dart from 'highlight.js/lib/languages/dart';
import {Marked} from 'marked';

import {applicationUsage} from './api-usage.mjs';
import {buildMemberUsage} from './api-members.mjs';
import {layoutGuideExtension} from './layout-guide.mjs';
import {guides, home, quickStart, redirects, reference, topics} from './pages.mjs';
import {escapeHtml, landingPage, layout, referencePage} from './template.mjs';

const repository = fileURLToPath(new URL('../../', import.meta.url));
const buildDirectory = join(repository, 'docs-site/build');
const destination = join(buildDirectory, 'site');
const apiPrefix = '/api/reference/';
const dartExecutable = process.env.DART || 'dart';
const guidesOnly = process.argv.includes('--guides-only');
const markdown = new Marked({
  gfm: true,
  extensions: [layoutGuideExtension({read, codeBlock})],
});
const search = [];
const examples = new Set();
let output;

hljs.registerLanguage('bash', bash);
hljs.registerLanguage('dart', dart);

const applicationVersion = /^version:\s*(\S+)\s*$/m.exec(read('packages/natively/pubspec.yaml'))?.[1];

function write(url, contents) {
  const path = join(output, decodeURIComponent(url));
  mkdirSync(dirname(path), {recursive: true});
  writeFileSync(path, contents);
}

function read(source) {
  return readFileSync(join(repository, source), 'utf8');
}

function generateApi(apiDirectory) {
  const version = execFileSync(dartExecutable, ['--version'], {encoding: 'utf8'});
  if (!version.includes('version: 3.13.2 (stable)')) {
    throw new Error(`Dartdoc requires Dart 3.13.2 as recorded in docs/TOOLCHAIN.md. Found: ${version.trim()}`);
  }

  execFileSync(dartExecutable, [
    'doc', '--validate-links', '--output', apiDirectory, 'packages/natively',
  ], {cwd: repository, stdio: 'inherit'});
  return JSON.parse(readFileSync(join(apiDirectory, 'index.json'), 'utf8'));
}

function languageName(language) {
  return {dart: 'Dart', bash: 'Terminal', sh: 'Terminal', shell: 'Terminal', text: 'Plain text', yaml: 'YAML', json: 'JSON'}[language]
    ?? language;
}

function codeBlock(code, language, filename) {
  if (language === 'dart' && /\bButton\s*\(/.test(code)) {
    throw new Error('A documentation example uses the legacy generic Button. Use TextButton or IconButton.');
  }

  const grammar = language === 'sh' || language === 'shell' ? 'bash' : language;
  const highlighted = hljs.getLanguage(grammar)
    ? hljs.highlight(code, {language: grammar, ignoreIllegals: true}).value
    : escapeHtml(code);
  const label = filename || languageName(language) || 'Plain text';
  return `<figure class="code-block">
    <figcaption><span class="sr-only">${escapeHtml(label)}</span><span class="code-language" aria-hidden="true">${escapeHtml(language || 'text')}</span><button type="button" data-copy-code aria-label="Copy code" title="Copy code"><span class="copy-glyph" aria-hidden="true"></span><span class="copy-status" aria-live="polite"></span></button></figcaption>
    <pre tabindex="0" aria-label="${escapeHtml(label)} code"><code>${highlighted}</code></pre>
  </figure>`;
}

function slug(title) {
  return title.toLowerCase().trim()
    .replace(/[^\p{L}\p{N}_\s-]/gu, '')
    .replace(/ /g, '-');
}

function textFromHtml(html) {
  const entities = {amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' '};
  return html.replace(/<[^>]+>/g, '')
    .replace(/&(amp|lt|gt|quot|apos|nbsp|#\d+|#x[\da-f]+);/gi, (_, token) => {
      if (token.startsWith('#x')) return String.fromCodePoint(parseInt(token.slice(2), 16));
      if (token.startsWith('#')) return String.fromCodePoint(parseInt(token.slice(1), 10));
      return entities[token.toLowerCase()];
    });
}

function apiLink(item) {
  return apiPrefix + item.href;
}

function preparePage(page, symbols, usageMarkdown) {
  const contents = read(page.source)
    .replace('{{application-version}}', applicationVersion)
    .replace('{{quick-start}}', `\`\`\`bash\n${quickStart}\n\`\`\``)
    .replace('{{application-usage}}', () => usageMarkdown)
    .replace(/^\{\{(example|test):([\w]+\.dart)\}\}$/gm, (_, type, file) => {
      examples.add(file);
      const label = type === 'test' ? `test/${file}` : 'lib/main.dart';
      return `\`\`\`dart ${label}\n${read(`docs-site/examples/${file}`).trimEnd()}\n\`\`\`\n\n[Download this example](/examples/${file})`;
    })
    .replace('{{api}}', guidesOnly
      ? 'This guides-only preview omits generated Dartdoc. Run the full documentation build to enable API browsing and symbol search.'
      : '[Open the generated application library](/api/reference/natively/) · [Browse the package index](/api/reference/)')
    .replace(/\{\{symbol:(\w+)\}\}/g, (_, name) => {
      if (guidesOnly) return `\`${name}\``;
      const item = symbols.get(name);
      if (!item) throw new Error(`Application export missing from Dartdoc: ${name}`);
      return `[\`${name}\`](${apiLink(item)})`;
    });

  page.tokens = markdown.lexer(contents);
  page.headings = [];
  const ids = new Set();
  for (const token of page.tokens) {
    if (token.type !== 'heading') continue;
    const title = token.text.replaceAll('\`', '');
    const base = slug(title) || 'section';
    let id = base;
    for (let suffix = 1; ids.has(id); suffix++) id = `${base}-${suffix}`;
    ids.add(id);
    token.siteId = id;
    page.headings.push({title, id, depth: token.depth});
  }
  for (const [alias, id] of Object.entries(page.anchorAliases ?? {})) {
    if (!ids.has(id) || ids.has(alias)) throw new Error(`Invalid section link ${alias} → ${id} in ${page.source}`);
  }
}

function renderPage(page) {
  const renderer = new markdown.Renderer();
  renderer.heading = function (token) {
    const content = this.parser.parseInline(token.tokens);
    const depth = Math.max(2, token.depth);
    const id = token.siteId;
    if (!id) return `<h${depth}>${content}</h${depth}>`;
    const aliases = Object.entries(page.anchorAliases ?? {})
      .filter(([, target]) => target === id)
      .map(([alias]) => `<span id="${escapeHtml(alias)}"></span>`).join('');
    return `<h${depth} id="${escapeHtml(id)}">${aliases}${content}<a class="permalink" href="#${encodeURIComponent(id)}" aria-label="Link to this section">#</a></h${depth}>`;
  };
  renderer.code = ({text, lang = ''}) => {
    const [language, ...filename] = lang.split(' ');
    return codeBlock(text, language, filename.join(' '));
  };
  const table = renderer.table;
  renderer.table = function (token) {
    return `<div class="table-scroll" tabindex="0" role="group" aria-label="Scrollable table">${table.call(this, token)}</div>`;
  };
  renderer.link = function ({href, title, tokens}) {
    if (!/^(\/|#|https?:|mailto:)/i.test(href)) {
      throw new Error(`Link to a website URL in ${page.source}: ${href}`);
    }
    const label = this.parser.parseInline(tokens);
    const example = /^\/examples\/([\w]+\.dart)$/.exec(href);
    if (example) examples.add(example[1]);
    const download = example ? ' download' : '';
    return `<a href="${escapeHtml(href)}"${download}${title ? ` title="${escapeHtml(title)}"` : ''}>${label}</a>`;
  };

  const html = markdown.parser(page.tokens, {...markdown.defaults, renderer});
  return layout(page, html, {headings: page.headings});
}

function addGuideSearch(page) {
  const type = page.kind || 'Guide';
  search.push([page.title, page.url, type, page.description]);
  if (page.url === '/contracts/api-usage/') return;
  let heading;
  let section = '';
  function addSection() {
    if (!heading) return;
    const summary = textFromHtml(markdown.parse(section)).replace(/\s+/g, ' ').trim().slice(0, 360);
    search.push([`${page.title} · ${heading.title}`, `${page.url}#${encodeURIComponent(heading.id)}`, type, summary]);
  }

  for (const token of page.tokens) {
    if (token.siteId) {
      addSection();
      heading = page.headings.find(({id}) => id === token.siteId);
      section = '';
    } else if (token.type === 'paragraph' || token.type === 'list' || token.type === 'table') {
      section += token.raw + '\n';
    }
  }
  addSection();
}

function addApiSearch(apiItems) {
  for (const item of apiItems) {
    const owner = item.enclosedBy?.name;
    if (!owner || item.overriddenDepth > 0 || owner === 'Icons' || owner === 'SFSymbols') continue;
    const title = owner === 'natively' || item.kind === 2 ? item.name : `${owner}.${item.name}`;
    if (title.endsWith('.new')) continue;

    const legacy = title === 'Button' || owner === 'Button';
    const description = legacy
      ? 'Still exported and planned for removal. Use TextButton for text actions and IconButton for icon-only actions.'
      : (item.desc || '').replace(/\s+/g, ' ').slice(0, 180);
    search.push([title, apiLink(item), legacy ? 'Legacy API' : 'API', description]);
  }
}

function writeRedirect(url, target) {
  write(`${url}index.html`, `<!doctype html>
<html lang="en"><meta charset="utf-8"><title>Continue to Natively Docs</title>
<meta http-equiv="refresh" content="0; url=${escapeHtml(target)}">
<p><a href="${escapeHtml(target)}">Continue to the current page</a>.</p></html>`);
}

function buildSite() {
  const apiDirectory = join(output, apiPrefix);
  const allItems = guidesOnly ? [] : generateApi(apiDirectory);
  const apiItems = allItems.filter((item) => item.qualifiedName.startsWith('natively.'));
  const symbols = new Map(apiItems.filter((item) => item.enclosedBy?.kind === 9).map((item) => [item.name, item]));
  const usage = applicationUsage(read, apiItems, ({entries, options}) => {
    if (guidesOnly) return null;
    return buildMemberUsage({
      items: [...apiItems, ...allItems.filter((item) => item.qualifiedName.startsWith('testing.'))],
      entries, options, apiDirectory, write,
    });
  });
  addApiSearch(apiItems);
  search.push(...usage.results);
  if (usage.members) {
    search.push(...usage.members.search);
    console.log('Usage inventory:', usage.members.status);
  }
  const pages = [...guides, ...topics];
  for (const page of pages) {
    preparePage(page, symbols, usage.markdown);
    write(`${page.url}index.html`, renderPage(page));
    addGuideSearch(page);
  }
  for (const name of examples) {
    const destination = join(output, 'examples', name);
    mkdirSync(dirname(destination), {recursive: true});
    copyFileSync(join(repository, 'docs-site/examples', name), destination);
  }
  for (const [url, target] of Object.entries(redirects)) writeRedirect(url, target);

  write('/index.html', layout(home, landingPage(codeBlock(quickStart, 'bash')), {landing: true}));
  write('/contracts/index.html', layout(reference, referencePage()));
  search.push([reference.title, reference.url, 'Reference', reference.description]);
  write('/search-index.json', JSON.stringify(search));
  cpSync(join(repository, 'docs-site/assets'), join(output, 'assets'), {recursive: true});
  return pages.length + 2 + (usage.members ? usage.members.urls.size + usage.members.testRows.length : 0);
}

mkdirSync(buildDirectory, {recursive: true});
const staging = mkdtempSync(join(buildDirectory, '.docs-'));
output = join(staging, 'site');
const previous = join(staging, 'previous');
let pages;
try {
  pages = buildSite();
  if (existsSync(destination)) renameSync(destination, previous);
  try {
    renameSync(output, destination);
  } catch (error) {
    if (existsSync(previous)) renameSync(previous, destination);
    throw error;
  }
} finally {
  if (existsSync(destination) || !existsSync(previous)) {
    rmSync(staging, {recursive: true, force: true});
  }
}

console.log(`Built ${pages} guides and reference topics and ${search.length} search entries.`);
console.log(`Static output: ${destination}`);
