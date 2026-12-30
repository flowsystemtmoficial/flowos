// Regras da Sala de Controle do PDV: saúde da frota, estado de cada caixa, incidentes e jogadas.
import { whatsappUrl } from "@/lib/gestao/tenants";
import type { Restaurant } from "./data";

export type Device = {
  orgSlug: string; deviceId: string; appVersion?: string | null; machineName?: string | null; os?: string | null;
  firstSeen?: string | null; lastSeen?: string | null;
};

export type TopError = {
  signature: string; source?: string | null; message?: string | null; level: string; count: number; orgs: number;
  firstSeen?: string | null; lastSeen?: string | null; lastVersion?: string | null;
};

export type Occurrence = {
  id: string; orgSlug: string; deviceId?: string | null; appVersion?: string | null; level: string; source?: string | null;
  message?: string | null; stack?: string | null; occurredAt?: string | null;
};

export type DayErrors = { day: string; error: number; warn: number };

export type Overview = {
  devices: { total: number; online24h: number; byVersion: { version: string; count: number }[]; list: Device[] };
  errors: { errors24h: number; warns24h: number; byDay: DayErrors[]; top: TopError[]; recent: Occurrence[] };
  perOrg: { orgSlug: string; devices: number; online: number; versions: string[]; lastSeen?: string | null; errors24h: number }[];
};

export const RED = "#EF4444";
export const AMBER = "#F59E0B";
export const GREEN = "#10B981";
export const GRAY = "#94A3B8";

const DAY = 86_400_000;
/** O PDV manda heartbeat a cada 15 min; a folga de 5 evita piscar entre um envio e outro. */
const ONLINE = 20 * 60_000;

export const when = (v?: string | null) =>
  v ? new Date(v).toLocaleString("pt-BR", { dateStyle: "short", timeStyle: "short" }) : "—";

const elapsed = (v?: string | null) => (v ? Date.now() - new Date(v).getTime() : Infinity);

/** "7 dias", "3 h", "5 min". */
export function duration(v?: string | null) {
  const ms = elapsed(v);
  if (!Number.isFinite(ms)) return "muito tempo";
  if (ms >= DAY) {
    const d = Math.floor(ms / DAY);
    return `${d} ${d === 1 ? "dia" : "dias"}`;
  }
  if (ms >= 3_600_000) return `${Math.floor(ms / 3_600_000)} h`;
  return `${Math.max(1, Math.floor(ms / 60_000))} min`;
}

export const DEVICE_STATES = {
  online: { label: "Ligado", color: GREEN },
  today: { label: "Hoje", color: AMBER },
  gone: { label: "Sumido", color: RED },
} as const;
export type DeviceState = keyof typeof DEVICE_STATES;

export function deviceState(d: Device): DeviceState {
  const ms = elapsed(d.lastSeen);
  return ms <= ONLINE ? "online" : ms <= DAY ? "today" : "gone";
}

export const compareVersions = (a: string, b: string) => a.localeCompare(b, undefined, { numeric: true });

/** Maior versão que já reportou; é a referência de "atualizado". */
export const latestVersion = (list: Device[]) =>
  list.flatMap((d) => (d.appVersion ? [d.appVersion] : [])).sort(compareVersions).at(-1) ?? null;

export const isOutdated = (d: Device, latest: string | null) =>
  !!latest && !!d.appVersion && compareVersions(d.appVersion, latest) < 0;

/** 100 − sumidos (até 60) − erros em 24h (até 30) − versão antiga (até 10). `null` sem nenhum PC. */
export function fleetHealth(data: Overview) {
  const list = data.devices.list;
  if (!list.length) return null;
  const latest = latestVersion(list);
  const gone = list.filter((d) => deviceState(d) === "gone").length / list.length;
  const old = list.filter((d) => isOutdated(d, latest)).length / list.length;
  return Math.max(0, Math.round(100 - 60 * gone - Math.min(30, 2 * data.errors.errors24h) - 10 * old));
}

