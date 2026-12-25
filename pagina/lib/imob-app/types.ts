// Tipos e rótulos do app do corretor. Espelha frontend/lib/features/imobgrowth/data/.
// A API devolve `_id`, chaves em camelCase, datas em milissegundos e numéricos como texto.

export type Id = string;

export type Tenant = {
  _id: Id; slug: string; name: string; ownerName?: string | null; email?: string | null;
  whatsapp?: string | null; creci?: string | null; creciState?: string | null; city?: string | null;
  logoUrl?: string | null; primaryColor?: string | null; about?: string | null;
  customDomain?: string | null; appName?: string | null; memberId?: string; isManager: boolean; requireApproval?: boolean;
};

export type Property = {
  _id: Id; slug: string; title: string; purpose: string; propertyType: string; status: string;
  price?: number | string; condoFee?: number | string; iptu?: number | string; areaM2?: number | string;
  bedrooms?: number; suites?: number; bathrooms?: number; parkingSpots?: number; amenities?: string[];
  neighborhood?: string | null; city?: string | null; state?: string | null; address?: string | null;
  zipCode?: string | null; description?: string | null; photoUrls?: string[];
  featured?: boolean; exclusive?: boolean; leads30d?: number; whatsapp30d?: number;
  pendingApproval?: boolean; seasonUnit?: string | null;
};

export type Lead = {
  _id: Id; name?: string | null; phone?: string | null; email?: string | null; message?: string | null;
  source: string; status: string; notes?: string | null; propertyId?: string | null;
  propertyTitle?: string | null; propertyCover?: string | null; assignedTo?: string | null;
  assignedName?: string | null; lostReason?: string | null; createdAt: number;
};

export type LeadEvent = { _id: Id; kind: string; detail?: string | null; createdAt: number };
export type Task = {
  _id: Id; leadId?: string | null; kind: string; title: string; dueAt: number; doneAt?: number | null;
  leadName?: string | null; leadPhone?: string | null; propertyTitle?: string | null;
};
export type LeadDetail = { lead: Lead; events: LeadEvent[]; tasks: Task[] };
export type Proposal = {
  _id: Id; kind: string; amount: number | string; conditions?: string | null; status: string;
  commissionPercent?: number | string; brokerPercent?: number | string; propertyTitle?: string | null; createdAt: number;
  validUntil?: string | null;
};
export type Owner = {
  ownerName?: string | null; ownerPhone?: string | null; ownerEmail?: string | null;
  captorId?: string | null; commissionPercent?: number | string | null; notes?: string | null;
};
export type Member = {
  userId: string; name: string; email: string; role: string; active: boolean; inRotation: boolean;
  leadsMonth: number; waiting: number; wonMonth: number; lateTasks: number;
};
export type Team = { members: Member[]; rotation: boolean; slaMinutes?: number | null; maxUsers: number | null };
export type Ticket = { _id: Id; subject: string; message: string; status: string; adminReply?: string | null; createdAt: number };
export type WaStatus = { available: boolean; state: string; autoLead: boolean };
export type WaThread = {
  connected: boolean; blocked: string | null;
  messages: { _id: Id; direction: string; kind?: string; body?: string | null; status?: string; at: number }[];
};
export type AiInfo = { assistantEnabled: boolean; assistantAvailable: boolean; outreachEnabled: boolean; inPlan: boolean; used: number; limit: number };

