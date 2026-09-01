/* eslint-disable no-undef */
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/10.14.1/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'AIzaSyAzUkIUwcOWMNFFDBXWuQ65klT0z_TKe8c',
  appId: '1:449867044787:web:91375fa88cc8dc86a45dc6',
  messagingSenderId: '449867044787',
  projectId: 'flowos-app-fe912',
  authDomain: 'flowos-app-fe912.firebaseapp.com',
  storageBucket: 'flowos-app-fe912.firebasestorage.app',
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  const title = payload.notification?.title || payload.data?.title || 'FitFlow';
  const options = {
    body: payload.notification?.body || payload.data?.body || '',
    icon: payload.notification?.icon || '/icons/Icon-192.png',
    data: payload.data || {},
  };
  self.registration.showNotification(title, options);
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const link = event.notification.data?.link;
  const target = typeof link === 'string' && link.length > 0 ? link : '/';
  event.waitUntil(clients.openWindow(target));
});