export const healthColor = (score: number | null) =>
  score === null ? GRAY : score < 60 ? RED : score < 85 ? AMBER : GREEN;

export function verdict(data: Overview) {
  const list = data.devices.list;
  if (!list.length) return "Nenhum caixa instalado ainda.";
  const gone = list.filter((d) => deviceState(d) === "gone").length;
  if (gone === list.length) {
    // A lista chega da API do mais recente para o mais antigo.
    return `Nenhum caixa dá sinal há ${duration(list[0].lastSeen)}.`;
  }
  if (gone) return `${gone} de ${list.length} caixas sem sinal há mais de 24h.`;
  const errors = data.errors.errors24h;
  if (errors) return `Caixas de pé, mas com ${errors} ${errors === 1 ? "erro" : "erros"} nas últimas 24h.`;
  return "Todos os caixas de pé.";
}

export const orgsAtRisk = (data: Overview) => data.perOrg.filter((o) => elapsed(o.lastSeen) > DAY || o.errors24h > 0).length;

export const SEVERITY = {
  critical: { label: "Crítico", color: RED, rank: 0 },
  high: { label: "Alto", color: AMBER, rank: 1 },
  medium: { label: "Médio", color: GRAY, rank: 2 },
} as const;
type Severity = keyof typeof SEVERITY;

const FAMILIES: { key: string; match: RegExp; severity: Severity; title: string; cause: string; action: string }[] = [
  // A ordem importa: "Sessão recusada em grill:printJobs:claim" é sessão, não impressão.
  {
    key: "sessao", match: /sess[aã]o recusada|refresh recusado|401 em/i, severity: "critical",
    title: "Sessão do caixa expirada",
    cause: "O servidor recusou o login do PDV. Repetições em massa indicam telas que seguem consultando depois da sessão cair.",
    action: "Peça para o restaurante sair e entrar de novo no PDV. Se voltar, redefina a senha na ficha do cliente.",
  },
  {
    key: "inicio", match: /falha fatal ao iniciar/i, severity: "critical",
    title: "PDV não abre",
    cause: "O programa quebrou na inicialização; o restaurante fica sem caixa.",
    action: "Fale com o restaurante agora e confira o stack abaixo. Reinstalar costuma destravar.",
  },
  {
    key: "impressao", match: /imprimir|impress/i, severity: "high",
    title: "Impressão falhando",
    cause: "O PDV não consegue buscar ou imprimir os pedidos; a cozinha pode ficar sem comanda.",
    action: "Confira se a impressora está ligada, com papel e selecionada no PDV. Faça um teste de impressão.",
  },
  {
    key: "sync", match: /sincroniza/i, severity: "high",
    title: "Sincronização travando",
    cause: "Vendas do caixa podem não chegar ao painel.",
    action: "Verifique a internet do restaurante e o stack abaixo; a fila é reenviada no ciclo seguinte.",
  },
  {
    key: "historico", match: /hist[oó]rico do cliente/i, severity: "medium",
    title: "Histórico do cliente indisponível",
    cause: "A consulta do delivery não respondeu. O pedido segue normalmente.",
    action: "Sem urgência. Se persistir, confira se a API está atualizada.",
  },
];

const normalized = (message?: string | null) => (message ?? "").replace(/\d+/g, "#").trim().toLowerCase();

const familyOf = (message?: string | null) => FAMILIES.find((f) => f.match.test(message ?? ""));

const incidentKey = (message?: string | null) => familyOf(message)?.key ?? `outro:${normalized(message)}`;

export type Incident = {
  key: string; title: string; cause?: string; action?: string; severity: Severity;
  count: number; orgs: string[]; orgCount: number; lastSeen?: string | null; lastVersion?: string | null;
  messages: TopError[]; occurrences: Occurrence[];
};

