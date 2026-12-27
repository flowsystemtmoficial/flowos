"use client";

// Ficha lateral do lead.
import { MessageCircle } from "lucide-react";
import { useState } from "react";
import { toast } from "sonner";
import { Sheet, SheetContent, SheetDescription, SheetTitle } from "@/components/ui/sheet";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { str, type Obj } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { Btn, Field, Pill, inputClass } from "@/components/imobgrowth/app/ui";
import { TIER_COLOR, href } from "../maps/lead";
import { STATUS, STATUS_COLOR, type Lead, type Status } from "./rules";
import type { Outreach } from "./useOutreach";
import { P } from "@/lib/gestao/product";

type Edits = { status?: Status; niche?: string; notes?: string; date?: string };

const dateValue = (at: number | null) => (at ? new Date(at).toLocaleDateString("sv-SE") : "");

export function LeadSheet({ lead, outreach, onClose }: { lead: Lead; outreach: Outreach; onClose: () => void }) {
  // Só o que foi mexido é gravado: o WhatsApp muda status e data enquanto a ficha está aberta.
  const [edits, setEdits] = useState<Edits>({});
  const { busy, run } = useAction();
  const f = { status: lead.status, niche: lead.niche ?? "", notes: lead.notes, date: dateValue(lead.nextActionAt), ...edits };
  const url = outreach.link(lead);
  const links: [string, string][] = [["Maps", lead.googleMapsUrl ?? ""], ["Site", lead.website ?? ""]];

  const done = async (fn: () => Promise<unknown>, ok: string) => {
    if (await run(async () => (await fn(), true), ok)) onClose();
  };

  const save = () =>
    void done(() => mutate("gt_leads:update", {
      id: lead.id,
      ...(edits.status ? { status: edits.status } : {}),
      ...(edits.niche !== undefined ? { niche: edits.niche.trim() } : {}),
      ...(edits.notes !== undefined ? { notes: edits.notes.trim() } : {}),
      ...(edits.date !== undefined ? { nextActionDate: edits.date ? new Date(`${edits.date}T12:00`).getTime() : null } : {}),
    }), "Lead salvo.");

  const convert = () =>
    void run(async () => {
      const r = await mutate<Obj>("imob:adminConvertLead", { leadId: lead.id });
      toast.success(r?.alreadyConverted ? `Este lead já era cliente (${str(r.slug)}).` : `Cliente criado (${str(r?.slug)}) com teste grátis.`);
      onClose();
    });

  return (
    <Sheet open onOpenChange={(v) => !v && onClose()}>
      <SheetContent className="flex w-full flex-col gap-4 overflow-y-auto border-border text-foreground sm:max-w-md">
        <div className="space-y-2 pr-8">
          <SheetTitle>{lead.name}</SheetTitle>
          <SheetDescription>{lead.address || [lead.city, lead.niche].filter(Boolean).join(" · ") || "Sem endereço"}</SheetDescription>
          <div className="flex flex-wrap gap-1.5">
            <Pill color={TIER_COLOR[lead.tier]}>{lead.score} · {lead.tier}</Pill>
            {lead.reasons.map((r) => <Pill key={r}>{r}</Pill>)}
          </div>
        </div>

        {url && (
          <a href={url} target="_blank" rel="noopener noreferrer" onClick={() => outreach.contact(lead)}
            className="flex items-center justify-center gap-2 rounded-xl bg-emerald-600 px-4 py-3 font-bold text-white transition hover:bg-emerald-500">
            <MessageCircle className="size-5" /> Chamar no WhatsApp
          </a>
        )}
        <div className="flex flex-wrap gap-3 text-sm">
          {lead.phone && <a className="text-primary" href={`tel:${lead.phone}`}>Ligar {lead.phone}</a>}
          {links.filter(([, to]) => to).map(([label, to]) => <a key={label} className="text-primary" href={href(to)} target="_blank" rel="noreferrer">{label}</a>)}
        </div>

        <div className="space-y-1">
          <span className="text-xs font-medium text-muted-foreground">Etapa</span>
          <div className="flex flex-wrap gap-1.5">
            {(Object.keys(STATUS) as Status[]).map((s) => (
              <button key={s} type="button" aria-pressed={f.status === s} onClick={() => setEdits({ ...edits, status: s })}
                className={cn("cursor-pointer rounded-full border px-3 py-1 text-xs font-semibold", f.status !== s && "border-border text-muted-foreground hover:bg-muted")}
                style={f.status === s ? { borderColor: STATUS_COLOR[s], color: STATUS_COLOR[s], backgroundColor: `${STATUS_COLOR[s]}22` } : undefined}>
                {STATUS[s]}
              </button>
            ))}
          </div>
        </div>
        <Field label="Próximo retorno"><input type="date" className={inputClass} value={f.date} onChange={(e) => setEdits({ ...edits, date: e.target.value })} /></Field>
        <Field label="Nicho"><input className={inputClass} value={f.niche} onChange={(e) => setEdits({ ...edits, niche: e.target.value })} /></Field>
        <Field label="Notas"><textarea className={inputClass} rows={5} value={f.notes} onChange={(e) => setEdits({ ...edits, notes: e.target.value })} /></Field>

        <div className="flex flex-wrap gap-2">
          <Btn loading={busy} onClick={save}>Salvar</Btn>
          {P.id === "imobgrowth" && lead.status !== "cliente" && <Btn variant="ghost" disabled={busy} onClick={convert}>Converter em cliente</Btn>}
          <Btn variant="danger" disabled={busy} className="ml-auto"
            onClick={() => window.confirm("Excluir este lead?") && void done(() => mutate("gt_leads:remove", { id: lead.id }), "Lead excluído.")}>Excluir</Btn>
        </div>
      </SheetContent>
    </Sheet>
  );
}
