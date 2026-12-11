import { readFile, stat } from 'node:fs/promises';
import path from 'node:path';
const days = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
export const formatClass = row => {
  const week = Array.isArray(row.days) ? row.days.map(day => days[Number(day)]).filter(Boolean).join(', ') : '';
  const start = row.start_time || row.time;
  return `${row.name}: ${week || row.schedule || 'dias a confirmar'}${start ? `, ${start}${row.end_time ? `–${row.end_time}` : ''}` : ', horário a confirmar'}`;
};
export const formatPlan = row => `• *${row.name}* — ${(Number(row.price_cents)/100).toLocaleString('pt-BR',{style:'currency',currency:'BRL'})}\n  Validade: ${row.duration_days} ${Number(row.duration_days) === 1 ? 'dia' : 'dias'}`;
export const publicMenu = name => `Oi! Eu sou a *Lia*, assistente virtual do *${name}*. 😊\nComo posso ajudar?\n\n*1* · Modalidades e horários\n*2* · Planos e valores\n*3* · Baixar o aplicativo\n*4* · Ajuda com o atendimento\n*5* · Minhas mensalidades\n*6* · Quero começar a treinar 🥊\n\nPode escrever sua dúvida ou escolher uma opção. Para interromper mensagens, escreva *PARAR*.`;
export const normalizedText = value => String(value || '').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().trim();
export const requestedPeriod = value => /\b(manha|cedo)\b/.test(normalizedText(value)) ? 'manhã' : /\btarde\b/.test(normalizedText(value)) ? 'tarde' : /\b(noite|noturno)\b/.test(normalizedText(value)) ? 'noite' : null;
export const matchesPeriod = (row, period) => {
  if (!period) return true;
  const hour = Number(String(row.start_time || row.time || '').split(':')[0]);
  if (!Number.isFinite(hour) || !(row.start_time || row.time)) return false;
  return period === 'manhã' ? hour < 12 : period === 'tarde' ? hour >= 12 && hour < 18 : hour >= 18;
};
export const financialPortalUrl = slug => /^[a-z0-9-]{1,64}$/.test(slug || '') ? `https://${slug}.fightflowtm.com.br/aluno/perfil/planos` : null;
export const apkManifestEntry = (slug, manifest) => {
  if (!/^[a-z0-9-]{1,64}$/.test(slug || '')) return null;
  const matches = (manifest.apps || []).filter(app => app.slug === slug);
  if (matches.length !== 1) return null;
  try {
    const url = new URL(matches[0].file);
    if (url.origin !== 'https://api.fgaos.com.br' || url.search || url.hash || !/^\/downloads\/(apks\/[a-z0-9._-]+\.apk|android\/[a-z0-9-]+\/app\.apk)$/.test(url.pathname)) return null;
    return { url:url.href,relativePath:url.pathname.slice('/downloads/'.length) };
  } catch { return null; }
};
export const publishedApk = async slug => {
  try {
    const root = path.resolve('public/downloads');
    const manifest = JSON.parse(await readFile(path.join(root,'manifest.json'),'utf8'));
    const entry = apkManifestEntry(slug,manifest);
    if (!entry || !(await stat(path.join(root,entry.relativePath))).isFile()) return null;
    return entry.url;
  } catch (err) {
    if (err.code === 'ENOENT' || err instanceof SyntaxError) return null;
    throw err;
  }
};
