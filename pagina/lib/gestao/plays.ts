// "Jogadas": o que fazer por cada cliente, em ordem de prioridade. Cálculo puro sobre AdminTenant.
import {
  fee, isActive, isCanceled, isDemo, isoDate, onboarding, paymentOf, signals, whatsappUrl, type AdminTenant,
} from "./tenants";
import { P } from "@/lib/gestao/product";

export type Play = {
  key: string;
  /** Menor = mais urgente. */
  rank: number;
  title: string;
  detail: string;
  color: string;
  /** Link wa.me, só nas jogadas que pedem conversa. */
  whatsapp?: string | null;
};

const URGENT = "#EF4444";
const WARN = "#F59E0B";
const INFO = "#0EA5E9";
const DAY = 86_400_000;

export function plays(t: AdminTenant): Play[] {
  if (isDemo(t) || !isActive(t) || isCanceled(t)) return [];

  const list: Play[] = [];
  // As chamadas abaixo estão em ordem de prioridade; `rank` compara jogadas entre clientes.
  const add = (rank: number, key: string, color: string, title: string, detail: string, talk = false) =>
    list.push({ rank, key, color, title, detail, whatsapp: talk ? whatsappUrl(t.whatsapp) : null });

  if (paymentOf(t) === "atrasado") add(0, "cobrar", URGENT, "Cobrar mensalidade", "Pagamento atrasado", true);

  if (t.trialEndsAt) {
    // Datas sem hora: compara dia com dia, sem deslocar pelo fuso.
    const today = new Date().toLocaleDateString("en-CA");
    const days = Math.round((Date.parse(isoDate(t.trialEndsAt)) - Date.parse(today)) / DAY);
    if (days >= 0 && days <= 7) {
      add(1, "teste", URGENT, "Fechar antes do teste acabar", days === 0 ? "O teste acaba hoje" : `O teste acaba em ${days} d`, true);
    }
  }

  // signals()[2] é "usou o app nos últimos 14 dias".
  if (!signals(t)[2][1]) {
    add(2, "reativar", URGENT, "Reativar o cliente", t.lastSeenAt ? "Mais de 14 dias sem usar o app" : "Nunca usou o app", true);
  }

  // As demais jogadas são sobre o site e os imóveis do corretor.
  if (P.id !== "imobgrowth") return list;

  if (!fee(t) && paymentOf(t) !== "cortesia") add(3, "preco", WARN, "Definir plano e mensalidade", "Usa o sistema sem pagar nada");

  const clicks = t.whatsappClicksMonth ?? 0;
  if (clicks > 0 && !(t.leadsMonth ?? 0)) {
    add(4, "conversao", WARN, "Revisar site e anúncios", `${clicks} ${clicks === 1 ? "clique" : "cliques"} no mês e nenhum lead`);
  }

  const published = t.publishedCount ?? 0;
  if (published < 5) add(5, "publicar", INFO, "Publicar imóveis", `Só ${published} no site`);

  if ((t.propertyCount ?? 0) > 0 && !(t.recentPropertyCount ?? 0)) {
    add(6, "atualizar", INFO, "Atualizar a carteira", "Nenhum imóvel atualizado em 30 dias");
  }

  const missing = onboarding(t)
    .filter(([label, ok]) => !ok && ["Perfil completo", "Logo", "Domínio próprio"].includes(label))
    .map(([label]) => label.toLowerCase());
  if (missing.length) add(7, "onboarding", INFO, "Completar o onboarding", `Falta: ${missing.join(", ")}`);

  return list;
}
