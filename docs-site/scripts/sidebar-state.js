(() => {
  const scroller = document.querySelector('.sidebar > nav');
  const contracts = scroller.querySelector('.nav-contracts');
  const currentContract = contracts.querySelector('[aria-current="page"]');
  const key = 'natively-docs-sidebar';

  function restore() {
    try {
      const saved = JSON.parse(sessionStorage.getItem(key));
      if (!saved || scroller.clientHeight === 0) return;

      contracts.open = Boolean(currentContract || saved.contractsOpen);
      scroller.scrollTop = saved.scrollTop;
    } catch {
      // The rail still works without tab storage.
    }
  }

  // Restore beside the rail markup, before the article is parsed.
  restore();
  window.addEventListener('pageshow', (event) => {
    if (event.persisted) restore();
  });
  window.addEventListener('pagehide', () => {
    if (scroller.clientHeight === 0) return;

    try {
      sessionStorage.setItem(key, JSON.stringify({
        contractsOpen: contracts.open,
        scrollTop: scroller.scrollTop,
      }));
    } catch {
      // A new page can use its initial rail state without tab storage.
    }
  });
})();
