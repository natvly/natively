const searchDialog = document.querySelector('.search-dialog');
const searchInput = searchDialog.querySelector('input');
const searchStatus = searchDialog.querySelector('.search-status');
const searchResults = searchDialog.querySelector('.search-results');
const mobileNavigation = document.querySelector('.mobile-nav');
const searchShortcut = document.querySelector('[data-search-key]');
const isApple = /Mac|iPhone|iPad/.test(navigator.platform);

if (isApple) searchShortcut.textContent = '⌘ K';

let indexRequest;
let searchIndex;
let searchTrigger;
const iconIndexes = new Map();

function searchEntries(rows) {
  return rows.map(([title, url, kind, description]) => ({
    title, url, kind, description,
    normalizedTitle: normalize(title),
    normalizedDescription: normalize(description),
  }));
}

function normalize(value) {
  return value
    .normalize('NFKD')
    .replace(/\p{M}/gu, '')
    .replace(/([a-z0-9])([A-Z])/g, '$1 $2')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, ' ')
    .trim();
}

function fetchIndex(url) {
  return fetch(url)
    .then((response) => {
      if (!response.ok) throw new Error('Search index unavailable');
      return response.json();
    })
    .then(searchEntries);
}

function loadIndex() {
  indexRequest ??= fetchIndex('/search-index.json')
    .then((rows) => { searchIndex = rows; })
    .catch((error) => {
      indexRequest = undefined;
      throw error;
    });
  return indexRequest;
}

function iconIndexFor(input) {
  const catalog = /^(icons|sfsymbols)\./i.exec(input)?.[1].toLowerCase();
  return {icons: 'Icons', sfsymbols: 'SFSymbols'}[catalog];
}

function loadIconIndex(catalog) {
  if (iconIndexes.has(catalog)) return;
  iconIndexes.set(catalog, null);
  fetchIndex(`/icon-search-${catalog}.json`).then((rows) => {
    iconIndexes.set(catalog, rows);
    if (iconIndexFor(searchInput.value.trim()) === catalog) renderResults();
  }).catch(() => {
    iconIndexes.set(catalog, []);
    if (iconIndexFor(searchInput.value.trim()) === catalog) renderResults();
  });
}

function score(entry, query, terms, exact) {
  const title = entry.normalizedTitle;
  const description = entry.normalizedDescription;
  if (!terms.every((term) => title.includes(term) || description.includes(term))) return 0;
  const literal = entry.title.toLowerCase();
  if (literal === exact) return 210;
  if (entry.kind === 'Usage' && literal === `${exact} · usage`) return 205;
  if (entry.kind === 'Coverage' && literal === `${exact} · coverage`) return 205;
  if (title === query) return 200;
  if (entry.kind === 'Usage' && title === `${query} usage`) return 195;
  if (entry.kind === 'Coverage' && title === `${query} coverage`) return 195;
  if (entry.kind === 'Guide' && terms.length > 1 && title.includes(query)) return 160;
  if (title.startsWith(query)) return 150;
  if (title.includes(query)) return 125;
  return 15 + terms.filter((term) => title.includes(term)).length * 20 +
    (description.includes(query) ? 6 : 0) + (entry.kind === 'Guide' ? 2 : 0);
}

function renderResults() {
  searchResults.replaceChildren();
  const input = searchInput.value.trim();
  const query = normalize(input);
  if (!searchIndex) return;
  if (!query) {
    searchStatus.textContent = 'Search by topic or Dart symbol.';
    return;
  }

  const catalog = iconIndexFor(input);
  if (catalog) loadIconIndex(catalog);
  const icons = iconIndexes.get(catalog);
  const terms = query.split(' ');
  const exact = input.toLowerCase();
  const matches = (icons ? [...searchIndex, ...icons] : searchIndex)
    .map((entry) => ({entry, rank: score(entry, query, terms, exact)}))
    .filter(({rank}) => rank > 0)
    .sort((left, right) => right.rank - left.rank || left.entry.title.length - right.entry.title.length);
  const shown = matches.slice(0, 12);
  searchStatus.textContent = icons === null
    ? 'Loading icon names…'
    : !matches.length
    ? 'No results. Try a title, topic, or Dart symbol.'
    : matches.length > shown.length
      ? `Showing ${shown.length} of ${matches.length} results`
      : `${matches.length} ${matches.length === 1 ? 'result' : 'results'}`;

  for (const {entry} of shown) {
    const row = document.createElement('li');
    const link = document.createElement('a');
    const title = document.createElement('span');
    const kind = document.createElement('span');
    const description = document.createElement('span');
    link.href = entry.url;
    title.className = 'search-result-title';
    title.textContent = entry.title;
    kind.className = 'search-result-kind';
    kind.textContent = entry.kind;
    description.className = 'search-result-description';
    description.textContent = entry.description;
    link.append(title, kind, description);
    row.append(link);
    searchResults.append(row);
  }
}