/** Junta as mensagens que são o mesmo problema, do mais grave e repetido para o menos. */
export function incidents({ errors }: Overview): Incident[] {
  const map = new Map<string, Incident>();
  for (const e of errors.top) {
    const key = incidentKey(e.message);
    const family = familyOf(e.message);
    const current = map.get(key) ?? {
      key,
      title: family?.title ?? e.message ?? "Erro sem mensagem",
      cause: family?.cause,
      action: family?.action,
      severity: family?.severity ?? (e.level === "ERROR" ? "high" : "medium"),
      count: 0, orgs: [], orgCount: 0, messages: [], occurrences: [],
    };
    current.count += e.count;
    current.orgCount = Math.max(current.orgCount, e.orgs);
    if (!current.lastSeen || (e.lastSeen && e.lastSeen > current.lastSeen)) {
      current.lastSeen = e.lastSeen;
      current.lastVersion = e.lastVersion;
    }
    current.messages.push(e);
    map.set(key, current);
  }
  for (const o of errors.recent) {
    const incident = map.get(incidentKey(o.message));
    if (!incident) continue;
    incident.occurrences.push(o);
    if (!incident.orgs.includes(o.orgSlug)) incident.orgs.push(o.orgSlug);
  }
  return [...map.values()]
    .map((i) => ({ ...i, orgCount: Math.max(i.orgCount, i.orgs.length) }))
    .sort((a, b) => SEVERITY[a.severity].rank - SEVERITY[b.severity].rank || b.count - a.count);
}

export type Play = { key: string; rank: number; color: string; title: string; detail: string; href: string; whatsapp?: string | null };

export function pdvPlays(data: Overview, list: Incident[], restaurants: Map<string, Restaurant>): Play[] {
  const name = (slug: string) => restaurants.get(slug)?.nome ?? slug;
  const chat = (slug: string, text: string) => {
    const url = whatsappUrl(restaurants.get(slug)?.whatsapp);
    return url ? `${url}?text=${encodeURIComponent(text)}` : null;
  };
  const out: Play[] = [];

  for (const o of data.perOrg) {
    const href = `/gestao/clientes/${o.orgSlug}`;
    if (elapsed(o.lastSeen) > DAY) {
      out.push({
        key: `sumido-${o.orgSlug}`, rank: 1, color: RED, href,
        title: `${name(o.orgSlug)} sem sinal há ${duration(o.lastSeen)}`,
        detail: "Confirme se o caixa está sendo usado e com internet",
        whatsapp: chat(o.orgSlug, `Oi! O caixa do ChefGrowth não aparece para nós há ${duration(o.lastSeen)}. Está tudo certo por aí?`),
      });
    } else if (o.errors24h > 0) {
      out.push({
        key: `erros-${o.orgSlug}`, rank: 2, color: AMBER, href,
        title: `${name(o.orgSlug)} com ${o.errors24h} ${o.errors24h === 1 ? "erro" : "erros"} em 24h`,
        detail: "Avise antes que o restaurante reclame",
        whatsapp: chat(o.orgSlug, "Oi! Vimos uma falha no caixa do ChefGrowth e já estamos olhando. Atrapalhou alguma venda?"),
      });
    }
  }

  for (const i of list) {
    if (i.severity === "medium") continue;
    out.push({
      key: `incidente-${i.key}`, rank: 3, color: SEVERITY[i.severity].color, href: `#${incidentAnchor(i.key)}`,
      title: `Resolver: ${i.title}`,
      detail: `${i.count}× em ${i.orgCount} ${i.orgCount === 1 ? "restaurante" : "restaurantes"}`,
    });
  }

  const latest = latestVersion(data.devices.list);
  const old = data.devices.list.filter((d) => isOutdated(d, latest));
  if (old.length) {
    out.push({
      key: "versao", rank: 4, color: GRAY, href: "#caixas",
      title: `Atualizar ${old.length} ${old.length === 1 ? "caixa" : "caixas"} para v${latest}`,
      detail: [...new Set(old.map((d) => name(d.orgSlug)))].join(", "),
    });
  }

  return out.sort((a, b) => a.rank - b.rank);
}

export const incidentAnchor = (key: string) => `incidente-${key.replace(/[^a-z0-9]+/gi, "-").slice(0, 60)}`;
