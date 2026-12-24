// Service worker só dos avisos (Web Push). Registrado no escopo "push/" para não disputar
// com o service worker do Flutter. Quem envia: servidor/src/routes/alinhamento_push_routes.js.

self.addEventListener('install', () => self.skipWaiting());

const janelas = () => self.clients.matchAll({ type: 'window', includeUncontrolled: true });

self.addEventListener('push', (event) => {
  let aviso = {};
  try {
    aviso = event.data ? event.data.json() : {};
  } catch (_) {}
  event.waitUntil((async () => {
    const abertas = await janelas();
    if (self.navigator.setAppBadge && aviso.badge > 0) {
      await self.navigator.setAppBadge(aviso.badge).catch(() => {});
    }
    await self.registration.showNotification(aviso.titulo || 'Triforce', {
      body: aviso.texto || '',
      icon: new URL('../icons/Icon-192.png', self.registration.scope).href,
      tag: aviso.chave,
      data: { rota: aviso.rota || '' },
      // Com o app aberto o "ding" é do Triforce: a notificação do Windows fica muda.
      silent: abertas.length > 0,
    });
    abertas.forEach((c) => c.postMessage({ tipo: 'push', aviso }));
  })());
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const rota = event.notification.data?.rota || '';
  event.waitUntil((async () => {
    const aberta = (await janelas())[0];
    if (aberta) {
      aberta.postMessage({ tipo: 'abrir', rota });
      return aberta.focus();
    }
    const raiz = new URL('../', self.registration.scope).href;
    return self.clients.openWindow(rota ? `${raiz}#${rota}` : raiz);
  })());
});
