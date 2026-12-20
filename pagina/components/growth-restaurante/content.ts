/**
 * Conteúdo do site Growth Restaurante. Espelha `frontend/lib/features/alinhamento/data/infra_site_io.dart`
 * (editor no Triforce). O servidor devolve o conteúdo publicado; esta cópia é o fallback para o site
 * nunca ficar vazio (API fora do ar ou nada publicado ainda).
 */
export type SiteContent = {
  theme: { accent: string };
  hero: { eyebrow: string; title: string; subtitle: string; ctaLabel: string; ctaUrl: string };
  metrics: { value: string; label: string }[];
  layers: { id: string; title: string; text: string }[];
  modules: { title: string; text: string }[];
  testimonials: { name: string; role: string; quote: string }[];
  faq: { q: string; a: string }[];
  contact: { whatsapp: string; email: string };
};

export const DEFAULT_CONTENT: SiteContent = {
  theme: { accent: "#FF6B00" },
  hero: {
    eyebrow: "Infraestrutura de IA para restaurantes",
    title: "O sistema nervoso do seu restaurante.",
    subtitle:
      "Dados, inteligência, orquestração, interface e governança trabalhando juntos: do pedido na mesa à decisão no fim do mês.",
    ctaLabel: "Conhecer a infraestrutura",
    ctaUrl: "#camadas",
  },
  metrics: [
    { value: "5", label: "camadas integradas" },
    { value: "4", label: "aplicações conectadas" },
    { value: "1", label: "operação, uma visão" },
  ],
  layers: [
    { id: "dados", title: "Dados", text: "Cada pedido, venda e cliente vira dado confiável e em tempo real." },
    { id: "inteligencia", title: "Inteligência", text: "IA que lê o salão e a cozinha e aponta onde está o lucro." },
    { id: "orquestracao", title: "Orquestração", text: "Automação que conecta pedido, cozinha, entrega e cobrança." },
    { id: "interface", title: "Interface", text: "App, PDV, garçom e cozinha falando a mesma língua." },
    { id: "governanca", title: "Governança", text: "Controle de acesso, auditoria e segurança de ponta a ponta." },
  ],
  modules: [
    { title: "App do restaurante", text: "Cardápio, pedidos e fidelidade na marca do seu negócio." },
    { title: "PDV", text: "Frente de caixa rápida, que continua vendendo sem internet." },
    { title: "Cozinha", text: "Pedidos chegam organizados e na ordem certa." },
    { title: "Gestão", text: "Financeiro, estoque e relatórios num só lugar." },
  ],
  testimonials: [],
  faq: [
    {
      q: "O que é a infraestrutura ChefGrowth?",
      a: "Um conjunto de 5 camadas que conecta dados, IA e aplicações para operar e fazer crescer um restaurante.",
    },
    { q: "Funciona sem internet?", a: "O PDV opera offline e sincroniza quando a conexão volta." },
  ],
  contact: { whatsapp: "", email: "" },
};

const API = process.env.GROWTH_RESTAURANTE_SITE_API_URL || "https://api.fgaos.com.br/api/growth-restaurante/public/site";

const isObj = (v: unknown): v is Record<string, unknown> => !!v && typeof v === "object" && !Array.isArray(v);
const arr = <T,>(v: unknown, fb: T[]): T[] => (Array.isArray(v) ? (v.filter(isObj) as T[]) : fb);
const str = (v: unknown, fb: string) => (typeof v === "string" && v.trim() ? v : fb);

/** Mescla o JSON do servidor sobre o padrão: campo ausente ou inválido cai no fallback. */
export function mergeContent(raw: unknown): SiteContent {
  if (!isObj(raw)) return DEFAULT_CONTENT;
  const d = DEFAULT_CONTENT;
  const hero = isObj(raw.hero) ? raw.hero : {};
  const theme = isObj(raw.theme) ? raw.theme : {};
  const contact = isObj(raw.contact) ? raw.contact : {};
  const accent = str(theme.accent, d.theme.accent);
  const layers = arr<SiteContent["layers"][number]>(raw.layers, d.layers);
  return {
    theme: { accent: /^#[0-9a-fA-F]{6}$/.test(accent) ? accent : d.theme.accent },
    hero: {
      eyebrow: str(hero.eyebrow, d.hero.eyebrow),
      title: str(hero.title, d.hero.title),
      subtitle: str(hero.subtitle, d.hero.subtitle),
      ctaLabel: str(hero.ctaLabel, d.hero.ctaLabel),
      ctaUrl: str(hero.ctaUrl, d.hero.ctaUrl),
    },
    metrics: arr(raw.metrics, d.metrics).filter((m) => m.value || m.label),
    layers: layers.length ? layers : d.layers,
    modules: arr(raw.modules, d.modules).filter((m) => m.title),
    testimonials: arr<SiteContent["testimonials"][number]>(raw.testimonials, []).filter((t) => t.quote),
    faq: arr<SiteContent["faq"][number]>(raw.faq, d.faq).filter((f) => f.q && f.a),
    contact: { whatsapp: str(contact.whatsapp, "").replace(/\D/g, ""), email: str(contact.email, "") },
  };
}

export async function loadContent(preview: boolean): Promise<SiteContent> {
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), 2500);
  try {
    const res = await fetch(preview ? `${API}?preview=1` : API, {
      signal: ctrl.signal,
      ...(preview ? { cache: "no-store" as const } : { next: { revalidate: 60 } }),
    });
    if (!res.ok) return DEFAULT_CONTENT;
    const data = (await res.json()) as { content?: unknown };
    return mergeContent(data.content);
  } catch {
    return DEFAULT_CONTENT;
  } finally {
    clearTimeout(timer);
  }
}
