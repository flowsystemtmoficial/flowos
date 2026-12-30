// Variações e adicionais dos itens do cardápio do GrillFlow.
//
// Cada item tem `option_groups` (JSONB): uma lista de grupos
//   { nome, tipo: 'variacao' | 'adicional', obrigatorio, min, max, opcoes: [{ nome, preco }] }
// - variacao: escolha única; `preco` da opção, quando > 0, SUBSTITUI o preço-base do item.
// - adicional: até `max` opções; `preco` da opção SOMA ao preço (0 = grátis).
// Todas as chaves são de uma palavra para sobreviver à conversão snake→camelCase das respostas.

const MAX_GROUPS = 12;
const MAX_OPTIONS = 60;

function cleanText(value, limit) {
  return typeof value === 'string' ? value.trim().slice(0, limit) : '';
}

function money(value) {
  const n = Number(value ?? 0);
  if (!Number.isFinite(n) || n < 0) return 0;
  return Math.round(n * 100) / 100;
}

/** Valida e normaliza os grupos recebidos do app. Lança erro em dados inconsistentes. */
export function normalizeOptionGroups(input) {
  if (input == null || input === '') return [];
  if (!Array.isArray(input)) throw new Error('Grupos de opções inválidos');
  if (input.length > MAX_GROUPS) throw new Error('Grupos de opções demais');

  return input
    .map((raw) => {
      const nome = cleanText(raw?.nome, 80);
      if (!nome) return null;
      const tipo = raw?.tipo === 'variacao' ? 'variacao' : 'adicional';
      const opcoes = (Array.isArray(raw?.opcoes) ? raw.opcoes : [])
        .slice(0, MAX_OPTIONS)
        .map((o) => ({ nome: cleanText(o?.nome, 80), preco: money(o?.preco) }))
        .filter((o) => o.nome);
      if (opcoes.length === 0) return null;

      const obrigatorio = tipo === 'variacao' ? raw?.obrigatorio !== false : raw?.obrigatorio === true;
      let max = tipo === 'variacao' ? 1 : Math.trunc(Number(raw?.max));
      if (!Number.isFinite(max) || max < 1) max = opcoes.length;
      max = Math.min(max, opcoes.length);
      let min = obrigatorio ? Math.max(1, Math.trunc(Number(raw?.min)) || 1) : 0;
      min = Math.min(min, max);
      return { nome, tipo, obrigatorio, min, max, opcoes };
    })
    .filter(Boolean);
}

const MAX_PRODUCTS_PER_GROUP = 2000;

/**
 * Grupo global (tabela grill_option_groups): mesmas regras de `normalizeOptionGroups`, mais `ativo` por grupo e por
 * opção e a lista de produtos vinculados. Lança erro quando falta nome ou opção (a tela precisa avisar o usuário).
 */
export function normalizeOptionGroupDef(raw) {
  if (!raw || typeof raw !== 'object') throw new Error('Grupo de opções inválido');
  const nome = cleanText(raw.nome, 80);
  if (!nome) throw new Error('Dê um nome ao grupo de opções.');
  const opcoesIn = (Array.isArray(raw.opcoes) ? raw.opcoes : []).filter((o) => cleanText(o?.nome, 80));
  if (opcoesIn.length === 0) throw new Error('O grupo precisa de pelo menos uma opção.');

  const [base] = normalizeOptionGroups([{ ...raw, nome, opcoes: opcoesIn }]);
  const opcoes = opcoesIn.slice(0, MAX_OPTIONS).map((o) => ({
    nome: cleanText(o.nome, 80),
    preco: money(o.preco),
    ativo: o.ativo !== false,
  }));
  // Na variação o preço substitui o do produto: vazio ou zerado não salva.
  const semPreco = base.tipo === 'variacao' && opcoes.find((o) => o.preco <= 0);
  if (semPreco) throw new Error(`Informe o preço de "${semPreco.nome}". O preço da variação substitui o do produto.`);
  const produtoIds = [...new Set((Array.isArray(raw.produtoIds) ? raw.produtoIds : [])
    .map((id) => String(id ?? '').trim()).filter(Boolean))].slice(0, MAX_PRODUCTS_PER_GROUP);

  return { ...base, opcoes, ativo: raw.ativo !== false, produtoIds };
}

/** option_groups de um produto, derivado dos grupos globais ativos que o listam (formato lido pelo PDV). */
export function buildItemProjection(groups, itemId) {
  const id = String(itemId);
  return (groups || [])
    .filter((g) => g.ativo !== false && (g.produtoIds || []).includes(id))
    .map((g) => {
      const opcoes = (g.opcoes || []).filter((o) => o.ativo !== false).map((o) => ({ nome: o.nome, preco: o.preco }));
      if (opcoes.length === 0) return null;
      const max = g.tipo === 'variacao' ? 1 : Math.min(g.max || opcoes.length, opcoes.length);
      const min = g.obrigatorio ? Math.min(Math.max(1, g.min || 1), max) : 0;
      return { nome: g.nome, tipo: g.tipo, obrigatorio: g.obrigatorio, min, max, opcoes };
    })
    .filter(Boolean)
    .slice(0, MAX_GROUPS);
}

/** Importa os grupos embutidos nos produtos: grupos iguais (tipo+nome+opções) viram um só, com todos os produtos. */
export function importLegacyGroups(items) {
  const byKey = new Map();
  for (const item of items || []) {
    for (const g of normalizeOptionGroups(parseOptionGroups(item.option_groups ?? item.optionGroups))) {
      const key = JSON.stringify([g.tipo, g.nome.toLowerCase(), g.obrigatorio, g.max, g.opcoes.map((o) => [o.nome, o.preco])]);
      const found = byKey.get(key);
      if (found) found.produtoIds.add(String(item.id));
      else byKey.set(key, { ...g, opcoes: g.opcoes.map((o) => ({ ...o, ativo: true })), ativo: true, produtoIds: new Set([String(item.id)]) });
    }
  }
  return [...byKey.values()].map((g) => ({ ...g, produtoIds: [...g.produtoIds] }));
}

/** Aceita o que vem do banco (objeto JSONB ou texto) e devolve sempre uma lista. */
export function parseOptionGroups(value) {
  if (Array.isArray(value)) return value;
  if (typeof value === 'string') {
    try {
      const parsed = JSON.parse(value);
      return Array.isArray(parsed) ? parsed : [];
    } catch {
      return [];
    }
  }
  return [];
}

/** Opções escolhidas na linha do pedido: guarda só o que importa (snapshot de nome e preço). */
export function normalizeChosenOptions(input) {
  if (!Array.isArray(input)) return [];
  return input
    .slice(0, MAX_OPTIONS)
    .map((o) => ({
      grupo: cleanText(o?.grupo, 80),
      nome: cleanText(o?.nome, 80),
      preco: money(o?.preco),
      tipo: o?.tipo === 'variacao' ? 'variacao' : 'adicional',
    }))
    .filter((o) => o.nome);
}
