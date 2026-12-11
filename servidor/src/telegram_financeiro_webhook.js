// ============================================================
// telegram_financeiro_webhook.js — Triforce: 💸 saídas financeiras pelo Telegram
// Uso: POST /webhook/telegram/financeiro
// Env: TRIFORCE_TELEGRAM_BOT_TOKEN, TRIFORCE_TELEGRAM_BOT_USERNAME, TRIFORCE_TELEGRAM_WEBHOOK_SECRET (opc.)
//
// Mesmo molde do bot de tarefas do FGA OS (telegram_tasks_webhook.js), mas multiusuário:
// cada pessoa conecta o próprio Telegram em ⚙️ Configurações (código de vínculo → /start <código>).
// Mensagem → saída criada na hora (financeiro:createSaida, os mesmos dados do Planner Financeiro):
//   "Mercado 85,90"        → gasto único, pago hoje, categoria adivinhada (Alimentação)
//   "Aluguel 1.200 #mensal dia 10 #apagar"   → conta mensal, vence dia 10, ainda não paga
//   "Notebook 3600 12x #cartao"               → 12 parcelas de 300 no cartão
// O card responde com botões: categoria · única/mensal · paga/a pagar · desfazer.
// ============================================================
import crypto from 'crypto';
import fs from 'fs';
import path from 'path';
import express from 'express';
import jwt from 'jsonwebtoken';
import { alinhamentoPool } from './db_alinhamento.js';
import { financeiroPool } from './db_financeiro.js';
import { JWT_SECRET } from './routes/convex_emu_core.js';
import { alinhamentoIdentidadeMutations } from './routes/alinhamento_identidade_routes.js';
import { alinhamentoMutations } from './routes/alinhamento_routes.js';
import { financeiroMutations } from './routes/financeiro_routes.js';

const router = express.Router();
const TZ = 'America/Sao_Paulo';
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// Botões de categoria (índice no callback_data para caber nos 64 bytes do Telegram).
const CATEGORIAS = [
  'Alimentação', 'Transporte', 'Moradia', 'Contas de consumo',
  'Saúde', 'Lazer', 'Assinaturas', 'Educação',
  'Internet & Telefone', 'Cartão de crédito', 'Pessoal', 'Outros',
];
// Categorias de entrada (mesmos nomes que o interpretar() usa).
const CATEGORIAS_ENTRADA = ['Salário', 'Pró-labore', 'Freelance / Extra', 'Vendas / Negócio', 'Investimentos / Dividendos', 'Outros'];
const CAT_ENTRADA_CURTA = {
  'Freelance / Extra': 'Freela',
  'Vendas / Negócio': 'Vendas',
  'Investimentos / Dividendos': 'Investim.',
};
const CAT_CURTA = {
  'Contas de consumo': 'Contas',
  'Internet & Telefone': 'Internet',
  'Cartão de crédito': 'Cartão',
};

// Palavra-chave → categoria (o primeiro que bater vence).
const PALAVRAS = [
  [/mercad|supermerc|ifood|restaur|lanche|padaria|almo[cç]o|jantar|caf[eé]|pizza|a[cç]ougue|feira/, 'Alimentação'],
  [/uber|99|gasolin|combust|[oô]nibus|metr[oô]|estaciona|ped[aá]gio|carro|moto|oficina|ipva/, 'Transporte'],
  [/aluguel|condom[ií]nio|iptu|casa|reforma|m[oó]vel|moveis/, 'Moradia'],
  [/luz|energia|[aá]gua|g[aá]s\b|enel|cagece|sabesp/, 'Contas de consumo'],
  [/internet|celular|telefone|claro|vivo|\btim\b|\boi\b/, 'Internet & Telefone'],
  [/farm[aá]cia|rem[eé]dio|m[eé]dic|consulta|exame|plano de sa[uú]de|dentista|psic/, 'Saúde'],
  [/netflix|spotify|youtube|prime|disney|hbo|assinatura|icloud|google one|chatgpt|claude/, 'Assinaturas'],
  [/curso|livro|faculdade|escola|mensalidade|udemy|alura/, 'Educação'],
  [/cinema|show|viagem|bar\b|cerveja|passeio|jogo|lazer/, 'Lazer'],
  [/academia|roupa|cabel|barbear|presente|pessoal/, 'Pessoal'],
  [/fatura|cart[aã]o/, 'Cartão de crédito'],
];

function botToken() {
  return String(process.env.TRIFORCE_TELEGRAM_BOT_TOKEN || '').trim();
}
export function botUsername() {
  return String(process.env.TRIFORCE_TELEGRAM_BOT_USERNAME || '').trim().replace(/^@/, '');
}
function webhookSecret() {
  return String(process.env.TRIFORCE_TELEGRAM_WEBHOOK_SECRET || '').trim();
}

// ── Vínculo chat ↔ usuário do Triforce ─────────────────────
export const schemaTelegram = (async () => {
  try {
    await alinhamentoPool.query(`
      CREATE TABLE IF NOT EXISTS aln_telegram (
        owner_email VARCHAR(255) PRIMARY KEY,
        chat_id VARCHAR(40) UNIQUE,
        codigo VARCHAR(16),
        codigo_expira TIMESTAMPTZ,
        vinculado_em TIMESTAMPTZ,
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_telegram_codigo ON aln_telegram(codigo);
    `);
  } catch (err) {
    console.error('[Triforce Telegram] Erro ao criar tabela:', err.message);
  }
})();

export async function gerarCodigo(owner) {
  await schemaTelegram;
  const codigo = crypto.randomBytes(5).toString('hex').toUpperCase(); // 10 caracteres
  await alinhamentoPool.query(
    `INSERT INTO aln_telegram (owner_email, codigo, codigo_expira, updated_at) VALUES ($1, $2, NOW() + INTERVAL '30 minutes', NOW())
     ON CONFLICT (owner_email) DO UPDATE SET codigo = EXCLUDED.codigo, codigo_expira = EXCLUDED.codigo_expira, updated_at = NOW()`,
    [owner, codigo]
  );
  const user = botUsername();
  return { codigo, link: user ? `https://t.me/${user}?start=${codigo}` : null, bot: user || null };
}

export async function statusVinculo(owner) {
  await schemaTelegram;
  const r = await alinhamentoPool.query('SELECT chat_id, vinculado_em FROM aln_telegram WHERE owner_email = $1', [owner]);
  return {
    ativo: !!botToken(),
    bot: botUsername() || null,
    vinculado: !!r.rows[0]?.chat_id,
    vinculadoEm: r.rows[0]?.vinculado_em || null,
  };
}

export async function desvincular(owner) {
  await schemaTelegram;
  await alinhamentoPool.query('UPDATE aln_telegram SET chat_id = NULL, vinculado_em = NULL, updated_at = NOW() WHERE owner_email = $1', [owner]);
}

async function ownerDoChat(chatId) {
  await schemaTelegram;
  const r = await alinhamentoPool.query('SELECT owner_email FROM aln_telegram WHERE chat_id = $1', [String(chatId)]);
  return r.rows[0]?.owner_email || null;
}

async function vincularPorCodigo(chatId, codigo) {
  await schemaTelegram;
  const r = await alinhamentoPool.query(
    `SELECT owner_email FROM aln_telegram WHERE codigo = $1 AND codigo_expira > NOW()`,
    [String(codigo || '').trim().toUpperCase()]
  );
  const owner = r.rows[0]?.owner_email;
  if (!owner) return null;
  // Um chat só pode estar ligado a um usuário.
  await alinhamentoPool.query('UPDATE aln_telegram SET chat_id = NULL WHERE chat_id = $1 AND owner_email <> $2', [String(chatId), owner]);
  await alinhamentoPool.query(
    `UPDATE aln_telegram SET chat_id = $1, codigo = NULL, codigo_expira = NULL, vinculado_em = NOW(), updated_at = NOW() WHERE owner_email = $2`,
    [String(chatId), owner]
  );
  return owner;
}

