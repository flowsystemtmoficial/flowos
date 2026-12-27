"use client";

// CRM > Leads: a sala de guerra dos leads (`gt_leads`) do produto ImobGrowth.
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { Radar as RadarIcon } from "lucide-react";
import { MotionConfig } from "motion/react";
import { useState } from "react";
import { mutate, query } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import type { Obj } from "@/lib/gestao/mapping";
import { Btn, Card, Empty, Page, QueryState, inputClass } from "@/components/imobgrowth/app/ui";
import { Board } from "./leads/Board";
import { LeadSheet } from "./leads/LeadSheet";
import { NextTarget } from "./leads/NextTarget";
import { Pipeline } from "./leads/Pipeline";
import { FollowUps, Queue } from "./leads/Queue";
import { attackOrder, freshTargets, inDays, isDue, toLead, type Lead, type Status } from "./leads/rules";
import { useOutreach } from "./leads/useOutreach";
import { useSweep } from "./leads/useSweep";
import { Radar } from "./maps/Radar";
import { Chips } from "./parts";
import { P } from "@/lib/gestao/product";

const PRODUCT = P.leadsProduct;
const KEY = ["gt_leads", "crm"];
const VIEWS = { fila: "Fila de ataque", quadro: "Quadro", mapa: "Território" };

const plain = (text: string) => text.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase();

export function ProspectingScreen() {
  const [stage, setStage] = useState<Status | "">("");
  const [search, setSearch] = useState("");
  const [view, setView] = useState("fila");
  const [openId, setOpenId] = useState("");
  const [turn, setTurn] = useState(0);
  const outreach = useOutreach();
  const sweep = useSweep();
  const client = useQueryClient();
  const { run } = useAction();
  const q = useQuery({ queryKey: KEY, queryFn: () => query<Obj[]>("gt_leads:list", { productId: PRODUCT }) });
  const metrics = useQuery({ queryKey: ["gt_leads:metrics"], queryFn: () => query<Record<string, number>>("gt_leads:metrics", { productId: PRODUCT }) });

  const leads = (q.data ?? []).map(toLead);
  const term = plain(search.trim());
  const found = term ? leads.filter((l) => plain([l.name, l.address, l.phone, l.whatsapp, l.niche, l.city].join(" ")).includes(term)) : leads;
  const listed = attackOrder(stage ? found.filter((l) => l.status === stage) : found);
  const fresh = freshTargets(leads);
  const target = fresh.length ? fresh[turn % fresh.length] : undefined;
  const open = leads.find((l) => l.id === openId);
  const located = listed.filter((l) => l.latitude != null && l.longitude != null);

  const move = (lead: Lead, status: Status) => {
    const patch = { status, ...(lead.status === "novo" && status === "contatado" ? { nextActionDate: inDays(2) } : {}) };
    // O card muda de coluna na hora; a consulta confirma depois.
    client.setQueryData<Obj[]>(KEY, (rows) => rows?.map((r) => (r._id === lead.id ? { ...r, ...patch } : r)));
    void run(() => mutate("gt_leads:update", { id: lead.id, ...patch })).then(() => client.invalidateQueries({ queryKey: KEY }));
  };

  return (
    <MotionConfig reducedMotion="user">
      <Page title={`${P.name} · Leads`} subtitle="Saiba quem abordar, o que falar e quando voltar."
        actions={
          <div className="flex flex-wrap items-center justify-end gap-3">
            {sweep.ready && <span className="text-xs text-muted-foreground">{sweep.target}</span>}
            <Btn loading={sweep.sweeping} disabled={!sweep.ready} onClick={sweep.sweep}><RadarIcon className="size-4" /> Varrer território</Btn>
          </div>
        }>
        <QueryState q={q} />
        {q.data && (
          <>
            <NextTarget target={target} waiting={fresh.length} outreach={outreach} sweep={sweep} onOpen={setOpenId}
              onSkip={() => setTurn(turn + 1)}
              onShuffle={() => setTurn(turn + 1 + Math.floor(Math.random() * (fresh.length - 1)))} />
            <FollowUps leads={leads.filter(isDue)} outreach={outreach} onOpen={setOpenId} />
            {metrics.data && <Pipeline counts={metrics.data} value={stage} onChange={setStage} />}

            <div className="flex flex-wrap items-center justify-between gap-2">
              <Chips options={VIEWS} value={view} onChange={setView} />
              <input className={`${inputClass} max-w-xs`} placeholder="Buscar lead" aria-label="Buscar lead" value={search} onChange={(e) => setSearch(e.target.value)} />
            </div>

            {view === "fila" && <Queue leads={listed} outreach={outreach} onOpen={setOpenId} />}
            {view === "quadro" && <Board leads={attackOrder(found)} onMove={move} onOpen={setOpenId} />}
            {view === "mapa" && (located.length
              ? <Card><Radar targets={located} searching={false} searched focus={openId} onFocus={setOpenId} /></Card>
              : <Empty>Nenhum lead com localização. Os importados do Google Maps aparecem aqui.</Empty>)}
          </>
        )}
        {open && <LeadSheet key={open.id} lead={open} outreach={outreach} onClose={() => setOpenId("")} />}
      </Page>
    </MotionConfig>
  );
}
