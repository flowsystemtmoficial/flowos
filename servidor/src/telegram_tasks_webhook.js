// ============================================================
// telegram_tasks_webhook.js — Captura pessoal de tarefas via Telegram
// Uso: POST /webhook/telegram/tasks
// Env: TELEGRAM_BOT_TOKEN, TELEGRAM_ALLOWED_CHAT_IDS, TELEGRAM_WEBHOOK_SECRET (opc.)
// ============================================================

import crypto from 'crypto';
import fs from 'fs';
import path from 'path';
import express from 'express';
import { pool } from './db.js';

const router = express.Router();
const MAX_PHOTO_BYTES = 8 * 1024 * 1024;
const TZ = 'America/Fortaleza';
const UUID_RE = /[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/i;
const lastTaskByChat = new Map();

const PRODUCT_ALIASES = {
  fitflow: 'fitflow',
  open: 'open',
  opem: 'open',
  openitapipoca: 'open',
  sentinela: 'guardian',
  guardian: 'guardian',
  gps: 'guardian',
  agenda: 'barberflow',
  agendaos: 'barberflow',
  barber: 'barberflow',
  barberflow: 'barberflow',
  grill: 'grillflow',
  grillflow: 'grillflow',
  sites: 'sites',
  site: 'sites',
  fga: 'flowos',
  interno: 'flowos',
  flowos: 'flowos',
};

const PRODUCT_LABEL = {
  sites: 'FGA Sites',
  open: 'OPEN Itapipoca',
  fitflow: 'FitFlow',
  guardian: 'Sentinela GPS',
  barberflow: 'Agenda OS',
  grillflow: 'GrillFlow',
  flowos: 'FGA / Interno',
};

const PRODUCT_BTN = {
  fitflow: 'FitFlow',
  open: 'OPEN',
  guardian: 'Sentinela',
  barberflow: 'Agenda',
  grillflow: 'Grill',
  sites: 'Sites',
  flowos: 'FGA',
};

const PRODUCT_ROWS = [
  ['fitflow', 'open', 'guardian'],
  ['barberflow', 'grillflow', 'sites'],
  ['flowos'],
];

const META_TAGS = new Set([
  'alta', 'urgente', 'high', 'baixa', 'low', 'hoje', 'amanha',
  ...Object.keys(PRODUCT_ALIASES),
]);

function allowedChatIds() {
  return String(process.env.TELEGRAM_ALLOWED_CHAT_IDS || '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
}

function botToken() {
  return String(process.env.TELEGRAM_BOT_TOKEN || '').trim();
}

function webhookSecret() {
  return String(process.env.TELEGRAM_WEBHOOK_SECRET || '').trim();
}

function publicUploadDir() {
  return path.resolve(process.cwd(), 'public/uploads');
}

function publicUploadUrl(filename) {
  return `https://api.fgaos.com.br/uploads/${filename}`;
}

async function telegramCall(method, payload) {
  const token = botToken();
  if (!token) return null;
  const res = await fetch(`https://api.telegram.org/bot${token}/${method}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload),
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok || data.ok === false) {
    console.warn(`[TelegramTasks] ${method} falhou: ${res.status} ${JSON.stringify(data)}`);
    return null;
  }
  return data.result || data;
}

function sendTelegramMessage(chatId, text, extra = {}) {
  return telegramCall('sendMessage', {
    chat_id: chatId,
    text,
    disable_web_page_preview: true,
    ...extra,
  });
}

function fold(text) {
  return String(text || '')
    .normalize('NFD')
    .replace(/\p{M}/gu, '')
    .toLowerCase();
}

function hashtags(text) {
  const folded = fold(text);
  return [...folded.matchAll(/(^|\s)#([a-z0-9_]+)/g)].map((m) => m[2]);
}

function parsePriority(text) {
  const tags = hashtags(text);
  if (tags.some((t) => t === 'alta' || t === 'urgente' || t === 'high')) return 'high';
  if (tags.some((t) => t === 'baixa' || t === 'low')) return 'low';
  return 'medium';
}

function parseProductId(text) {
  let productId = null;
  for (const tag of hashtags(text)) {
    if (PRODUCT_ALIASES[tag]) productId = PRODUCT_ALIASES[tag];
  }
  return productId;
}

function fortalezaDueAt(offsetDays) {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: TZ,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).formatToParts(new Date());
  const num = (type) => Number(parts.find((p) => p.type === type)?.value);
  return new Date(Date.UTC(num('year'), num('month') - 1, num('day') + offsetDays, 15, 0, 0));
}

function parseDueAt(text) {
  const tags = hashtags(text);
  if (tags.includes('amanha')) return fortalezaDueAt(1);
  if (tags.includes('hoje')) return fortalezaDueAt(0);
  return null;
}

function stripTags(text) {
  return String(text || '')
    .replace(/(^|\s)#([^\s#]+)/g, (full, pre, tag) => {
      const folded = fold(tag).replace(/[^a-z0-9_]/g, '');
      return META_TAGS.has(folded) ? pre : full;
    })
    .replace(/[ \t]+\n/g, '\n')
    .replace(/[ \t]{2,}/g, ' ')
    .trim();
}

function parseTaskFromText(raw) {
  const cleaned = stripTags(raw);
  const lines = cleaned.split(/\r?\n/).map((l) => l.trim()).filter(Boolean);
  const title = (lines[0] || '').slice(0, 200);
  const description = lines.slice(1).join('\n').slice(0, 4000);
  return {
    title,
    description,
    priority: parsePriority(raw),
    productId: parseProductId(raw),
    dueAt: parseDueAt(raw),
  };
}

function extractPhotoFileId(message) {
  if (Array.isArray(message?.photo) && message.photo.length) {
    return message.photo[message.photo.length - 1].file_id;
  }
  const mime = message?.document?.mime_type || '';
  if (mime.startsWith('image/') && message.document.file_id) {
    return message.document.file_id;
  }
  return null;
}

function extractTaskIdFromText(text) {
  const match = String(text || '').match(UUID_RE);
  return match ? match[0].toLowerCase() : null;
}

function helpText(chatId, allow) {
  const authorized = allow.length
    ? (allow.includes(chatId) ? '✅ Autorizado.' : '⛔ Este chat não está na whitelist.')
    : '⚠️ Whitelist vazia — configure TELEGRAM_ALLOWED_CHAT_IDS.';
  return [
    'FGA Tasks — captura rápida',
    '',
    `Seu chat_id: ${chatId}`,
    '',
    'Envie o título. O bot cria a tarefa e mostra botões:',
    'produto, prazo, prioridade, feito.',
    '',
    'Hashtags ainda valem: #fitflow #open #hoje #alta',
    'Foto + legenda também cria tarefa.',
    '',
    authorized,
  ].join('\n');
}

function dueLabel(dueAt) {
  if (!dueAt) return null;
  const today = fortalezaDueAt(0).toISOString().slice(0, 10);
  const day = dueAt.toISOString().slice(0, 10);
  if (day === today) return 'hoje';
  if (day === fortalezaDueAt(1).toISOString().slice(0, 10)) return 'amanhã';
  return day;
}

function markBtn(label, selected) {
  return selected ? `• ${label}` : label;
}

function taskKeyboard(task) {
  if (task.status === 'done') return { inline_keyboard: [] };
  const id = task.id;
  const due = dueLabel(task.due_at ? new Date(task.due_at) : null);
  const rows = PRODUCT_ROWS.map((row) =>
    row.map((pid) => ({
      text: markBtn(PRODUCT_BTN[pid], task.product_id === pid),
      callback_data: `p:${pid}:${id}`,
    }))
  );
  rows.push([
    { text: markBtn('Hoje', due === 'hoje'), callback_data: `d:0:${id}` },
    { text: markBtn('Amanhã', due === 'amanhã'), callback_data: `d:1:${id}` },
    { text: markBtn('Sem prazo', !due), callback_data: `d:x:${id}` },
  ]);
  rows.push([
    { text: markBtn('Alta', task.priority === 'high'), callback_data: `r:h:${id}` },
    { text: markBtn('Média', task.priority === 'medium'), callback_data: `r:m:${id}` },
    { text: markBtn('Baixa', task.priority === 'low'), callback_data: `r:l:${id}` },
  ]);
  rows.push([{ text: '✅ Feito', callback_data: `x:${id}` }]);
  return { inline_keyboard: rows };
}

function formatTaskCard(task) {
  const prio = task.priority === 'high' ? 'alta' : task.priority === 'low' ? 'baixa' : 'média';
  const done = task.status === 'done';
  const lines = [
    done ? '✅ Feito' : '✅ Tarefa criada',
    task.title,
    `Prioridade: ${prio}`,
  ];
  if (task.product_id) lines.push(`Produto: ${PRODUCT_LABEL[task.product_id] || task.product_id}`);
  const due = dueLabel(task.due_at ? new Date(task.due_at) : null);
  if (due) lines.push(`Prazo: ${due}`);
  if (task.attachment_url) lines.push('Foto: anexada');
  lines.push(`ID: ${task.id}`);
  if (!done) lines.push('', 'Toque nos botões para classificar.');
  return lines.join('\n');
}

async function createGtTask({ title, description, priority, productId, dueAt, attachmentUrl }) {
  const result = await pool.query(
    `INSERT INTO gt_tasks (id, title, description, status, priority, parent_id, product_id, version_id, due_at, attachment_url, created_at, updated_at)
     VALUES (uuid_generate_v4(), $1, $2, 'todo', $3, NULL, $4, NULL, $5, $6, NOW(), NOW())
     RETURNING id, title, status, priority, product_id, due_at, attachment_url`,
    [title, description || '', priority || 'medium', productId || null, dueAt || null, attachmentUrl || null]
  );
  return result.rows[0];
}

async function patchGtTask(taskId, fields) {
  const sets = ['updated_at = NOW()'];
  const vals = [];
  let i = 1;
  for (const [col, val] of Object.entries(fields)) {
    sets.push(`${col} = $${i++}`);
    vals.push(val);
  }
  vals.push(taskId);
  const result = await pool.query(
    `UPDATE gt_tasks SET ${sets.join(', ')} WHERE id = $${i}
     RETURNING id, title, status, priority, product_id, due_at, attachment_url`,
    vals
  );
  return result.rows[0] || null;
}

async function markTaskDone(taskId) {
  return patchGtTask(taskId, { status: 'done' });
}

async function resolveDoneTarget(chatId, text, replyText) {
  const fromArg = String(text || '').replace(/^\/(feito|done)(@\w+)?/i, '').trim();
  if (UUID_RE.test(fromArg)) return fromArg.match(UUID_RE)[0].toLowerCase();
  const fromReply = extractTaskIdFromText(replyText);
  if (fromReply) return fromReply;
  return lastTaskByChat.get(String(chatId)) || null;
}

async function saveTelegramPhoto(fileId) {
  const token = botToken();
  const infoRes = await fetch(`https://api.telegram.org/bot${token}/getFile?file_id=${encodeURIComponent(fileId)}`);
  const info = await infoRes.json();
  if (!info.ok || !info.result?.file_path) {
    throw new Error('Arquivo do Telegram indisponível');
  }
  const remotePath = info.result.file_path;
  const dl = await fetch(`https://api.telegram.org/file/bot${token}/${remotePath}`);
  if (!dl.ok) throw new Error(`Falha ao baixar foto (${dl.status})`);
  const buf = Buffer.from(await dl.arrayBuffer());
  if (buf.length > MAX_PHOTO_BYTES) throw new Error('Foto maior que 8MB');

  const ext = (path.extname(remotePath) || '.jpg').toLowerCase().replace(/[^.a-z0-9]/g, '') || '.jpg';
  const filename = `telegram_${Date.now()}_${crypto.randomBytes(8).toString('hex')}${ext}`;
  const dir = publicUploadDir();
  fs.mkdirSync(dir, { recursive: true });
  fs.writeFileSync(path.join(dir, filename), buf);
  return publicUploadUrl(filename);
}

function parseCallbackData(data) {
  const parts = String(data || '').split(':');
  const kind = parts[0];
  if (kind === 'x' && parts[1] && UUID_RE.test(parts[1])) {
    return { kind: 'done', taskId: parts[1].toLowerCase() };
  }
  const taskId = parts.slice(2).join(':').toLowerCase();
  if (!UUID_RE.test(taskId)) return null;
  if (kind === 'p' && PRODUCT_LABEL[parts[1]]) return { kind: 'product', value: parts[1], taskId };
  if (kind === 'd' && ['0', '1', 'x'].includes(parts[1])) return { kind: 'due', value: parts[1], taskId };
  if (kind === 'r' && ['h', 'm', 'l'].includes(parts[1])) return { kind: 'priority', value: parts[1], taskId };
  return null;
}

async function applyCallbackPatch(parsed) {
  if (parsed.kind === 'done') return markTaskDone(parsed.taskId);
  if (parsed.kind === 'product') return patchGtTask(parsed.taskId, { product_id: parsed.value });
  if (parsed.kind === 'due') {
    const dueAt = parsed.value === 'x' ? null : fortalezaDueAt(Number(parsed.value));
    return patchGtTask(parsed.taskId, { due_at: dueAt });
  }
  const priority = parsed.value === 'h' ? 'high' : parsed.value === 'l' ? 'low' : 'medium';
  return patchGtTask(parsed.taskId, { priority });
}

function callbackToast(parsed, task) {
  if (parsed.kind === 'done') return 'Marcada como feita';
  if (parsed.kind === 'product') return PRODUCT_BTN[task.product_id] || 'Produto';
  if (parsed.kind === 'due') return dueLabel(task.due_at ? new Date(task.due_at) : null) || 'Sem prazo';
  if (task.priority === 'high') return 'Alta';
  if (task.priority === 'low') return 'Baixa';
  return 'Média';
}

async function handleCallbackQuery(query) {
  const chatId = String(query.message?.chat?.id || query.from?.id || '');
  const allow = allowedChatIds();
  if (!allow.includes(chatId)) {
    await telegramCall('answerCallbackQuery', { callback_query_id: query.id, text: 'Chat não autorizado' });
    return;
  }

  const parsed = parseCallbackData(query.data);
  if (!parsed) {
    await telegramCall('answerCallbackQuery', { callback_query_id: query.id, text: 'Botão inválido' });
    return;
  }

  const task = await applyCallbackPatch(parsed);
  if (!task) {
    await telegramCall('answerCallbackQuery', { callback_query_id: query.id, text: 'Tarefa não encontrada' });
    return;
  }

  await telegramCall('answerCallbackQuery', { callback_query_id: query.id, text: callbackToast(parsed, task) });
  await telegramCall('editMessageText', {
    chat_id: query.message.chat.id,
    message_id: query.message.message_id,
    text: formatTaskCard(task),
    disable_web_page_preview: true,
    reply_markup: taskKeyboard(task),
  });
}

router.post('/', async (req, res) => {
  const expectedSecret = webhookSecret();
  if (expectedSecret) {
    const got = req.get('X-Telegram-Bot-Api-Secret-Token') || '';
    if (got !== expectedSecret) {
      return res.status(403).json({ error: 'secret inválido' });
    }
  }

  res.status(200).json({ ok: true });

  try {
    const update = req.body || {};
    if (update.callback_query) {
      await handleCallbackQuery(update.callback_query);
      return;
    }

    const message = update.message || update.edited_message;
    if (!message?.chat?.id) return;

    const chatId = String(message.chat.id);
    const text = String(message.text || message.caption || '').trim();
    const allow = allowedChatIds();
    const photoFileId = extractPhotoFileId(message);

    if (!botToken()) {
      console.warn('[TelegramTasks] TELEGRAM_BOT_TOKEN ausente');
      return;
    }

    if (/^\/(start|help)(@\w+)?$/i.test(text)) {
      await sendTelegramMessage(chatId, helpText(chatId, allow));
      return;
    }

    if (!allow.length) {
      await sendTelegramMessage(
        chatId,
        `Bot ativo, mas sem whitelist.\nSeu chat_id: ${chatId}\nAdicione em TELEGRAM_ALLOWED_CHAT_IDS.`
      );
      return;
    }

    if (!allow.includes(chatId)) {
      console.warn(`[TelegramTasks] chat bloqueado: ${chatId}`);
      return;
    }

    if (/^\/(feito|done)(@\w+)?(\s|$)/i.test(text)) {
      const taskId = await resolveDoneTarget(chatId, text, message.reply_to_message?.text);
      if (!taskId) {
        await sendTelegramMessage(chatId, 'Não achei o ID. Toque ✅ Feito no card, ou responda com /feito.');
        return;
      }
      const done = await markTaskDone(taskId);
      if (!done) {
        await sendTelegramMessage(chatId, 'Tarefa não encontrada.');
        return;
      }
      await sendTelegramMessage(chatId, formatTaskCard(done));
      return;
    }

    if (text.startsWith('/') && !photoFileId) {
      await sendTelegramMessage(chatId, 'Envie o texto da tarefa, uma foto, ou /help.');
      return;
    }

    const parsed = parseTaskFromText(text);
    let attachmentUrl = null;
    if (photoFileId) {
      attachmentUrl = await saveTelegramPhoto(photoFileId);
    }

    const title = parsed.title || (attachmentUrl ? 'Foto' : '');
    if (!title) {
      await sendTelegramMessage(chatId, 'Não consegui ler um título. Tente de novo.');
      return;
    }

    const task = await createGtTask({ ...parsed, title, attachmentUrl });
    lastTaskByChat.set(chatId, task.id);
    await sendTelegramMessage(chatId, formatTaskCard(task), { reply_markup: taskKeyboard(task) });
    console.log(`[TelegramTasks] criada ${task.id} — ${task.title}`);
  } catch (err) {
    console.error('[TelegramTasks] erro:', err.message);
    try {
      const chatId = req.body?.message?.chat?.id
        || req.body?.edited_message?.chat?.id
        || req.body?.callback_query?.message?.chat?.id;
      if (chatId) await sendTelegramMessage(chatId, `❌ Erro ao salvar: ${err.message}`);
    } catch (_) {
      /* ignore */
    }
  }
});

export { router as telegramTasksWebhookRouter };
