"use client";

// Sala de Guerra da BU: onde estou, o que faço agora, onde o funil trava e quanto falta para a meta.
import { useQuery } from "@tanstack/react-query";
import { RefreshCw } from "lucide-react";
import { motion, MotionConfig } from "motion/react";
import type { ReactNode } from "react";
import { query } from "@/lib/imob-app/api";
import type { Obj } from "@/lib/gestao/mapping";
import { INFRA_KEY, useAln } from "@/lib/gestao/queries";
import type { BuMetrics } from "@/lib/gestao/types";
import { Btn, Page, QueryState } from "@/components/imobgrowth/app/ui";
import { toLead } from "./leads/rules";
import { AttackFunnel } from "./overview/AttackFunnel";
import { Command } from "./overview/Command";
import { Economy, Tiles } from "./overview/Economy";
import { Mission } from "./overview/Mission";
import { funnelOf, missionOf } from "./overview/rules";
import { Trajectory } from "./overview/Trajectory";
import { P } from "@/lib/gestao/product";

export default function OverviewScreen() {
  const q = useAln<BuMetrics>("getBuMetrics", { key: INFRA_KEY });
  // Mesma chave e consulta da tela de Leads, para dividir o cache.
  const leads = useQuery({ queryKey: ["gt_leads", "crm"], queryFn: () => query<Obj[]>("gt_leads:list", { productId: P.leadsProduct }) });
  const data = q.data;
  const refresh = () => { void q.refetch(); void leads.refetch(); };
  return (
    <Page
      title={`${P.name} · Visão geral`}
      subtitle="Onde estamos, o que fazer agora e quanto falta."
      actions={
        <Btn variant="ghost" onClick={refresh} loading={q.isFetching} aria-label="Atualizar">
          {!q.isFetching && <RefreshCw className="size-4" />}
        </Btn>
      }
    >
      {data ? <WarRoom m={data} leads={leads.data} failed={leads.isError} /> : <QueryState q={q} />}
    </Page>
  );
}

function Rise({ order, children }: { order: number; children: ReactNode }) {
  return (
    <motion.div className="min-w-0" initial={{ opacity: 0, y: 16 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.4, delay: order * 0.08 }}>
      {children}
    </motion.div>
  );
}

function WarRoom({ m, leads, failed }: { m: BuMetrics; leads: Obj[] | undefined; failed: boolean }) {
  const funnel = leads ? funnelOf(leads.map(toLead)) : undefined;
  // Enquanto os leads carregam, não sugere jogada: a regra poderia trocar na cara do usuário.
  const mission = funnel || failed ? missionOf(m.kpis, funnel?.counts) : null;
  return (
    <MotionConfig reducedMotion="user">
      <Rise order={0}><Command m={m} /></Rise>
      <Rise order={1}><Mission mission={mission} /></Rise>
      <Rise order={2}><Tiles k={m.kpis} /></Rise>
      <div className="grid gap-5 xl:grid-cols-2">
        <Rise order={3}><AttackFunnel funnel={funnel} failed={failed} /></Rise>
        <Rise order={4}><Trajectory m={m} /></Rise>
      </div>
      <Rise order={5}><Economy rows={m.dre} note={m.observacao} /></Rise>
    </MotionConfig>
  );
}