// ── Telegram API ───────────────────────────────────────────
async function tg(method, payload) {
  const token = botToken();
  if (!token) return null;
  const res = await fetch(`https://api.telegram.org/bot${token}/${method}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload),
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok || data.ok === false) {
    console.warn(`[Triforce Telegram] ${method} falhou: ${res.status} ${JSON.stringify(data)}`);
    return null;
  }
  return data.result || data;
}

const enviar = (chatId, text, extra = {}) => tg('sendMessage', { chat_id: chatId, text, disable_web_page_preview: true, ...extra });

// Chama as mutations do financeiro como o próprio usuário (JWT curto, só em memória).
function reqDe(owner) {
  const token = jwt.sign({ email: owner }, JWT_SECRET, { expiresIn: '2m' });
  return { headers: { authorization: `Bearer ${token}` }, body: {} };
}

// ── Datas e parsing ────────────────────────────────────────
function hoje() {
  return new Date().toLocaleDateString('en-CA', { timeZone: TZ });
}
function proximoDia(dia) {
  const [y, m, d] = hoje().split('-').map(Number);
  const alvo = Math.min(Math.max(1, dia), 28);
  const ano = d > alvo && m === 12 ? y + 1 : y;
  const mes = d > alvo ? (m % 12) + 1 : m;
  return `${ano}-${String(mes).padStart(2, '0')}-${String(alvo).padStart(2, '0')}`;
}
const brl = (v) => `R$ ${Number(v || 0).toLocaleString('pt-BR', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
const fold = (t) => String(t || '').normalize('NFD').replace(/\p{M}/gu, '').toLowerCase();

function numeroBr(s) {
  // 1.234,56 · 1234,56 · 1234.56 · 85
  let t = String(s).replace(/[^\d.,]/g, '');
  if (t.includes(',')) t = t.replace(/\./g, '').replace(',', '.');
  else if ((t.match(/\./g) || []).length > 1 || /\.\d{3}$/.test(t)) t = t.replace(/\./g, '');
  const n = Number(t);
  return Number.isFinite(n) ? n : null;
}

export function interpretar(raw) {
  const texto = String(raw || '').trim();
  const f = fold(texto);
  const tags = [...f.matchAll(/#([a-z0-9_]+)/g)].map((m) => m[1]);
  let recorrencia = 'unica';
  if (tags.includes('mensal') || /\bmensal\b|todo mes/.test(f)) recorrencia = 'mensal';
  if (tags.includes('semanal')) recorrencia = 'semanal';
  if (tags.includes('anual')) recorrencia = 'anual';
  const aPagar = tags.some((t) => ['apagar', 'pendente', 'aberto', 'naopago', 'previsto', 'areceber'].includes(t));
  const cartao = tags.includes('cartao') || tags.includes('credito');
  const parc = f.match(/\b(\d{1,3})\s*x\b/);
  const diaM = f.match(/\bdia\s+(\d{1,2})\b/);

  // Valor: o último número com cara de dinheiro (ignora "12x" e "dia 10").
  const semRuido = texto.replace(/\b\d{1,3}\s*x\b/gi, ' ').replace(/\bdia\s+\d{1,2}\b/gi, ' ');
  const nums = [...semRuido.matchAll(/(?:r\$\s*)?(\d{1,3}(?:\.\d{3})+(?:,\d{1,2})?|\d+(?:[.,]\d{1,2})?)/gi)].map((m) => m[1]);
  const valorTotal = nums.length ? numeroBr(nums[nums.length - 1]) : null;

  const ehEntrada =
    texto.startsWith('+') ||
    tags.some((t) => ['entrada', 'receita', 'ganho', 'salario', 'renda', 'recebido'].includes(t)) ||
    /\b(recebi|ganhei|salario|salário|prolabore|pró-labore|freela|freelance|dividendo|dividendos|rendimento|comissao|comissão)\b/i.test(f);

  let descFinal = semRuido
    .replace(/^[+\s]+/, '')
    .replace(/#[^\s#]+/g, ' ')
    .replace(/(?:r\$\s*)?(\d{1,3}(?:\.\d{3})+(?:,\d{1,2})?|\d+(?:[.,]\d{1,2})?)/gi, ' ')
    .replace(/\b(reais|real|rs|recebi|ganhei)\b/gi, ' ')
    .replace(/\s{2,}/g, ' ')
    .trim()
    .slice(0, 120);

  let categoria = 'Outros';
  if (ehEntrada) {
    if (!descFinal) descFinal = 'Entrada';
    if (/salario|salário/i.test(f)) categoria = 'Salário';
    else if (/prolabore|pró-labore/i.test(f)) categoria = 'Pró-labore';
    else if (/freela|extra|bico/i.test(f)) categoria = 'Freelance / Extra';
    else if (/venda|comiss/i.test(f)) categoria = 'Vendas / Negócio';
    else if (/divid|invest|rendim/i.test(f)) categoria = 'Investimentos / Dividendos';
  } else {
    const cat = CATEGORIAS.find((c) => tags.includes(fold(c).replace(/[^a-z]/g, '')));
    if (cat) categoria = cat;
    else for (const [re, c] of PALAVRAS) if (re.test(fold(descFinal))) { categoria = c; break; }
  }

  const totalParcelas = parc ? Math.max(2, Number(parc[1])) : null;
  return {
    ehEntrada,
    descricao: descFinal ? descFinal[0].toUpperCase() + descFinal.slice(1) : '',
    valorTotal,
    // Parcelado: o valor digitado é o total; cada parcela = total ÷ parcelas.
    valor: valorTotal && totalParcelas ? Math.round((valorTotal / totalParcelas) * 100) / 100 : valorTotal,
    totalParcelas,
    recorrencia: totalParcelas ? 'mensal' : recorrencia,
    vencimento: diaM ? proximoDia(Number(diaM[1])) : hoje(),
    pago: !aPagar,
    cartao,
    categoria,
  };
}

// ── Card + botões ──────────────────────────────────────────
async function carregar(owner, id) {
  const r = await financeiroPool.query(
    `SELECT e.id, e.descricao, e.categoria, e.valor_mensal::float8 AS valor, e.recorrencia, e.parcelado, e.total_parcelas,
            e.incluso_cartao, e.proximo_vencimento::text AS proximo, e.data_vencimento::text AS vencimento,
            (SELECT COUNT(*)::int FROM fin_expense_payments p WHERE p.expense_id = e.id) AS pagamentos
       FROM fin_expenses e WHERE e.id = $1 AND e.owner_email = $2`,
    [id, owner]
  );
  return r.rows[0] || null;
}

function card(s, { removida = false } = {}) {
  if (removida) return '🗑 Saída removida.';
  const freq = { unica: 'única', mensal: 'mensal', semanal: 'semanal', anual: 'anual' }[s.recorrencia] || s.recorrencia;
  const venc = (s.proximo || s.vencimento || '').split('-').reverse().join('/');
  return [
    '💸 Saída lançada no Triforce',
    `${s.descricao} · ${brl(s.valor)}${s.parcelado ? ` × ${s.total_parcelas}` : ''}`,
    `Categoria: ${s.categoria}`,
    `Frequência: ${freq}${s.incluso_cartao ? ' · 💳 cartão' : ''}`,
    s.pagamentos > 0 ? '✅ Paga' : `⏳ A pagar${venc ? ` · vence ${venc}` : ''}`,
    '',
    'Ajuste nos botões, se precisar.',
  ].join('\n');
}

function teclado(s) {
  const id = s.id;
  const cats = CATEGORIAS.map((c, i) => ({
    text: `${s.categoria === c ? '• ' : ''}${CAT_CURTA[c] || c}`,
    callback_data: `c:${i}:${id}`,
  }));
  const linhas = [];
  for (let i = 0; i < cats.length; i += 3) linhas.push(cats.slice(i, i + 3));
  linhas.push([
    { text: `${s.recorrencia === 'unica' ? '• ' : ''}Única`, callback_data: `f:u:${id}` },
    { text: `${s.recorrencia === 'mensal' ? '• ' : ''}Mensal`, callback_data: `f:m:${id}` },
  ]);
  linhas.push([
    { text: `${s.pagamentos > 0 ? '• ' : ''}✅ Paga`, callback_data: `s:p:${id}` },
    { text: `${s.pagamentos > 0 ? '' : '• '}⏳ A pagar`, callback_data: `s:a:${id}` },
  ]);
  linhas.push([{ text: '🗑 Desfazer', callback_data: `x:_:${id}` }]);
  return { inline_keyboard: linhas };
}

async function carregarEntrada(owner, id) {
  const r = await financeiroPool.query(
    `SELECT id, descricao, categoria, valor::float8 AS valor, data::text AS data, recebido, recorrencia
       FROM fin_incomes WHERE id = $1 AND owner_email = $2`,
    [id, owner]
  );
  return r.rows[0] || null;
}

function cardEntrada(e, { removida = false } = {}) {
  if (removida) return '🗑 Entrada removida.';
  return [
    '💵 Entrada lançada no Triforce',
    `${e.descricao} · ${brl(e.valor)}`,
    `Categoria: ${e.categoria}`,
    `Frequência: ${e.recorrencia === 'mensal' ? 'mensal' : 'única'}`,
    e.recebido ? `✅ Recebida em ${e.data.split('-').reverse().join('/')}` : `⏳ Prevista para ${e.data.split('-').reverse().join('/')}`,
    '',
    'Ajuste nos botões, se precisar.',
  ].join('\n');
}

function tecladoEntrada(e) {
  const id = e.id;
  const cats = CATEGORIAS_ENTRADA.map((c, i) => ({
    text: `${e.categoria === c ? '• ' : ''}${CAT_ENTRADA_CURTA[c] || c}`,
    callback_data: `ec:${i}:${id}`,
  }));
  return {
    inline_keyboard: [
      cats.slice(0, 3),
      cats.slice(3, 6),
      [
        { text: `${e.recorrencia === 'mensal' ? '' : '• '}Única`, callback_data: `ef:u:${id}` },
        { text: `${e.recorrencia === 'mensal' ? '• ' : ''}Mensal`, callback_data: `ef:m:${id}` },
      ],
      [
        { text: `${e.recebido ? '• ' : ''}✅ Recebida`, callback_data: `es:r:${id}` },
        { text: `${e.recebido ? '' : '• '}⏳ Prevista`, callback_data: `es:p:${id}` },
      ],
      [{ text: '🗑 Desfazer', callback_data: `ex:_:${id}` }],
    ],
  };
}

async function resumoMes(owner) {
  const ini = `${hoje().slice(0, 7)}-01`;
  const [pagos, abertos, entradas] = await Promise.all([
    financeiroPool.query(
      `SELECT COALESCE(SUM(valor), 0)::float8 AS total, COUNT(*)::int AS n FROM fin_expense_payments
        WHERE owner_email = $1 AND pago_em >= $2::date`,
      [owner, ini]
    ),
    financeiroPool.query(
      `SELECT descricao, valor_mensal::float8 AS valor, proximo_vencimento::text AS venc FROM fin_expenses
        WHERE owner_email = $1 AND proximo_vencimento IS NOT NULL AND proximo_vencimento <= ($2::date + INTERVAL '1 month' - INTERVAL '1 day')
        ORDER BY proximo_vencimento LIMIT 10`,
      [owner, ini]
    ),
    financeiroPool.query(
      `SELECT COALESCE(SUM(valor) FILTER (WHERE recebido), 0)::float8 AS recebido,
              COALESCE(SUM(valor) FILTER (WHERE NOT recebido), 0)::float8 AS previsto
         FROM fin_incomes WHERE owner_email = $1 AND data >= $2::date AND data < ($2::date + INTERVAL '1 month')`,
      [owner, ini]
    ),
  ]);
  const p = pagos.rows[0];
  const e = entradas.rows[0];
  const linhas = [
    `📊 Este mês`,
    `💵 Entradas: ${brl(e.recebido)} recebidas${e.previsto ? ` · ${brl(e.previsto)} previstas` : ''}`,
    `💸 Saídas: ${brl(p.total)} pagas em ${p.n} pagamento(s)`,
    `= Saldo do mês: ${brl(e.recebido - p.total)}`,
  ];
  if (abertos.rows.length) {
    linhas.push('', '⏳ A pagar até o fim do mês:');
    for (const a of abertos.rows) linhas.push(`• ${a.venc.split('-').reverse().slice(0, 2).join('/')} ${a.descricao} · ${brl(a.valor)}`);
  }
  return linhas.join('\n');
}

const AJUDA = [
  '⚡ Triforce · Tarefas, Vision Board e Finanças',
  '',
  '⚔️ Para criar uma TAREFA VITAL:',
  '• Tarefa: Gravar vídeo de vendas #hoje #alta',
  '• /tarefa Revisar proposta comercial amanhã #vital3',
  '• Fazer: Reunião de alinhamento #reuniao',
  '',
  '✨ Para criar uma NOVA VISÃO (Vision Board):',
  '• Visão: Civic G10 Touring na garagem',
  '• /visao Casa moderna com escritório #grandesonho',
  '• Envie uma FOTO com legenda para já salvar com imagem de capa',
  '',
  '💸 Para lançar uma SAÍDA / CONTA:',
  '• Mercado 85,90',
  '• Aluguel 1.200 #mensal dia 10 #apagar',
  '• Notebook 3600 12x #cartao',
  '',
  '💵 Para lançar uma ENTRADA / RECEITA:',
  '• + Salário 3.500 #mensal',
  '• + Freelance 800',
  '',
  'Tags: #tarefa #vital3 #hoje #amanha · #visao #sonho · #mensal #apagar #cartao',
  'Comandos: /tarefa <título> · /visao <título> · /resumo (mês) · /help',
].join('\n');

// ── Tarefas Vitais pelo Telegram ───────────────────────────
const TIPOS_TAREFA_TG = [
  { key: 'tarefa', label: '✅ Tarefa' },
  { key: 'conteudo', label: '🎬 Conteúdo' },
  { key: 'reuniao', label: '📅 Reunião' },
  { key: 'sprint', label: '🏃 Sprint' },
  { key: 'consultoria', label: '🤝 Consultoria' },
  { key: 'estudo', label: '📚 Estudo' },
  { key: 'operacional', label: '⚙️ Operacional' },
  { key: 'pessoal', label: '🌱 Pessoal' },
];
const PRIOS_TAREFA_TG = [
  { key: 'alta', label: '🔴 Alta' },
  { key: 'media', label: '🟡 Média' },
  { key: 'baixa', label: '🟢 Baixa' },
];

function amanha() {
  const d = new Date(`${hoje()}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + 1);
  return d.toISOString().slice(0, 10);
}

export function ehComandoTarefa(raw) {
  const texto = String(raw || '').trim();
  const f = fold(texto);
  if (/^\/(tarefa|tarefas|task|vital|acao|todo)\b/i.test(f)) return true;
  if (/^(nova\s+tarefa|tarefa\s+vital|tarefa|task|fazer|todo|a[cç][aã]o)\s*[:\-–]/i.test(f)) return true;
  if (/^(?:-\s*)?\[\s*\]\s+\S/.test(texto)) return true;
  if (/#(tarefa|task|vital|vital3|top3|conteudo|reuniao|sprint|consultoria|estudo|operacional|pessoal)\b/i.test(f)) return true;
  return false;
}

export function interpretarTarefa(raw) {
  const texto = String(raw || '').trim();
  const f = fold(texto);

  let prioridade = 'alta';
  if (/#baixa\b/i.test(f)) prioridade = 'baixa';
  else if (/#media\b/i.test(f)) prioridade = 'media';

  const top3 = /#(vital3|top3)\b/i.test(f);

  let tipoTarefa = 'tarefa';
  if (/#conteudo\b|\b(gravar|roteiro|video|reels|post|carrossel|short|live)\b/.test(f)) tipoTarefa = 'conteudo';
  else if (/#reuniao\b|\b(reuniao|call|alinhamento)\b/.test(f)) tipoTarefa = 'reuniao';
  else if (/#sprint\b|\bsprint\b/.test(f)) tipoTarefa = 'sprint';
  else if (/#consultoria\b|\bconsultoria\b/.test(f)) tipoTarefa = 'consultoria';
  else if (/#estudo\b|\b(estudar|curso|livro|aula)\b/.test(f)) tipoTarefa = 'estudo';
  else if (/#operacional\b|\boperacional\b/.test(f)) tipoTarefa = 'operacional';
  else if (/#pessoal\b|\bpessoal\b/.test(f)) tipoTarefa = 'pessoal';

  let dataPrevista = hoje();
  const mDataBr = texto.match(/\b(\d{1,2})\/(\d{1,2})(?:\/(\d{4}))?\b/);
  const mDataIso = texto.match(/\b(20\d{2})-(\d{2})-(\d{2})\b/);
  if (/#amanha\b|\bamanh[aã]\b/i.test(f)) {
    dataPrevista = amanha();
  } else if (mDataIso) {
    dataPrevista = `${mDataIso[1]}-${mDataIso[2]}-${mDataIso[3]}`;
  } else if (mDataBr) {
    const ano = mDataBr[3] || hoje().slice(0, 4);
    dataPrevista = `${ano}-${mDataBr[2].padStart(2, '0')}-${mDataBr[1].padStart(2, '0')}`;
  } else if (/#semprazo\b/i.test(f)) {
    dataPrevista = null;
  }

  let tempoEsperado = null;
  const mMin = texto.match(/\b(\d{1,3})\s*(?:min|minutos|m)\b/i);
  const mHora = texto.match(/\b(\d{1,2})\s*h(?:(\d{1,2}))?\b/i);
  if (mMin) tempoEsperado = Number(mMin[1]);
  else if (mHora) tempoEsperado = Number(mHora[1]) * 60 + (mHora[2] ? Number(mHora[2]) : 0);

  const limpo = texto
    .replace(/^\/(tarefa|tarefas|task|vital|acao|todo)(?:@\w+)?\s*/i, '')
    .replace(/^(nova\s+tarefa|tarefa\s+vital|tarefa|task|fazer|todo|a[cç][aã]o)\s*[:\-–]?\s*/i, '')
    .replace(/^(?:-\s*)?\[\s*\]\s*/, '')
    .replace(/#(tarefa|task|vital|vital3|top3|conteudo|reuniao|sprint|consultoria|estudo|operacional|pessoal|alta|media|baixa|hoje|amanha|semprazo)\b/gi, '')
    .replace(/\s{2,}/g, ' ')
    .trim();

  let titulo = limpo;
  let notaRapida = null;
  const linhas = limpo.split(/\r?\n/).map((l) => l.trim()).filter(Boolean);
  if (linhas.length > 1) {
    titulo = linhas[0];
    notaRapida = linhas.slice(1).join('\n');
  } else {
    const partes = limpo.split(/\s+(?:\||—|--)\s+/);
    if (partes.length > 1) {
      titulo = partes[0].trim();
      notaRapida = partes.slice(1).join(' — ').trim();
    }
  }
  titulo = titulo.slice(0, 200).trim();

  return { titulo, notaRapida, prioridade, tipoTarefa, dataPrevista, top3, tempoEsperado };
}

async function carregarTarefa(owner, id) {
  const r = await alinhamentoPool.query(
    `SELECT id, titulo, vital, top3, prioridade, tipo_tarefa, status,
            data_prevista::text AS data_prevista, feita_em::text AS feita_em,
            tempo_esperado, nota_rapida
       FROM aln_tasks WHERE id = $1 AND owner_email = $2 LIMIT 1`,
    [id, owner]
  );
  return r.rows[0] || null;
}

function cardTarefa(t, { removida = false } = {}) {
  if (removida) return '🗑 Tarefa removida de Tarefas Vitais.';
  const tipoObj = TIPOS_TAREFA_TG.find((x) => x.key === (t.tipo_tarefa || 'tarefa')) || TIPOS_TAREFA_TG[0];
  const prioObj = PRIOS_TAREFA_TG.find((x) => x.key === (t.prioridade || 'alta')) || PRIOS_TAREFA_TG[0];
  const prazo = t.data_prevista ? t.data_prevista.slice(0, 10).split('-').reverse().join('/') : 'Sem prazo';
  const linhas = [
    t.feita_em ? '✅ Tarefa Vital concluída!' : '⚔️ Nova Tarefa Vital criada no Triforce!',
    `${t.top3 ? '⭐ ' : ''}${t.titulo}`,
    `Tipo: ${tipoObj.label} · Prioridade: ${prioObj.label}`,
    `📅 Prazo: ${prazo}${t.tempo_esperado ? ` · ⏱️ ${t.tempo_esperado} min` : ''}${t.top3 ? ' · ⭐ Vital 3' : ''}`,
  ];
  if (t.nota_rapida) {
    linhas.push('', `📝 ${t.nota_rapida}`);
  }
  linhas.push('', 'Ajuste nos botões abaixo:');
  return linhas.join('\n');
}

function tecladoTarefa(t) {
  const id = t.id;
  const priosRow = PRIOS_TAREFA_TG.map((p) => ({
    text: `${(t.prioridade || 'alta') === p.key ? '• ' : ''}${p.label}`,
    callback_data: `tp:${p.key}:${id}`,
  }));
  const tipos = TIPOS_TAREFA_TG.map((tp, i) => ({
    text: `${(t.tipo_tarefa || 'tarefa') === tp.key ? '• ' : ''}${tp.label}`,
    callback_data: `tt:${i}:${id}`,
  }));
  const hj = hoje();
  const am = amanha();
  const prazoAtual = t.data_prevista ? t.data_prevista.slice(0, 10) : null;
  return {
    inline_keyboard: [
      priosRow,
      tipos.slice(0, 3),
      tipos.slice(3, 6),
      tipos.slice(6, 8),
      [
        { text: `${prazoAtual === hj ? '• ' : ''}📅 Hoje`, callback_data: `td:h:${id}` },
        { text: `${prazoAtual === am ? '• ' : ''}📅 Amanhã`, callback_data: `td:a:${id}` },
        { text: `${t.top3 ? '• ' : ''}⭐ Vital 3`, callback_data: `tv:${t.top3 ? '0' : '1'}:${id}` },
      ],
      [
        {
          text: t.feita_em ? '↩️ Reabrir' : '✅ Concluir',
          callback_data: `ts:${t.feita_em ? 'a' : 'f'}:${id}`,
        },
        { text: '🗑 Desfazer', callback_data: `tx:_:${id}` },
      ],
    ],
  };
}

async function onCallbackTarefa(q, { tipo, valor, id, owner, req, chatId, responder }) {
  try {
    if (tipo === 'tx') {
      await alinhamentoIdentidadeMutations['alinhamento:removeRegistro'](req, { tipo: 'tarefa', id });
      await responder('Tarefa removida');
      return tg('editMessageText', {
        chat_id: chatId,
        message_id: q.message.message_id,
        text: cardTarefa(null, { removida: true }),
      });
    }
    if (tipo === 'tp' && PRIOS_TAREFA_TG.some((p) => p.key === valor)) {
      await alinhamentoIdentidadeMutations['alinhamento:updateRegistro'](req, {
        tipo: 'tarefa',
        id,
        prioridade: valor,
      });
    } else if (tipo === 'tt' && TIPOS_TAREFA_TG[Number(valor)]) {
      await alinhamentoIdentidadeMutations['alinhamento:updateRegistro'](req, {
        tipo: 'tarefa',
        id,
        tipoTarefa: TIPOS_TAREFA_TG[Number(valor)].key,
      });
    } else if (tipo === 'td') {
      await alinhamentoIdentidadeMutations['alinhamento:updateRegistro'](req, {
        tipo: 'tarefa',
        id,
        dataPrevista: valor === 'a' ? amanha() : hoje(),
      });
    } else if (tipo === 'tv') {
      await alinhamentoIdentidadeMutations['alinhamento:updateRegistro'](req, {
        tipo: 'tarefa',
        id,
        top3: valor === '1',
      });
    } else if (tipo === 'ts') {
      await alinhamentoIdentidadeMutations['alinhamento:marcarHoje'](req, {
        taskId: id,
        feito: valor === 'f',
      });
    }
    const t = await carregarTarefa(owner, id);
    if (!t) return responder('Tarefa não encontrada');
    await responder('Atualizado');
    await tg('editMessageText', {
      chat_id: chatId,
      message_id: q.message.message_id,
      text: cardTarefa(t),
      disable_web_page_preview: true,
      reply_markup: tecladoTarefa(t),
    });
  } catch (err) {
    await responder(`Erro: ${String(err.message).slice(0, 150)}`);
  }
}

// ── Vision Board (Visões pelo Telegram) ────────────────────
const CATEGORIAS_VISAO = [
  'Conquista material',
  'Profissional',
  'Saúde & Energia',
  'Relacionamentos',
  'Liberdade & Estilo de Vida',
  'Família',
];
const CAT_VISAO_CURTA = {
  'Conquista material': '🏆 Material',
  'Profissional': '💼 Profissional',
  'Saúde & Energia': '💪 Saúde',
  'Relacionamentos': '❤️ Relações',
  'Liberdade & Estilo de Vida': '🌍 Liberdade',
  'Família': '🏡 Família',
};
const TIPOS_VISAO = [
  { key: 'id_pessoal', label: '🧬 Identidade' },
  { key: 'pilar', label: '🌍 Estilo de Vida' },
  { key: 'grande_sonho', label: '🚀 Grande Sonho' },
];
const PRIOS_VISAO = ['Alta', 'Média', 'Baixa'];
const ultimaVisaoPorChat = new Map();

export function ehComandoVisao(raw, { temFoto = false } = {}) {
  const texto = String(raw || '').trim();
  const f = fold(texto);
  if (/^\/(visao|visoes|vision|sonho|grandesonho)\b/i.test(f)) return true;
  if (/^(nova\s+visao|visao\s+de\s+futuro|minha\s+visao|visao|vision\s*board|grande\s+sonho|sonho|estilo\s+de\s+vida|identidade)\s*[:\-–]/i.test(f)) return true;
  if (/#(visao|vision|visionboard|sonho|grandesonho|estilodevida|identidade)\b/i.test(f)) return true;
  if (/tipo\s+de\s+vis[aã]o\s*:/i.test(texto) && /t[ií]tulo\s*:/i.test(texto)) return true;
  if (temFoto && texto) {
    // Se enviou foto com legenda e não parece lançamento financeiro com valor numérico explícito, trata como visão
    const p = interpretar(texto);
    if (!p.valor || p.valor <= 0) return true;
  }
  return false;
}

export function interpretarVisao(raw) {
  const texto = String(raw || '').trim();
  const f = fold(texto);

  // Suporte ao bloco estruturado do botão "Copiar prompt IA" da tela de Vision Board
  if (/tipo\s+de\s+vis[aã]o\s*:/i.test(texto) || (/t[ií]tulo\s*:/i.test(texto) && /descri[cç][aã]o/i.test(texto))) {
    const campo = (re) => {
      const m = texto.match(re);
      return m ? m[1].trim() : '';
    };
    const tipoRaw = fold(campo(/tipo\s+de\s+vis[aã]o\s*:\s*([^\n]+)/i));
    let tipo = 'grande_sonho';
    if (tipoRaw.includes('identidade')) tipo = 'id_pessoal';
    else if (tipoRaw.includes('estilo') || tipoRaw.includes('pilar')) tipo = 'pilar';

    const titulo = campo(/t[ií]tulo\s*:\s*([^\n]+)/i) || 'Nova visão';
    const descMatch = texto.match(/descri[cç][aã]o(?:\s+v[ií]vida)?\s*:\s*([\s\S]+?)(?=\n\s*(?:categoria|pilar|prioridade|data\s+alvo|[ií]cone)\s*:|$)/i);
    const descricaoVivida = descMatch ? descMatch[1].trim() : '';
    const categoria = campo(/categoria\s*:\s*([^\n]+)/i) || 'Conquista material';
    const pilar = campo(/pilar(?:\s+de\s+vida)?\s*:\s*([^\n]+)/i) || 'Desenvolvimento Pessoal';
    const prioRaw = fold(campo(/prioridade\s*:\s*([^\n]+)/i));
    const prioridade = prioRaw.includes('alta') ? 'Alta' : prioRaw.includes('baixa') ? 'Baixa' : 'Média';
    const icone = campo(/[ií]cone(?:\s+sugerido)?\s*:\s*([^\n]+)/i) || (tipo === 'id_pessoal' ? '🧬' : tipo === 'pilar' ? '🌍' : '🚀');

    let dataAlvo = null;
    const alvoRaw = campo(/data\s+alvo(?:\s+sugerida)?\s*:\s*([^\n]+)/i);
    const mIso = alvoRaw.match(/^(\d{4})-(\d{2})-(\d{2})/);
    const mBr = alvoRaw.match(/^(\d{1,2})\/(\d{1,2})\/(\d{4})/);
    if (mIso) dataAlvo = `${mIso[1]}-${mIso[2]}-${mIso[3]}`;
    else if (mBr) dataAlvo = `${mBr[3]}-${mBr[2].padStart(2, '0')}-${mBr[1].padStart(2, '0')}`;

    return { titulo, descricaoVivida, tipo, categoria, pilar, prioridade, icone, dataAlvo };
  }

  let tipo = 'grande_sonho';
  if (/#identidade\b|^identidade\s*[:\-–]/i.test(f)) tipo = 'id_pessoal';
  else if (/#estilodevida\b|^estilo\s+de\s+vida\s*[:\-–]/i.test(f)) tipo = 'pilar';

  let prioridade = 'Alta';
  if (/#baixa\b/i.test(f)) prioridade = 'Baixa';
  else if (/#media\b/i.test(f)) prioridade = 'Média';

  let dataAlvo = null;
  const mDataBr = texto.match(/\b(\d{1,2})\/(\d{1,2})\/(\d{4})\b/);
  const mDataIso = texto.match(/\b(20\d{2})-(\d{2})-(\d{2})\b/);
  const mAno = texto.match(/\b(?:ate|até|em|alvo)\s+(20\d{2})\b/i);
  if (mDataBr) dataAlvo = `${mDataBr[3]}-${mDataBr[2].padStart(2, '0')}-${mDataBr[1].padStart(2, '0')}`;
  else if (mDataIso) dataAlvo = `${mDataIso[1]}-${mDataIso[2]}-${mDataIso[3]}`;
  else if (mAno) dataAlvo = `${mAno[1]}-12-31`;

  let limpo = texto
    .replace(/^\/(visao|visoes|vision|sonho|grandesonho)(?:@\w+)?\s*/i, '')
    .replace(/^(nova\s+vis[aã]o|vis[aã]o\s+de\s+futuro|minha\s+vis[aã]o|vis[aã]o|vision\s*board|grande\s+sonho|sonho|estilo\s+de\s+vida|identidade)\s*[:\-–]?\s*/i, '')
    .replace(/#(visao|vision|visionboard|sonho|grandesonho|estilodevida|identidade|alta|media|baixa)\b/gi, '')
    .trim();

  // Separa título e descrição vívida por quebra de linha ou " | " ou " — "
  let titulo = limpo;
  let descricaoVivida = '';
  const linhas = limpo.split(/\r?\n/).map((l) => l.trim()).filter(Boolean);
  if (linhas.length > 1) {
    titulo = linhas[0];
    descricaoVivida = linhas.slice(1).join('\n');
  } else {
    const partes = limpo.split(/\s+(?:\||—|--)\s+/);
    if (partes.length > 1) {
      titulo = partes[0].trim();
      descricaoVivida = partes.slice(1).join(' — ').trim();
    }
  }
  titulo = titulo.slice(0, 140).trim();

  const ft = fold(`${titulo} ${descricaoVivida}`);
  let categoria = 'Conquista material';
  let pilar = 'Desenvolvimento Pessoal';
  let icone = tipo === 'id_pessoal' ? '🧬' : tipo === 'pilar' ? '🌍' : '🚀';

  if (/carro|civic|moto|mt-?07|casa|apartamento|mansao|imovel|setup|macbook|iphone|relogio|garagem/.test(ft)) {
    categoria = 'Conquista material';
    if (/carro|civic|garagem/.test(ft)) icone = '🚗';
    else if (/moto|mt-?07/.test(ft)) icone = '🏍️';
    else if (/casa|apartamento|mansao|imovel/.test(ft)) icone = '🏡';
    else icone = '🏆';
  } else if (/saas|empresa|negocio|faturamento|carreira|imp[eé]rio|trabalho|cliente|renda|invest/.test(ft)) {
    categoria = 'Profissional';
    pilar = 'Finanças';
    icone = '💼';
  } else if (/saude|shape|treino|academia|corrida|energia|sono|corpo|alimenta/.test(ft)) {
    categoria = 'Saúde & Energia';
    pilar = 'Saúde & Energia';
    icone = '💪';
  } else if (/viagem|viajar|mundo|liberdade|praia|nomade|rotina|manha/.test(ft)) {
    categoria = 'Liberdade & Estilo de Vida';
    pilar = 'Espiritualidade';
    icone = '✈️';
  } else if (/familia|filho|casamento|esposa|marido|pais|lar/.test(ft)) {
    categoria = 'Família';
    pilar = 'Relacionamentos';
    icone = '❤️';
  }

  return { titulo, descricaoVivida, tipo, categoria, pilar, prioridade, icone, dataAlvo };
}

async function baixarFotoTelegram(msg) {
  const token = botToken();
  if (!token) return null;
  const photos = Array.isArray(msg.photo) ? msg.photo : [];
  const docImg = msg.document && String(msg.document.mime_type || '').startsWith('image/') ? msg.document : null;
  const fileId = photos.length ? photos[photos.length - 1].file_id : docImg?.file_id;
  if (!fileId) return null;

  const info = await tg('getFile', { file_id: fileId });
  const filePath = info?.file_path;
  if (!filePath) return null;

  const res = await fetch(`https://api.telegram.org/file/bot${token}/${filePath}`);
  if (!res.ok) return null;
  const buffer = Buffer.from(await res.arrayBuffer());
  const ext = (path.extname(filePath) || '.jpg').toLowerCase().replace(/[^a-z0-9.]/g, '') || '.jpg';
  const storageId = `visao_${Date.now()}_${Math.random().toString(36).slice(2, 8)}${ext}`;
  const uploadDir = path.resolve(process.cwd(), 'public/uploads');
  if (!fs.existsSync(uploadDir)) fs.mkdirSync(uploadDir, { recursive: true });
  fs.writeFileSync(path.join(uploadDir, storageId), buffer);
  return storageId;
}

async function carregarVisao(owner, id) {
  const r = await alinhamentoPool.query(
    `SELECT id, titulo, descricao_vivida, tipo, categoria, pilar, prioridade, icone,
            capa_storage_id, galeria_storage_ids, data_alvo::text AS data_alvo, data_conquista::text AS data_conquista
       FROM aln_visions WHERE id = $1 AND owner_email = $2 LIMIT 1`,
    [id, owner]
  );
  return r.rows[0] || null;
}

function cardVisao(v, { removida = false, fotoAnexada = false } = {}) {
  if (removida) return '🗑 Visão removida do Vision Board.';
  const tipoLabel = TIPOS_VISAO.find((t) => t.key === v.tipo)?.label || '🚀 Grande Sonho';
  const alvo = v.data_alvo ? v.data_alvo.slice(0, 10).split('-').reverse().join('/') : null;
  const linhas = [
    fotoAnexada ? '🖼️ Capa atualizada no Vision Board!' : '✨ Nova visão adicionada ao Vision Board!',
    `${v.icone || '✨'} ${v.titulo}`,
    `Tipo: ${tipoLabel} · Prioridade: ${v.prioridade || 'Alta'}`,
    `Categoria: ${v.categoria || 'Conquista material'}${v.pilar ? ` · Pilar: ${v.pilar}` : ''}`,
  ];
  if (alvo) linhas.push(`🎯 Alvo: ${alvo}`);
  if (v.capa_storage_id) linhas.push('🖼️ Com imagem de capa');
  if (v.descricao_vivida) {
    const desc = String(v.descricao_vivida).trim();
    linhas.push('', `"${desc.length > 220 ? `${desc.slice(0, 217)}...` : desc}"`);
  }
  linhas.push(
    '',
    v.data_conquista
      ? `🏆 Conquistada em ${v.data_conquista.slice(0, 10).split('-').reverse().join('/')}`
      : 'Ajuste tipo, prioridade ou categoria nos botões abaixo (ou envie uma foto para definir a capa).'
  );
  return linhas.join('\n');
}

function tecladoVisao(v) {
  const id = v.id;
  const tiposRow = TIPOS_VISAO.map((t) => ({
    text: `${v.tipo === t.key ? '• ' : ''}${t.label}`,
    callback_data: `vt:${t.key}:${id}`,
  }));
  const priosRow = PRIOS_VISAO.map((p) => ({
    text: `${(v.prioridade || 'Alta') === p ? '• ' : ''}⚡ ${p}`,
    callback_data: `vp:${p}:${id}`,
  }));
  const cats = CATEGORIAS_VISAO.map((c, i) => ({
    text: `${v.categoria === c ? '• ' : ''}${CAT_VISAO_CURTA[c] || c}`,
    callback_data: `vc:${i}:${id}`,
  }));
  return {
    inline_keyboard: [
      tiposRow,
      priosRow,
      cats.slice(0, 3),
      cats.slice(3, 6),
      [
        {
          text: v.data_conquista ? '• 🏆 Conquistada' : '🏆 Marcar Conquistada',
          callback_data: `vd:${v.data_conquista ? 'r' : 'c'}:${id}`,
        },
        { text: '🗑 Desfazer', callback_data: `vx:_:${id}` },
      ],
    ],
  };
}

async function onCallbackVisao(q, { tipo, valor, id, owner, req, chatId, responder }) {
  try {
    if (tipo === 'vx') {
      await alinhamentoMutations['alinhamento:removeVisao'](req, { id });
      await responder('Visão removida');
      return tg('editMessageText', {
        chat_id: chatId,
        message_id: q.message.message_id,
        text: cardVisao(null, { removida: true }),
      });
    }
    if (tipo === 'vt' && TIPOS_VISAO.some((t) => t.key === valor)) {
      await alinhamentoMutations['alinhamento:updateVisao'](req, { id, tipo: valor });
    } else if (tipo === 'vp' && PRIOS_VISAO.includes(valor)) {
      await alinhamentoMutations['alinhamento:updateVisao'](req, { id, prioridade: valor });
    } else if (tipo === 'vc' && CATEGORIAS_VISAO[Number(valor)]) {
      await alinhamentoMutations['alinhamento:updateVisao'](req, { id, categoria: CATEGORIAS_VISAO[Number(valor)] });
    } else if (tipo === 'vd') {
      if (valor === 'c') {
        await alinhamentoMutations['alinhamento:conquistarVisao'](req, { id, dataConquista: hoje() });
      } else {
        await alinhamentoMutations['alinhamento:reabrirVisao'](req, { id });
      }
    }
    const v = await carregarVisao(owner, id);
    if (!v) return responder('Visão não encontrada');
    await responder('Atualizado');
    await tg('editMessageText', {
      chat_id: chatId,
      message_id: q.message.message_id,
      text: cardVisao(v),
      disable_web_page_preview: true,
      reply_markup: tecladoVisao(v),
    });
  } catch (err) {
    await responder(`Erro: ${String(err.message).slice(0, 150)}`);
  }
}

// ── Callbacks ──────────────────────────────────────────────
async function onCallback(q) {
  const chatId = String(q.message?.chat?.id || '');
  const owner = await ownerDoChat(chatId);
  const responder = (text) => tg('answerCallbackQuery', { callback_query_id: q.id, text });
  if (!owner) return responder('Telegram não conectado ao Triforce');
  const [tipo, valor, id] = String(q.data || '').split(':');
  if (!UUID_RE.test(id || '')) return responder('Botão inválido');
  const req = reqDe(owner);
  if (tipo.startsWith('t')) return onCallbackTarefa(q, { tipo, valor, id, owner, req, chatId, responder });
  if (tipo.startsWith('v')) return onCallbackVisao(q, { tipo, valor, id, owner, req, chatId, responder });
  if (tipo.startsWith('e')) return onCallbackEntrada(q, { tipo, valor, id, owner, req, chatId, responder });
  try {
    if (tipo === 'x') {
      await financeiroMutations['financeiro:removeSaida'](req, { id });
      await responder('Removida');
      return tg('editMessageText', { chat_id: chatId, message_id: q.message.message_id, text: card(null, { removida: true }) });
    }
    if (tipo === 'c' && CATEGORIAS[Number(valor)]) {
      await financeiroMutations['financeiro:updateSaida'](req, { id, categoria: CATEGORIAS[Number(valor)] });
    } else if (tipo === 'f') {
      await financeiroMutations['financeiro:updateSaida'](req, { id, recorrencia: valor === 'm' ? 'mensal' : 'unica' });
    } else if (tipo === 's') {
      const atual = await carregar(owner, id);
      if (valor === 'p' && atual && atual.pagamentos === 0) {
        await financeiroMutations['financeiro:registrarPagamento'](req, { id, pagoEm: hoje() });
      } else if (valor === 'a' && atual && atual.pagamentos > 0) {
        const pg = await financeiroPool.query(
          'SELECT id FROM fin_expense_payments WHERE expense_id = $1 AND owner_email = $2 ORDER BY competencia DESC, created_at DESC LIMIT 1',
          [id, owner]
        );
        if (pg.rows[0]) await financeiroMutations['financeiro:estornarPagamento'](req, { paymentId: pg.rows[0].id });
      }
    }
    const s = await carregar(owner, id);
    if (!s) return responder('Saída não encontrada');
    await responder('Atualizado');
    await tg('editMessageText', {
      chat_id: chatId,
      message_id: q.message.message_id,
      text: card(s),
      disable_web_page_preview: true,
      reply_markup: teclado(s),
    });
  } catch (err) {
    await responder(`Erro: ${String(err.message).slice(0, 150)}`);
  }
}

async function onCallbackEntrada(q, { tipo, valor, id, owner, req, chatId, responder }) {
  try {
    if (tipo === 'ex') {
      await financeiroMutations['financeiro:removeEntrada'](req, { id });
      await responder('Removida');
      return tg('editMessageText', { chat_id: chatId, message_id: q.message.message_id, text: cardEntrada(null, { removida: true }) });
    }
    if (tipo === 'ec' && CATEGORIAS_ENTRADA[Number(valor)]) {
      await financeiroMutations['financeiro:updateEntrada'](req, { id, categoria: CATEGORIAS_ENTRADA[Number(valor)] });
    } else if (tipo === 'ef') {
      await financeiroMutations['financeiro:updateEntrada'](req, { id, recorrencia: valor === 'm' ? 'mensal' : 'unica' });
    } else if (tipo === 'es') {
      await financeiroMutations['financeiro:updateEntrada'](req, { id, recebido: valor === 'r' });
    }
    const e = await carregarEntrada(owner, id);
    if (!e) return responder('Entrada não encontrada');
    await responder('Atualizado');
    await tg('editMessageText', {
      chat_id: chatId,
      message_id: q.message.message_id,
      text: cardEntrada(e),
      disable_web_page_preview: true,
      reply_markup: tecladoEntrada(e),
    });
  } catch (err) {
    await responder(`Erro: ${String(err.message).slice(0, 150)}`);
  }
}

// ── Webhook ────────────────────────────────────────────────
router.post('/', async (req, res) => {
  const secret = webhookSecret();
  if (secret && (req.get('X-Telegram-Bot-Api-Secret-Token') || '') !== secret) {
    return res.status(403).json({ error: 'secret inválido' });
  }
  res.status(200).json({ ok: true });
  if (!botToken()) return console.warn('[Triforce Telegram] TRIFORCE_TELEGRAM_BOT_TOKEN ausente');

  try {
    const update = req.body || {};
    if (update.callback_query) return await onCallback(update.callback_query);
    const msg = update.message;
    if (!msg?.chat?.id) return;
    const chatId = String(msg.chat.id);
    const text = String(msg.text || msg.caption || '').trim();
    const temFoto = (Array.isArray(msg.photo) && msg.photo.length > 0) ||
      Boolean(msg.document && String(msg.document.mime_type || '').startsWith('image/'));

    // /start <código> → conecta este chat ao usuário que gerou o código no app.
    const start = text.match(/^\/start(?:@\w+)?(?:\s+(\S+))?$/i);
    if (start) {
      if (start[1]) {
        const owner = await vincularPorCodigo(chatId, start[1]);
        return enviar(chatId, owner ? `✅ Telegram conectado ao Triforce (${owner}).\n\n${AJUDA}` : '⛔ Código inválido ou expirado. Gere outro em ⚙️ Configurações → Telegram.');
      }
      const ja = await ownerDoChat(chatId);
      return enviar(chatId, ja ? AJUDA : 'Para usar, abra o Triforce → ⚙️ Configurações → Telegram e toque em "Conectar".');
    }

    const owner = await ownerDoChat(chatId);
    if (!owner) return enviar(chatId, 'Este Telegram ainda não está conectado. Abra o Triforce → ⚙️ Configurações → Telegram → "Conectar".');
    if (/^\/(help|ajuda)/i.test(text)) return enviar(chatId, AJUDA);
    if (/^\/resumo/i.test(text)) return enviar(chatId, await resumoMes(owner));

    // Foto enviada sem legenda → anexa como capa na última visão criada neste chat (ou na última visão ativa do usuário)
    if (temFoto && !text) {
      const storageId = await baixarFotoTelegram(msg);
      if (!storageId) return enviar(chatId, '⚠️ Não consegui baixar a foto do Telegram.');
      let visaoId = ultimaVisaoPorChat.get(chatId);
      if (!visaoId) {
        const ul = await alinhamentoPool.query(
          `SELECT id FROM aln_visions WHERE owner_email = $1 ORDER BY created_at DESC LIMIT 1`,
          [owner]
        );
        visaoId = ul.rows[0]?.id || null;
      }
      if (!visaoId) {
        return enviar(chatId, 'Envie a foto com uma legenda (ex.: "Visão: Civic G10") para criar uma nova visão com capa.');
      }
      const atual = await carregarVisao(owner, visaoId);
      const galeriaAtual = Array.isArray(atual?.galeria_storage_ids) ? atual.galeria_storage_ids : [];
      const novaGaleria = [storageId, ...galeriaAtual.filter((x) => x !== storageId)].slice(0, 12);
      await alinhamentoMutations['alinhamento:updateVisao'](reqDe(owner), {
        id: visaoId,
        capaStorageId: storageId,
        galeriaStorageIds: novaGaleria,
      });
      const v = await carregarVisao(owner, visaoId);
      return enviar(chatId, cardVisao(v, { fotoAnexada: true }), { reply_markup: tecladoVisao(v) });
    }

    // Criação de Nova Tarefa Vital
    if (ehComandoTarefa(text)) {
      const pt = interpretarTarefa(text);
      if (!pt.titulo) {
        return enviar(
          chatId,
          '⚔️ Como criar uma tarefa pelo Telegram:\n• Tarefa: Gravar vídeo de vendas #hoje #alta\n• /tarefa Revisar proposta comercial amanhã #vital3\n• Fazer: Reunião de alinhamento #reuniao'
        );
      }
      const payload = {
        tipo: 'tarefa',
        titulo: pt.titulo,
        vital: true,
        diaria: false,
        prioridade: pt.prioridade,
        tipoTarefa: pt.tipoTarefa,
        dataPrevista: pt.dataPrevista,
        top3: pt.top3,
        tempoEsperado: pt.tempoEsperado,
        notaRapida: pt.notaRapida,
      };
      let criado;
      try {
        criado = await alinhamentoIdentidadeMutations['alinhamento:addRegistro'](reqDe(owner), payload);
      } catch (err) {
        // Se o Vital 3 já estiver cheio (3/3), cria a tarefa normalmente sem marcar no Vital 3
        if (pt.top3 && /Vital 3 cheio/i.test(String(err.message))) {
          criado = await alinhamentoIdentidadeMutations['alinhamento:addRegistro'](reqDe(owner), {
            ...payload,
            top3: false,
          });
        } else {
          throw err;
        }
      }
      const t = await carregarTarefa(owner, criado._id);
      await enviar(chatId, cardTarefa(t), { reply_markup: tecladoTarefa(t) });
      console.log(`[Triforce Telegram] tarefa ${criado._id} — ${pt.titulo} (${owner})`);
      return;
    }

    // Criação de Nova Visão no Vision Board
    if (ehComandoVisao(text, { temFoto })) {
      const pv = interpretarVisao(text);
      if (!pv.titulo) {
        return enviar(
          chatId,
          '✨ Como criar uma visão pelo Telegram:\n• Visão: Civic G10 Touring na garagem\n• /visao Casa moderna com escritório\n• Ou envie uma foto com o título na legenda!'
        );
      }
      const storageId = temFoto ? await baixarFotoTelegram(msg) : null;
      const criado = await alinhamentoMutations['alinhamento:createVisao'](reqDe(owner), {
        titulo: pv.titulo,
        descricaoVivida: pv.descricaoVivida,
        tipo: pv.tipo,
        categoria: pv.categoria,
        pilar: pv.pilar,
        prioridade: pv.prioridade,
        icone: pv.icone,
        dataAlvo: pv.dataAlvo,
        ativa: true,
        ...(storageId ? { capaStorageId: storageId, galeriaStorageIds: [storageId] } : {}),
      });
      ultimaVisaoPorChat.set(chatId, criado._id);
      const v = await carregarVisao(owner, criado._id);
      await enviar(chatId, cardVisao(v), { reply_markup: tecladoVisao(v) });
      console.log(`[Triforce Telegram] visão ${criado._id} — ${pv.titulo} (${owner})`);
      return;
    }

    if (!text || text.startsWith('/')) return enviar(chatId, AJUDA);

    const p = interpretar(text);
    if (!p.valor || p.valor <= 0) {
      return enviar(
        chatId,
        'Não identifiquei o formato. Exemplos:\n• ⚔️ Tarefa: "Tarefa: Gravar vídeo #hoje"\n• ✨ Visão: "Visão: Civic G10"\n• 💸 Gasto: "Mercado 85,90"'
      );
    }
    if (!p.descricao) return enviar(chatId, 'Faltou dizer o que é. Ex.: "Mercado 85,90" ou "+ Salário 3.500".');

    if (p.ehEntrada) {
      const criado = await financeiroMutations['financeiro:createEntrada'](reqDe(owner), {
        descricao: p.descricao,
        categoria: p.categoria,
        valor: p.valor,
        data: p.vencimento,
        recebido: p.pago,
        recorrencia: p.recorrencia === 'mensal' ? 'mensal' : 'unica',
        observacoes: 'Lançada pelo Telegram',
      });
      const e = await carregarEntrada(owner, criado._id);
      await enviar(chatId, cardEntrada(e), { reply_markup: tecladoEntrada(e) });
      console.log(`[Triforce Telegram] entrada ${criado._id} — ${p.descricao} ${p.valor} (${owner})`);
      return;
    }

    const criado = await financeiroMutations['financeiro:createSaida'](reqDe(owner), {
      descricao: p.descricao,
      categoria: p.categoria,
      tipoValor: 'fixo',
      valorMensal: p.valor,
      valorStatus: 'confirmado',
      parcelado: !!p.totalParcelas,
      totalParcelas: p.totalParcelas,
      parcelasPagasIniciais: 0,
      recorrencia: p.recorrencia,
      frequencia: 1,
      dataVencimento: p.vencimento,
      inclusoCartao: p.cartao,
      cartaoNome: null,
      observacoes: 'Lançada pelo Telegram',
      pagoEsteMes: p.pago,
      pagoEm: hoje(),
    });
    const s = await carregar(owner, criado._id);
    await enviar(chatId, card(s), { reply_markup: teclado(s) });
    console.log(`[Triforce Telegram] saída ${criado._id} — ${p.descricao} ${p.valor} (${owner})`);
  } catch (err) {
    console.error('[Triforce Telegram] erro:', err.message);
    const chatId = req.body?.message?.chat?.id || req.body?.callback_query?.message?.chat?.id;
    if (chatId) await enviar(chatId, `❌ Não consegui salvar: ${err.message}`).catch(() => null);
  }
});

// Registra o webhook no Telegram ao subir o servidor (idempotente: só chama setWebhook se a URL mudou).
export async function registrarWebhookFinanceiro() {
  const token = botToken();
  if (!token) return;
  const url = String(process.env.TRIFORCE_TELEGRAM_WEBHOOK_URL || 'https://api.fgaos.com.br/webhook/telegram/financeiro').trim();
  const info = await fetch(`https://api.telegram.org/bot${token}/getWebhookInfo`).then((r) => r.json()).catch(() => null);
  if (info?.result?.url === url) return;
  const body = { url, allowed_updates: ['message', 'callback_query'] };
  if (webhookSecret()) body.secret_token = webhookSecret();
  const r = await tg('setWebhook', body);
  console.log(`[Triforce Telegram] webhook ${r ? 'registrado' : 'NÃO registrado'}: ${url}`);
}

export { router as telegramFinanceiroWebhookRouter };
