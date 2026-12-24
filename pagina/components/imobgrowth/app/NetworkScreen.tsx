"use client";

import { useState } from "react";
import { useImob, useTenant } from "@/lib/imob-app/queries";
import { PROPERTY_TYPES, PURPOSES, priceText, whatsappUrl, type Property } from "@/lib/imob-app/types";
import { cn } from "@/lib/utils";
import { Btn, Card, Empty, Modal, Page, Pill, QueryState, inputClass } from "./ui";

type Shared = Property & { tenantName: string; creci?: string; creciState?: string; whatsapp?: string; commissionPercent?: number | string | null };

export default function NetworkScreen() {
  const list = useImob<Shared[]>("listNetwork");
  const me = useTenant().data!;
  const [search, setSearch] = useState("");
  const [open, setOpen] = useState<Shared | null>(null);
  const term = search.trim().toLowerCase();
  const items = (list.data ?? []).filter((p) => `${p.title} ${p.neighborhood} ${p.city} ${p.tenantName}`.toLowerCase().includes(term));
  const contact = (p: Shared) => whatsappUrl(p.whatsapp, `Olá! Sou da ${me.name} e tenho interesse em parceria no imóvel "${p.title}".`);
  return (
    <Page title="Comunidade" subtitle="Imóveis de parceiros abertos para negócio em conjunto">
      <input className={cn(inputClass, "max-w-sm")} placeholder="Título, bairro, cidade ou imobiliária" value={search} onChange={(e) => setSearch(e.target.value)} />
      <QueryState q={list} />
      {list.data && items.length === 0 && <Empty>Nenhum imóvel compartilhado por parceiros ainda.</Empty>}
      <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
        {items.map((p) => (
          <Card key={p._id} className="overflow-hidden p-0">
            <button type="button" className="block aspect-video w-full cursor-pointer bg-muted" onClick={() => setOpen(p)} aria-label={`Ver ${p.title}`}>
              {/* eslint-disable-next-line @next/next/no-img-element */}
              {p.photoUrls?.[0] && <img src={p.photoUrls[0]} alt="" loading="lazy" className="size-full object-cover" />}
            </button>
            <div className="space-y-2 p-3">
              <p className="text-sm font-semibold">{p.title}</p>
              <p className="text-lg font-bold">{priceText(p)}</p>
              <p className="text-xs text-muted-foreground">{[PROPERTY_TYPES[p.propertyType], PURPOSES[p.purpose], p.neighborhood, p.city].filter(Boolean).join(" · ")}</p>
              <p className="text-xs">{p.tenantName}{p.creci ? ` · CRECI ${p.creci}${p.creciState ? `/${p.creciState}` : ""}` : ""}</p>
              {p.commissionPercent != null && <Pill color="#34D399">Parceria {Number(p.commissionPercent)}%</Pill>}
              <div className="flex gap-2 pt-1">
                <Btn variant="ghost" onClick={() => setOpen(p)}>Detalhes</Btn>
                {p.whatsapp && <a href={contact(p)} target="_blank" rel="noreferrer"><Btn>Falar</Btn></a>}
              </div>
            </div>
          </Card>
        ))}
      </div>
      {open && (
        <Modal open onClose={() => setOpen(null)} title={open.title} wide>
          <div className="grid grid-cols-3 gap-2">
            {/* eslint-disable-next-line @next/next/no-img-element */}
            {open.photoUrls?.map((u) => <img key={u} src={u} alt="" className="aspect-square rounded-lg object-cover" />)}
          </div>
          <p className="whitespace-pre-wrap text-sm">{open.description}</p>
        </Modal>
      )}
    </Page>
  );
}
