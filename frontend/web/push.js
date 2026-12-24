// Ponte entre o Dart (core/utils/web_utils_web.dart) e o push-sw.js, mais o número no ícone do PWA.
window.fgaPush = (function () {
  var suportado = 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window;
  var aoReceber = null;

  function registro() {
    return navigator.serviceWorker.getRegistration('push/');
  }

  async function inscricao() {
    if (!suportado) return null;
    var reg = await registro();
    return reg ? reg.pushManager.getSubscription() : null;
  }

  function chaveEmBytes(base64) {
    var texto = atob((base64 + '==='.slice((base64.length + 3) % 4)).replace(/-/g, '+').replace(/_/g, '/'));
    return Uint8Array.from(texto, function (c) { return c.charCodeAt(0); });
  }

  var api = {
    ativo: false,

    // 'unsupported' | 'denied' | 'off' | 'on'
    status: async function () {
      if (!suportado) return 'unsupported';
      if (Notification.permission === 'denied') return 'denied';
      api.ativo = Notification.permission === 'granted' && !!(await inscricao());
      return api.ativo ? 'on' : 'off';
    },

    // Precisa ser chamado a partir de um clique.
    pedirPermissao: async function () {
      return suportado && (await Notification.requestPermission()) === 'granted';
    },

    inscrever: async function (chavePublica) {
      await navigator.serviceWorker.register('push-sw.js', { scope: 'push/' });
      var reg = await registro();
      var worker = reg.installing || reg.waiting;
      if (!reg.active && worker) {
        await new Promise(function (ok) {
          worker.addEventListener('statechange', function () {
            if (worker.state === 'activated') ok();
          });
        });
      }
      var sub = await reg.pushManager.subscribe({
        userVisibleOnly: true,
        applicationServerKey: chaveEmBytes(chavePublica),
      });
      api.ativo = true;
      return JSON.stringify(sub);
    },

    atual: async function () {
      var sub = await inscricao();
      return sub ? JSON.stringify(sub) : '';
    },

    // Devolve o endpoint removido ('' se não havia).
    remover: async function () {
      var sub = await inscricao();
      api.ativo = false;
      if (!sub) return '';
      await sub.unsubscribe();
      return sub.endpoint;
    },

    badge: function (total) {
      try {
        if (!navigator.setAppBadge) return;
        (total > 0 ? navigator.setAppBadge(total) : navigator.clearAppBadge()).catch(function () {});
      } catch (_) {}
    },

    ouvir: function (callback) {
      aoReceber = callback;
    },
  };

  if (suportado) {
    navigator.serviceWorker.addEventListener('message', function (e) {
      var dados = e.data || {};
      if (dados.tipo === 'abrir' && dados.rota) location.hash = dados.rota;
      if (dados.tipo === 'push' && aoReceber) aoReceber(JSON.stringify(dados.aviso || {}));
    });
    navigator.serviceWorker.startMessages();
    api.status().catch(function () {});
  }

  return api;
})();
