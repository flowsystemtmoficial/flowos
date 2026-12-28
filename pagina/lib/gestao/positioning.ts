"use client";

// Posicionamento: marca, manuais e oferta do ImobGrowth (registros do Business, `alinhamento:*Business`).
import { mutate } from "@/lib/imob-app/api";
import { toNumber, useWorkspace } from "./business";
import { allNiches, list, obj, str, texts, type Obj } from "./mapping";
import { useAln } from "./queries";
import { money } from "./tenants";
import { P } from "@/lib/gestao/product";

const byName = (a: Obj, b: Obj) => str(a.name).localeCompare(str(b.name), "pt-BR");

export function usePositioning() {
  const ws = useWorkspace();
  const q = useAln<{ brands?: Obj[]; manuals?: Obj[]; offers?: Obj[]; personas?: Obj[] }>("listBusiness");
  const infraId = str(ws.data?.infra?.id);
  const mine = (rows: Obj[] | undefined) => (rows ?? []).filter((r) => str(r.infrastructure_id) === infraId);
  const niche = allNiches(ws.data?.market ?? null).find((n) => n.status === "foco");
  const persona = (q.data?.personas ?? []).find((p) => str(p.infrastructure_id) === infraId && p.status !== "arquivada");
  const infra = ws.data?.infra;
  return {
    ws,
    q,
    niche,
    info: { infraName: infra?.name ?? `${P.name}`, mechanism: infra?.mechanism ?? "", offer: infra?.offer_definition ?? "" },
    audience: {
      focusNiche: niche ? `${str(niche.name)}${str(niche.description) ? ` (${str(niche.description)})` : ""}` : "",
      persona: persona ? `${str(persona.name)}${str(persona.profile) ? `: ${str(persona.profile)}` : ""}` : "",
    },
    infraId,
    personaRecord: persona,
    ready: !!infraId && !!q.data,
    brand: mine(q.data?.brands).filter((b) => b.status !== "arquivada").sort(byName)[0] as Obj | undefined,
    manual: mine(q.data?.manuals)[0] as Obj | undefined,
    offers: mine(q.data?.offers).sort(byName),
  };
}

/** O servidor regrava o registro inteiro: sempre vai o registro atual mais o que mudou. */
export const saveRecord = (entity: "brand" | "manual" | "offer", record: Obj, patch: Obj) =>
  mutate("alinhamento:saveBusiness", { ...record, ...patch, entity, ...(record.id ? { id: record.id } : {}) });

export const sheet = (offer: Obj | undefined) => obj(obj(offer?.one_sentence_offer).client_page);

/** Preço da folha do corretor: o plano escolhido (ou o único) e, sem plano, o preço da oferta. */
export function sheetPrice(offer: Obj | undefined) {
  if (!offer) return "";
  const plans = list(offer.plans);
  const name = (str(sheet(offer).plan_name) || "Parceiro").toLowerCase();
  const plan = plans.find((p) => str(p.name).toLowerCase() === name) ?? (plans.length === 1 ? plans[0] : undefined);
  if (!plan) return toNumber(offer.price) > 0 ? `${money(toNumber(offer.price))} por mês` : "";
  const setup = toNumber(plan.setup_price), monthly = toNumber(plan.monthly_price);
  return [setup > 0 && `${money(setup)} de entrada`, monthly > 0 && `${money(monthly)} por mês`].filter(Boolean).join(" + ");
}

export const included = (offer: Obj | undefined) => texts(offer?.deliverables).slice(0, 5);

/** Folha de uma página que o corretor lê: sem custo, margem, CAC ou premissa. */
export function offerSheet(offer: Obj) {
  const one = obj(offer.one_sentence_offer), page = sheet(offer);
  const bullets = (items: string[]) => items.map((i) => `- ${i}`).join("\n");
  const labeled = (pairs: [string, string][]) => pairs.filter(([, v]) => v).map(([k, v]) => `- **${k}:** ${v}`).join("\n");
  const blocks: [string, string][] = [
    ["Para quem é", [str(one.target), str(one.problem) && `O problema: ${str(one.problem)}`].filter(Boolean).join("\n\n")],
    ["A promessa", [str(offer.headline), str(page.differentiator)].filter(Boolean).join("\n\n")],
    ["O que está incluído", [bullets(included(offer)), labeled([["Bônus", texts(offer.bonuses).join(", ")]])].filter(Boolean).join("\n")],
    ["Preço e garantia", labeled([["Preço", sheetPrice(offer)], ["Garantia", str(offer.guarantee)], ["Limite de uso", str(page.usage_limit)]])],
    ["A conta de uma venda por ano", str(page.one_sale_math)],
    ["Como começar", bullets(str(page.how_to_start).split("\n").map((l) => l.trim()).filter(Boolean))],
  ];
  return blocks.filter(([, body]) => body).map(([title, body]) => `### ${title}\n\n${body}`).join("\n\n");
}
