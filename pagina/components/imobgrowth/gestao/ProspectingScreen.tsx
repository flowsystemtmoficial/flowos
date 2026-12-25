"use client";

// Funil de prospecção: os leads (`gt_leads`) do produto ImobGrowth.
import { useQuery } from "@tanstack/react-query";
import Link from "next/link";
import { useState } from "react";
import { toast } from "sonner";
import { mutate, query } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { str, type Obj } from "@/lib/imob-gestao/mapping";
import { whatsappUrl } from "@/lib/imob-gestao/tenants";
import { Btn, Card, Empty, Field, Modal, Page, Pill, QueryState, Select, inputClass } from "../app/ui";
import { Kpi } from "./parts";

const PRODUCT = "imobgrowth";
const STATUS = { novo: "Novo", contatado: "Contatado", interessado: "Interessado", demo: "Demo", cliente: "Cliente", perdido: "Perdido", numero_invalido: "Número inválido" };
const statusLabel = (s: string) => STATUS[s as keyof typeof STATUS] ?? s;
const href = (url: string) => (/^https?:\/\//.test(url) ? url : `https://${url}`);

export function ProspectingScreen() {
  const [status, setStatus] = useState("");
  const [search, setSearch] = useState("");
  const [lead, setLead] = useState<Obj | null>(null);
  const { busy, run } = useAction();
  const q = useQuery({
    queryKey: ["gt_leads", status, search],
    queryFn: () => query<Obj[]>("gt_leads:list", { productId: PRODUCT, ...(status ? { status } : {}), ...(search.trim() ? { search: search.trim() } : {}) }),
  });
  const metrics = useQuery({ queryKey: ["gt_leads:metrics"], queryFn: () => query<Record<string, number>>("gt_leads:metrics", { productId: PRODUCT }) });

  return (
    <Page title="ImobGrowth · Funil de prospecção" subtitle="Leads captados para abordar"
      actions={<Link href="/gestao/extracao-maps"><Btn variant="ghost">Buscar no Google Maps</Btn></Link>}>
      {metrics.data && (
        <div className="grid grid-cols-2 gap-3 md:grid-cols-4">
          <Kpi label="Total" value={metrics.data.total ?? 0} />
          <Kpi label="Novos" value={metrics.data.novo ?? 0} color="#3B82F6" />
          <Kpi label="Contatados" value={metrics.data.contatado ?? 0} color="#6366F1" />
          <Kpi label="Clientes" value={metrics.data.cliente ?? 0} color="#10B981" />
        </div>
      )}
      <div className="flex flex-wrap gap-2">
        <input className={`${inputClass} max-w-xs`} placeholder="Buscar lead" aria-label="Buscar lead" value={search} onChange={(e) => setSearch(e.target.value)} />
        <Select aria-label="Status" placeholder="Todos status" options={STATUS} value={status} onChange={(e) => setStatus(e.target.value)} />
        <Btn loading={busy} onClick={() => void run(async () => setLead(await query<Obj>("gt_leads:random", { productId: PRODUCT })))}>Sortear lead</Btn>
      </div>
      <QueryState q={q} />
      {q.data && !q.data.length && <Empty>Nenhum lead encontrado.</Empty>}
      <div className="space-y-2">
        {q.data?.map((l) => (
          <button key={str(l._id)} type="button" onClick={() => setLead(l)} className="w-full cursor-pointer rounded-xl border border-border p-3 text-left hover:bg-muted">
            <div className="flex flex-wrap items-center gap-2 text-sm font-semibold">{str(l.name) || "Lead"} <Pill>{statusLabel(str(l.status) || "novo")}</Pill></div>
            <div className="text-xs text-muted-foreground">{[str(l.whatsapp) || str(l.phone), str(l.city), str(l.niche)].filter(Boolean).join(" · ")}</div>
          </button>
        ))}
      </div>
      {lead && <LeadModal key={str(lead._id)} lead={lead} onClose={() => setLead(null)} />}
    </Page>
  );
}

function LeadModal({ lead, onClose }: { lead: Obj; onClose: () => void }) {
  const [f, setF] = useState({ status: str(lead.status) || "novo", niche: str(lead.niche), notes: str(lead.notes) });
  const { busy, run } = useAction();
  const id = str(lead._id);
  const done = async (fn: () => Promise<unknown>, ok: string) => {
    if (await run(async () => (await fn(), true), ok)) onClose();
  };
  const whatsapp = whatsappUrl(str(lead.whatsapp));
  const links: [string, string][] = [["Maps", str(lead.googleMapsUrl)], ["Site", str(lead.website)]];

  const convert = () =>
    void run(async () => {
      const r = await mutate<Obj>("imob:adminConvertLead", { leadId: id });
      toast.success(r?.alreadyConverted ? `Este lead já era cliente (${str(r.slug)}).` : `Cliente criado (${str(r?.slug)}) com teste grátis.`);
      onClose();
    });

  return (
    <Modal open onClose={onClose} title={str(lead.name) || "Lead"}>
      <div className="space-y-3">
        {str(lead.address) && <p className="text-sm text-muted-foreground">{str(lead.address)}</p>}
        <div className="flex flex-wrap gap-3 text-sm">
          {whatsapp && <a className="text-primary" href={whatsapp} target="_blank" rel="noreferrer">WhatsApp</a>}
          {links.filter(([, url]) => url).map(([label, url]) => <a key={label} className="text-primary" href={href(url)} target="_blank" rel="noreferrer">{label}</a>)}
        </div>
        <Field label="Status"><Select options={STATUS} value={f.status} onChange={(e) => setF({ ...f, status: e.target.value })} /></Field>
        <Field label="Nicho"><input className={inputClass} value={f.niche} onChange={(e) => setF({ ...f, niche: e.target.value })} /></Field>
        <Field label="Notas"><textarea className={inputClass} rows={4} value={f.notes} onChange={(e) => setF({ ...f, notes: e.target.value })} /></Field>
        <div className="flex flex-wrap gap-2">
          <Btn loading={busy} onClick={() => void done(() => mutate("gt_leads:update", { id, status: f.status, niche: f.niche.trim(), notes: f.notes.trim() }), "Lead salvo.")}>Salvar</Btn>
          {str(lead.status) !== "cliente" && <Btn variant="ghost" disabled={busy} onClick={convert}>Converter em cliente</Btn>}
          <Btn variant="danger" disabled={busy}
            onClick={() => window.confirm("Excluir este lead?") && void done(() => mutate("gt_leads:remove", { id }), "Lead excluído.")}>Excluir</Btn>
        </div>
      </div>
    </Modal>
  );
}
