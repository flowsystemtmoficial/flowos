"use client";

// Academias (CTs do FitFlow) vistas pelo admin: os clientes do FightGrowth (`organizations:*Admin`).
import { useQuery } from "@tanstack/react-query";
import { query } from "@/lib/imob-app/api";
import type { AdminTenant } from "@/lib/gestao/tenants";

export type Academy = {
  id: string; slug: string; name: string; status?: string | null; lifecycleStatus: string; platformPlan?: string | null;
  contractedMonthlyCents: number; setupFeeCents: number; billingDay?: number | null; pilotEndsAt?: string | null;
  lifecycleNotes?: string | null; createdAt?: string | null; ownerName?: string | null; phone?: string | null;
  logoUrl?: string | null; primaryColor?: string | null; secondaryColor?: string | null; appName?: string | null;
  installCount?: number; isOverdue?: boolean; monthlyInvoiceStatus?: string | null;
  /** Último uso do app por alguém da academia (aparelhos mais recentes). */
  lastSeenAt?: string | null;
};

export type AcademyDetail = Academy & {
  invoices: { _id: string; amount: number; status: string; invoiceType: string; dueDate?: string | null; referenceMonth?: string | null }[];
};

export const LIFECYCLE: Record<string, { label: string; color: string }> = {
  active: { label: "Ativa", color: "#10B981" },
  pilot: { label: "Piloto", color: "#A78BFA" },
  partnership: { label: "Parceria", color: "#38BDF8" },
  paused: { label: "Pausada", color: "#F59E0B" },
  closed: { label: "Encerrada", color: "#94A3B8" },
};

export const lifecycleOf = (a: Academy) => LIFECYCLE[a.lifecycleStatus] ?? { label: a.lifecycleStatus, color: "#94A3B8" };

/** Mesma regra do MRR do FitFlow: contrato de conta ativa ou em piloto. */
export const monthlyFee = (a: Academy) =>
  ["active", "pilot"].includes(a.lifecycleStatus) && a.status === "active" ? (a.contractedMonthlyCents || 0) / 100 : 0;

export const academyUrl = (slug: string) => `https://${slug}.fightflowtm.com.br`;

export async function listAcademies(): Promise<Academy[]> {
  const [orgs, devices] = await Promise.all([
    query<Academy[]>("organizations:listAdmin"),
    // Sem os aparelhos a lista continua: só fica sem o último uso.
    query<{ organizationSlug?: string | null; lastSeenAt?: string | null }[]>("app_clients:list", { limit: 200 }).catch(() => []),
  ]);
  const seen = new Map<string, string>();
  // Vêm do mais recente para o mais antigo.
  for (const d of devices ?? []) {
    if (d.organizationSlug && d.lastSeenAt && !seen.has(d.organizationSlug)) seen.set(d.organizationSlug, d.lastSeenAt);
  }
  return (orgs ?? []).map((a) => ({ ...a, lastSeenAt: seen.get(a.slug) ?? null }));
}

/** Formato comum das telas de gestão. O id é o slug, que é o vínculo das contas. */
export const academyAsTenant = (a: Academy): AdminTenant => ({
  id: a.slug,
  slug: a.slug,
  name: a.name,
  appName: a.appName,
  whatsapp: a.phone,
  logoUrl: a.logoUrl,
  status: a.status === "active" && !["paused", "closed"].includes(a.lifecycleStatus) ? "active" : "suspended",
  paymentStatus: a.lifecycleStatus === "closed" ? "cancelado"
    : a.lifecycleStatus === "partnership" || a.lifecycleStatus === "pilot" ? "cortesia"
    : a.isOverdue ? "atrasado" : "em_dia",
  monthlyFee: monthlyFee(a),
  planId: a.platformPlan,
  startedAt: a.createdAt,
  lastSeenAt: a.lastSeenAt,
});

export const useAcademies = () => useQuery({ queryKey: ["fit:academies"], queryFn: listAcademies, refetchInterval: 30_000 });
