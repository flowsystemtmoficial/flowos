import admin from 'firebase-admin';
import { readFile } from 'node:fs/promises';

export const initializeWorkerNotifications = async () => {
  if (admin.apps.length) return;
  try {
    const account = JSON.parse(await readFile(new URL('../../serviceAccountKey.json',import.meta.url),'utf8'));
    admin.initializeApp({ credential:admin.credential.cert(account) });
  } catch (err) {
    if (err.code !== 'ENOENT') throw new Error('Não foi possível inicializar notificações do worker.');
    console.warn('[Comunicação] Push não configurado; resumos continuam disponíveis no app.');
  }
};
