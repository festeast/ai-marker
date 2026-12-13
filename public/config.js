// Данные проекта Supabase: Project Settings → API.
// Publishable-ключ публичный по замыслу Supabase, его можно хранить в репозитории.
window.AI_MARKER_CONFIG = {
  supabaseUrl: 'https://qwhgovpnqbvjkzjiynys.supabase.co',
  supabaseAnonKey: 'sb_publishable_8LG3ahO4HO_nOFuHosDY3w_nDWfnj1h',
};

// Заранее открываем соединение с Supabase, пока грузятся скрипты: первый запрос к базе
// не ждёт DNS и TLS. Поэтому config.js подключается раньше supabase-js.
(function () {
  const url = window.AI_MARKER_CONFIG.supabaseUrl;
  if (!/^https:\/\//.test(url) || url.includes('YOUR-PROJECT')) return;
  const link = document.createElement('link');
  link.rel = 'preconnect'; link.href = url; link.crossOrigin = '';
  document.head.appendChild(link);
})();
