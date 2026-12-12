import {readFileSync} from 'node:fs';
import {topicCategories, topics, guides, home, reference} from './pages.mjs';

export function escapeHtml(value) {
  return String(value).replace(/[&<>"']/g, (char) =>
    ({'&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;'})[char]);
}

const searchGlyph = '<span class="search-glyph" aria-hidden="true"></span>';
const sidebarScript = readFileSync(new URL('./sidebar-state.js', import.meta.url), 'utf8');
const api = guides.at(-1);
const widgets = guides.find(({url}) => url === '/widgets/');
const inReference = (page) => page.kind === 'Reference' || page.url === reference.url;
const inApi = (page) => page.url.startsWith('/api/');
const navLink = (item, page) =>
  `<a href="${item.url}"${item.url === page.url ? ' aria-current="page"' : ''}>${escapeHtml(item.title)}</a>`;

function navGroup(title, items, page) {
  return `<section class="nav-group"><p>${escapeHtml(title)}</p><ul>${items.map((item) =>
    `<li>${navLink(item, page)}</li>`).join('')}</ul></section>`;
}

function navigation(page) {
  return ['Start here', 'Build an app', 'Add behavior', 'Verify your app', 'Look up'].map((category) =>
    navGroup(category === 'Look up' ? 'Reference' : category,
      [home, ...guides].filter((item) => item.category === category), page)).join('') +
    `<details class="nav-contracts"${inReference(page) ? ' open' : ''}>
      <summary>Reference topics</summary>
      <ul>${[reference, ...topics].map((item) => `<li>${navLink(item, page)}</li>`).join('')}</ul>
    </details>`;
}

function sectionNav(page) {
  const active = inReference(page) ? reference : inApi(page) ? api : home;
  const sections = [[home, 'Guides'], [reference, reference.title], [api, api.title]];
  return sections.map(([item, label]) =>
    `<a href="${item.url}"${item === active ? ' class="active-section"' : ''}${item.url === page.url ? ' aria-current="page"' : ''}>${label}</a>`,
  ).join('');
}

function tocLinks(headings) {
  return `<ul>${headings.map(({id, title, depth}) =>
    `<li class="depth-${depth}"><a href="#${encodeURIComponent(id)}">${escapeHtml(title)}</a></li>`).join('')}</ul>`;
}

function articleHeader(page) {
  if (page.url === reference.url) {
    return `<header class="doc-heading"><h1>${reference.title}</h1><p class="doc-description">${reference.description}</p></header>`;
  }

  const parent = inReference(page) ? reference : inApi(page) && page !== api ? api : home;
  const parentLabel = parent === home ? 'Guides' : parent.title;
  return `<header class="doc-heading">
    <div class="breadcrumb"><a href="${parent.url}">${parentLabel}</a><span aria-hidden="true">/</span><span>${escapeHtml(page.category)}</span></div>
    <h1>${escapeHtml(page.title)}</h1>
    ${page.description ? `<p class="doc-description">${escapeHtml(page.description)}</p>` : ''}
  </header>`;
}

export function layout(page, article, {headings = [], landing = false} = {}) {
  const nav = navigation(page);
  const sections = sectionNav(page);
  const headingsForNav = headings.filter(({depth}) => depth <= 3);
  const toc = headingsForNav.length ? tocLinks(headingsForNav) : '';
  const articleLayout = `article-layout${toc ? ' has-outline' : ''}${page.wideArticle ? ' wide-article' : ''}`;
  const title = page === home ? 'Natively developer documentation' : `${page.title} · Natively`;
  return `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta name="description" content="${escapeHtml(page.description ?? 'Natively documentation for building apps with Dart and native controls.')}">
  <meta name="color-scheme" content="light dark">
  <title>${escapeHtml(title)}</title>
  <link rel="icon" href="/assets/natively-logo.png" type="image/png">
  <link rel="stylesheet" href="/assets/site.css">
  ${page.url === '/widgets/' ? '<link rel="stylesheet" href="/assets/layout-guide.css">' : ''}
  <script src="/assets/theme.js"></script>
  <script src="/assets/site.js" defer></script>
</head>
<body class="${landing ? 'landing' : 'article-page'}">
  <a class="skip-link" href="#main">Skip to content</a>
  <header class="topbar">
    <div class="topbar-inner">
      <a class="brand" href="/">
        <span class="brand-logo"><img src="/assets/natively-logo.png" width="120" height="40" alt="Natively"></span>
        <span class="brand-docs">Docs</span>
      </a>
      <nav class="top-sections" aria-label="Documentation sections">${sections}</nav>
      <div class="header-tools">
        <button class="search-trigger" type="button" data-open-search aria-keyshortcuts="Control+k Meta+k">
          ${searchGlyph}<span class="search-trigger-label">Search docs</span>
          <kbd aria-hidden="true" data-search-key>Ctrl K</kbd>
        </button>
        <details class="appearance-picker">
          <summary class="theme-trigger" aria-label="Appearance: System" title="Appearance: System">
            <span class="appearance-icon" aria-hidden="true"></span>
          </summary>
          <div class="appearance-options" role="group" aria-label="Appearance">
            <button type="button" data-theme-choice="system" aria-pressed="true">System</button>
            <button type="button" data-theme-choice="light" aria-pressed="false">Light</button>
            <button type="button" data-theme-choice="dark" aria-pressed="false">Dark</button>
          </div>
        </details>
        <details class="mobile-nav">
          <summary><span class="menu-glyph" aria-hidden="true"></span><span>Menu</span></summary>
          <nav aria-label="Mobile documentation"><div class="mobile-sections">${sections}</div>${nav}</nav>
        </details>
      </div>
    </div>
  </header>
  <div class="doc-shell">
    <aside class="sidebar" aria-label="Section navigation">
      <nav aria-label="Documentation" tabindex="0">${nav}</nav>
      <div class="sidebar-footer">
        <a href="/contracts/toolchain/">SDK and tools</a>
      </div>
    </aside>
    <script>${sidebarScript}</script>
    <main id="main" tabindex="-1">
      ${landing ? article : `<div class="${articleLayout}">
        <article class="document${page.url === '/contracts/api-usage/' ? ' usage-index' : ''}">
          ${articleHeader(page)}
          ${toc ? `<details class="inline-toc"><summary>On this page</summary>${toc}</details>` : ''}
          ${page.url === '/contracts/layout/' ? `<p class="article-note"><strong>Building a list?</strong> The <a href="${widgets.url}#build-a-scrolling-list">scrolling example</a> shows these rules in a full screen.</p>` : ''}
          <div class="prose">${article}</div>
          ${pagination(page)}
        </article>
        ${toc ? `<aside class="toc" aria-label="Page outline"><nav aria-label="On this page"><p>On this page</p>${toc}</nav></aside>` : ''}
      </div>`}
    </main>
  </div>
  <dialog class="search-dialog" aria-labelledby="search-heading">
    <h2 id="search-heading" class="sr-only">Search documentation</h2>
    <div class="search-form">
      ${searchGlyph}
      <input type="search" autocomplete="off" aria-label="Search documentation" placeholder="Search guides, specs and API…" autofocus>
      <button type="button" data-close-search aria-keyshortcuts="Escape">Close</button>
    </div>
    <p class="search-status" role="status"></p>
    <ul class="search-results" aria-label="Search results"></ul>
    <div class="search-footer">Use <kbd>↑</kbd> <kbd>↓</kbd> to browse and <kbd>Enter</kbd> to open</div>
  </dialog>
</body>
</html>`;
}

function pagination(page) {
  const index = guides.indexOf(page);
  if (index < 0) return '';
  const before = guides[index - 1] ?? home;
  const after = guides[index + 1];
  const link = (item, label) =>
    `<a href="${item.url}"><small>${label}</small><span>${escapeHtml(item.title)}</span></a>`;
  return `<nav class="pagination" aria-label="Adjacent guides">${link(before, 'Previous')}${after ? link(after, 'Next') : ''}</nav>`;
}

export function referencePage() {
  return `<div class="reference-index">${topicCategories.map((category) => `
    <section>
      <h2>${escapeHtml(category)}</h2>
      <ul>${topics.filter((item) => item.category === category).map((item) =>
        `<li><a href="${item.url}">${escapeHtml(item.title)}</a></li>`).join('')}</ul>
    </section>`).join('')}</div>`;
}

export function landingPage(code) {
  const learningSections = ['Build an app', 'Add behavior', 'Verify your app', 'Look up'];
  return `<div class="overview">
    <header class="intro">
      <h1>Build native apps with Dart</h1>
      <p>Build iOS and Android interfaces with Flutter-style widgets and real platform controls.</p>
    </header>
    <div class="launch-grid">
      <section class="quick-start" aria-labelledby="quick-start">
        <h2 id="quick-start">Quick start</h2>
        <p>With Dart installed, run these commands from your Natively checkout.</p>
        ${code}
        <p><a href="/getting-started/#add-the-counter-source">Add the Counter source</a>, then <a href="/getting-started/#run-on-your-device">run on a listed device</a>.</p>
      </section>
      <section class="first-app" aria-labelledby="first-app">
        <h2 id="first-app">Build your first app</h2>
        <p>Set up for iOS or Android, run the Counter app, and try a Dart edit with hot reload.</p>
        <ul>
          <li><a href="/getting-started/#prepare-your-development-machine">Set up for iOS or Android</a></li>
          <li><a href="/getting-started/#write-a-counter">Open the Counter example</a></li>
        </ul>
        <a class="button primary" href="/getting-started/">Read the getting-started guide</a>
      </section>
    </div>
    ${learningSections.map((category) => {
      const id = category.toLowerCase().replaceAll(' ', '-');
      return `<section class="paths" aria-labelledby="${id}">
        <h2 id="${id}">${category === 'Look up' ? 'Reference' : category}</h2>
        <div class="guide-grid">${guides.filter((page) => page.category === category).map((page) => `
          <a class="guide-card" href="${page.url}">
            <h3>${escapeHtml(page.title)}</h3>
            <p>${escapeHtml(page.description)}</p>
          </a>`).join('')}</div>
      </section>`;
    }).join('')}
    <footer class="landing-footer">
      <div><strong>Check your app’s SDK</strong><p>Generated apps carry their own SDK copy. Features in this reference may require a newer copy.</p></div>
      <a href="/contracts/supported-surface/">Check feature availability</a>
    </footer>
  </div>`;
}
