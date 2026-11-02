const theme = document.querySelector('#theme');
try {
  const saved = localStorage.getItem('site-theme');
  if (saved === 'light' || saved === 'dark') {
    document.documentElement.dataset.theme = saved;
    if (theme) theme.value = saved;
  }
} catch {}
theme?.addEventListener('change', () => {
  if (theme.value === 'system') {
    delete document.documentElement.dataset.theme;
  } else {
    document.documentElement.dataset.theme = theme.value;
  }
  try { localStorage.setItem('site-theme', theme.value); } catch {}
});
