(() => {
  const key = 'natively-docs-theme';
  const root = document.documentElement;
  let picker;
  let trigger;
  let options;

  function apply(choice) {
    if (choice === 'light' || choice === 'dark') root.dataset.theme = choice;
    else delete root.dataset.theme;
    // Without an override, CSS color-scheme follows live OS changes.
    if (!picker) return;

    const selected = root.dataset.theme || 'system';
    for (const option of options) {
      const active = option.dataset.themeChoice === selected;
      option.setAttribute('aria-pressed', String(active));
      if (!active) continue;

      const label = `Appearance: ${option.textContent}`;
      trigger.setAttribute('aria-label', label);
      trigger.title = label;
    }
  }

  function restore() {
    try {
      apply(localStorage.getItem(key));
    } catch {
      apply(root.dataset.theme);
    }
  }

  restore();
  document.addEventListener('DOMContentLoaded', () => {
    picker = document.querySelector('.appearance-picker');
    trigger = picker.querySelector('.theme-trigger');
    options = picker.querySelectorAll('[data-theme-choice]');
    restore();

    picker.addEventListener('click', (event) => {
      const option = event.target.closest('[data-theme-choice]');
      if (!option) return;

      const choice = option.dataset.themeChoice;
      apply(choice);
      picker.open = false;
      trigger.focus({preventScroll: true});
      try {
        localStorage.setItem(key, choice);
      } catch {
        // The page can still use the selected appearance without storage.
      }
    });
    document.addEventListener('click', (event) => {
      if (!picker.contains(event.target)) picker.open = false;
    });
    picker.addEventListener('keydown', (event) => {
      if (event.key !== 'Escape' || !picker.open) return;

      event.preventDefault();
      picker.open = false;
      trigger.focus({preventScroll: true});
    });
  });
  window.addEventListener('pageshow', restore);
  window.addEventListener('storage', (event) => {
    if (event.key === key || event.key === null) restore();
  });
})();
