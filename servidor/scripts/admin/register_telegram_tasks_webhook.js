#!/usr/bin/env node
/**
 * Registra o webhook do bot de tarefas no Telegram.
 *
 * Uso (na VPS ou local com .env carregado):
 *   node scripts/admin/register_telegram_tasks_webhook.js
 *
 * Requer: TELEGRAM_BOT_TOKEN
 * Opcional: TELEGRAM_WEBHOOK_SECRET, TELEGRAM_WEBHOOK_URL
 */
import dotenv from 'dotenv';
import path from 'path';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
dotenv.config({ path: path.resolve(__dirname, '../../.env') });

const token = String(process.env.TELEGRAM_BOT_TOKEN || '').trim();
const secret = String(process.env.TELEGRAM_WEBHOOK_SECRET || '').trim();
const webhookUrl = String(
  process.env.TELEGRAM_WEBHOOK_URL || 'https://api.fgaos.com.br/webhook/telegram/tasks'
).trim();

if (!token) {
  console.error('TELEGRAM_BOT_TOKEN ausente no .env');
  process.exit(1);
}

const body = { url: webhookUrl, drop_pending_updates: true };
if (secret) body.secret_token = secret;

const res = await fetch(`https://api.telegram.org/bot${token}/setWebhook`, {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify(body),
});

const data = await res.json();
console.log(JSON.stringify(data, null, 2));

const infoRes = await fetch(`https://api.telegram.org/bot${token}/getWebhookInfo`);
const info = await infoRes.json();
console.log('Webhook info:', JSON.stringify(info, null, 2));
