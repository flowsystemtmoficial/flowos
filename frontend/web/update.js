// Avisa que saiu uma versão nova do app. O id deste build está na meta "build-id" e o publicado
// em build-id.json (ambos gravados por scripts/ci/stamp-build.mjs). Sem carimbo, não faz nada.
(function () {
  var meta = document.querySelector('meta[name="build-id"]');
  var atual = meta ? meta.getAttribute('content') : '';
  if (!atual || atual.indexOf('__') === 0) return;

  var INTERVALO = 5 * 60 * 1000;
  var ADIAR = 30 * 60 * 1000;
  var adiadoAte = 0;
  var aviso = null;

  async function verificar() {
    if (aviso || Date.now() < adiadoAte || document.visibilityState !== 'visible') return;
    try {
      var res = await fetch('build-id.json?t=' + Date.now(), { cache: 'no-store' });
      if (!res.ok) return;
      var publicado = (await res.json()).id;
      if (publicado && publicado !== atual && !aviso) mostrar();
    } catch (_) {
      // Sem rede ou build sem carimbo: tenta de novo depois.
    }
  }

  async function reiniciar() {
    try {
      // Só o cache do Flutter: o service worker dos avisos (escopo push/) fica.
      var registros = await navigator.serviceWorker.getRegistrations();
      await Promise.all(registros
        .filter(function (r) { return !/\/push\/$/.test(r.scope); })
        .map(function (r) { return r.unregister(); }));
      var chaves = await caches.keys();
      await Promise.all(chaves
        .filter(function (c) { return c.indexOf('flutter') === 0; })
        .map(function (c) { return caches.delete(c); }));
    } catch (_) {}
    location.reload();
  }

  function botao(texto, estilo, aoClicar) {
    var b = document.createElement('button');
    b.type = 'button';
    b.textContent = texto;
    b.style.cssText = 'border:0;border-radius:9px;padding:8px 14px;font:600 13px system-ui,sans-serif;cursor:pointer;' + estilo;
    b.addEventListener('click', aoClicar);
    return b;
  }

  function mostrar() {
    aviso = document.createElement('div');
    aviso.setAttribute('role', 'alert');
    aviso.style.cssText = 'position:fixed;left:50%;transform:translateX(-50%);bottom:calc(16px + env(safe-area-inset-bottom));'
      + 'z-index:2147483647;display:flex;flex-wrap:wrap;align-items:center;justify-content:center;gap:12px;'
      + 'width:max-content;max-width:calc(100vw - 32px);box-sizing:border-box;padding:12px 16px;border-radius:14px;'
      + 'background:#16161c;border:1px solid #2a2a35;box-shadow:0 12px 32px rgba(0,0,0,.55);'
      + 'color:#fff;font:500 13px system-ui,sans-serif;';

    var texto = document.createElement('span');
    texto.textContent = 'Nova versão disponível';
    aviso.appendChild(texto);
    aviso.appendChild(botao('Depois', 'background:transparent;color:#9ca3af;', function () {
      adiadoAte = Date.now() + ADIAR;
      aviso.remove();
      aviso = null;
    }));
    aviso.appendChild(botao('Reiniciar', 'background:#fff;color:#0b0c10;', reiniciar));
    document.body.appendChild(aviso);
  }

  setInterval(verificar, INTERVALO);
  document.addEventListener('visibilitychange', verificar);
  window.addEventListener('focus', verificar);
})();