async function openSearch() {
  if (searchDialog.open) return;
  searchTrigger = document.activeElement === document.body ? searchButton : document.activeElement;
  mobileNavigation.open = false;
  document.querySelector('.appearance-picker').open = false;
  searchDialog.showModal();
  searchInput.focus();
  searchInput.select();
  searchStatus.textContent = 'Loading search…';
  try {
    await loadIndex();
    renderResults();
  } catch {
    searchStatus.textContent = 'Search could not load. Close and reopen search to try again.';
  }
}

const searchButton = document.querySelector('[data-open-search]');
searchButton.addEventListener('click', openSearch);
searchDialog.querySelector('[data-close-search]').addEventListener('click', () => searchDialog.close());
searchDialog.addEventListener('close', () => {
  const target = searchTrigger?.getClientRects().length ? searchTrigger : searchButton;
  target.focus({preventScroll: true});
});
searchInput.addEventListener('input', renderResults);
searchResults.addEventListener('click', (event) => {
  if (event.target.closest('a')) searchDialog.close();
});
searchDialog.addEventListener('click', (event) => {
  if (event.target === searchDialog) {
    const box = searchDialog.getBoundingClientRect();
    if (event.clientX < box.left || event.clientX > box.right ||
        event.clientY < box.top || event.clientY > box.bottom) searchDialog.close();
  }
});

searchDialog.addEventListener('keydown', (event) => {
  if (event.isComposing) return;
  if (event.key === 'Escape') {
    event.preventDefault();
    searchDialog.close();
    return;
  }

  const links = [...searchResults.querySelectorAll('a')];
  if (links.length === 0) return;
  const active = links.indexOf(document.activeElement);
  if (event.key === 'Enter' && document.activeElement === searchInput) {
    event.preventDefault();
    links[0].click();
  } else if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
    event.preventDefault();
    const index = event.key === 'ArrowDown' ? active + 1 : active - 1;
    if (index < 0) {
      (active === 0 ? searchInput : links.at(-1)).focus();
    } else {
      (links[index] ?? searchInput).focus();
    }
  }
});

document.addEventListener('keydown', (event) => {
  if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 'k') {
    event.preventDefault();
    openSearch();
  } else if (event.key === 'Escape' && mobileNavigation.open && !searchDialog.open) {
    mobileNavigation.open = false;
    mobileNavigation.querySelector('summary').focus();
  }
});
document.addEventListener('click', (event) => {
  if (!mobileNavigation.contains(event.target)) mobileNavigation.open = false;
});
mobileNavigation.addEventListener('click', (event) => {
  if (event.target.closest('a')) mobileNavigation.open = false;
});

const inlineToc = document.querySelector('.inline-toc');
if (inlineToc) {
  const outline = new Map();
  for (const link of document.querySelectorAll('.toc a, .inline-toc a')) {
    const id = decodeURIComponent(link.hash.slice(1));
    if (!outline.has(id)) outline.set(id, {heading: document.getElementById(id), links: []});
    outline.get(id).links.push(link);
  }

  let current;
  let frame;
  const header = document.querySelector('.topbar');
  const sections = [...outline.values()].reverse();

  function updateOutline() {
    frame = undefined;
    const threshold = header.getBoundingClientRect().bottom + 64;
    const next = sections.find(({heading}) => heading.getBoundingClientRect().top <= threshold);
    if (next === current) return;

    current?.links.forEach((link) => link.removeAttribute('aria-current'));
    next?.links.forEach((link) => link.setAttribute('aria-current', 'location'));
    current = next;
  }

  function scheduleOutline() {
    frame ??= requestAnimationFrame(updateOutline);
  }

  inlineToc.addEventListener('click', (event) => {
    if (event.target.closest('a')) inlineToc.open = false;
  });
  window.addEventListener('scroll', scheduleOutline, {passive: true});
  window.addEventListener('resize', scheduleOutline);
  window.addEventListener('hashchange', scheduleOutline);
  inlineToc.addEventListener('toggle', scheduleOutline);
  scheduleOutline();
}

document.querySelectorAll('[data-copy-code]').forEach((button) => {
  let reset;
  button.addEventListener('click', async () => {
    const code = button.closest('.code-block').querySelector('code');
    clearTimeout(reset);
    try {
      await navigator.clipboard.writeText(code.textContent);
      button.querySelector('.copy-status').textContent = 'Copied';
    } catch {
      const selection = window.getSelection();
      const range = document.createRange();
      range.selectNodeContents(code);
      selection.removeAllRanges();
      selection.addRange(range);
      button.querySelector('.copy-status').textContent = 'Selected';
    }
    reset = setTimeout(() => { button.querySelector('.copy-status').textContent = ''; }, 1500);
  });
});
