/* Enable genuine downloads only after the supplied PDF files have been published. */
(() => {
  const buttons = Array.from(document.querySelectorAll('button[data-resume-asset]'));
  if (!buttons.length) return;
  const paths = Array.from(new Set(buttons.map(b => b.dataset.resumeAsset)));
  const exists = async file => {
    try { const r = await fetch(file, {method:'HEAD',cache:'no-store'}); return r.ok; }
    catch (_) { return false; }
  };
  Promise.all(paths.map(async path => [path,await exists(path)])).then(entries => {
    const found = new Map(entries);
    buttons.forEach(button => {
      if (!found.get(button.dataset.resumeAsset)) return;
      const link = document.createElement('a');
      link.href = button.dataset.resumeAsset;
      link.download = button.dataset.downloadName;
      link.className = button.className.split(' ').filter(x => x !== 'resume-download-pending').join(' ');
      link.setAttribute('aria-label',button.getAttribute('aria-label'));
      link.innerHTML = button.innerHTML;
      button.replaceWith(link);
    });
    document.querySelectorAll('[data-resume-group]').forEach(group => {
      const note = group.querySelector('[data-resume-note]');
      if (!note) return;
      if (!group.querySelector('button[data-resume-asset]')) note.remove();
      else note.textContent = 'Недоступные файлы ещё не опубликованы';
    });
  });
})();