export type Stage = { key: string; name: string; color: string; kind: "open" | "won" | "lost"; proposal?: boolean; removed?: boolean };
/** Espelha o padrão do servidor; vale enquanto o funil do cliente carrega. */
export const DEFAULT_STAGES: Stage[] = [
  { key: "novo", name: "Novo", color: "#38BDF8", kind: "open" },
  { key: "em_contato", name: "Em contato", color: "#F59E0B", kind: "open" },
  { key: "visita", name: "Visita", color: "#A78BFA", kind: "open" },
  { key: "proposta", name: "Proposta", color: "#F472B6", kind: "open", proposal: true },
  { key: "fechado", name: "Fechado", color: "#34D399", kind: "won" },
  { key: "perdido", name: "Perdido", color: "#94A3B8", kind: "lost" },
];
export const STAGE_COLORS = ["#38BDF8", "#2563EB", "#F59E0B", "#EF4444", "#34D399", "#94A3B8", "#475569", "#6366F1", "#FACC15", "#A855F7"];
export const STAGE_KINDS: Record<string, string> = { open: "Em andamento", won: "Ganho (venda fechada)", lost: "Perdido" };
export const SOURCES: Record<string, string> = {
  form: "Site", whatsapp_click: "Clique no WhatsApp", manual: "Manual", olx: "OLX", integracao: "Integração", whatsapp: "WhatsApp", importado: "Importado",
};
export const LOST_REASONS: Record<string, string> = {
  preco: "Preço", credito: "Crédito reprovado", outro_lugar: "Comprou em outro lugar", sem_resposta: "Parou de responder",
  desistiu: "Desistiu", outro: "Outro",
};
export const CHANNELS: Record<string, string> = {
  ligacao: "Ligação", indicacao: "Indicação", plantao: "Plantão", portal: "Portal", instagram: "Instagram", outro: "Outro",
};
export const PURPOSES: Record<string, string> = { sale: "Venda", rent: "Aluguel", season: "Temporada" };
export const SEASON_UNITS: Record<string, string> = { day: "Por diária", week: "Por semana", month: "Por mês" };
export const PROPERTY_TYPES: Record<string, string> = {
  apartment: "Apartamento", house: "Casa", condo_house: "Casa em condomínio", studio: "Studio / Flat",
  land: "Terreno", commercial: "Comercial", farm: "Sítio / Fazenda", other: "Outro",
};
export const PROPERTY_STATUSES: Record<string, string> = {
  available: "Disponível", reserved: "Reservado", sold: "Vendido", rented: "Alugado", hidden: "Oculto",
};

export const money = (v: unknown) =>
  Number(v) > 0
    ? Number(v).toLocaleString("pt-BR", { style: "currency", currency: "BRL", maximumFractionDigits: 0 })
    : "Sob consulta";
const SUFFIX: Record<string, string> = { day: "/diária", week: "/semana", month: "/mês" };
/** Preço com o período: aluguel é mensal; temporada, o que o imóvel definir. */
export const priceText = (p: { price?: unknown; purpose: string; seasonUnit?: string | null }) =>
  money(p.price) + (Number(p.price) > 0 ? (p.purpose === "rent" ? "/mês" : p.purpose === "season" ? SUFFIX[p.seasonUnit ?? "day"] : "") : "");
export const brl = (v: unknown) => Number(v || 0).toLocaleString("pt-BR", { style: "currency", currency: "BRL" });
export const dateTime = (v: unknown) =>
  v ? new Date(v as number).toLocaleString("pt-BR", { day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit" }) : "";
export const dateOnly = (v: unknown) => {
  if (!v) return "";
  const s = String(v);
  return /^\d{4}-\d{2}-\d{2}/.test(s) ? s.slice(0, 10).split("-").reverse().join("/") : new Date(v as number).toLocaleDateString("pt-BR");
};

export function whatsappUrl(phone: string | null | undefined, text = ""): string {
  const d = String(phone || "").replace(/\D/g, "");
  const full = !d ? "" : d.length <= 11 ? `55${d}` : d;
  return `https://wa.me/${full}${text ? `?text=${encodeURIComponent(text)}` : ""}`;
}

export const siteUrl = (t: Pick<Tenant, "slug" | "customDomain">) =>
  t.customDomain ? `https://${t.customDomain}` : `https://imobgrowthos.com.br/imoveis/${t.slug}`;

export const isClick = (l: Lead) => l.source === "whatsapp_click";
export const leadLabel = (l: Lead) => l.name || l.phone || "Contato sem nome";
