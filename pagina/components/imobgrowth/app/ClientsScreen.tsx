"use client";

import Link from "next/link";
import { useState } from "react";
import { registerContact } from "@/lib/imob-app/api";
import { useLeads, useStages } from "@/lib/imob-app/queries";
import { dateTime, isClick, leadLabel, whatsappUrl, type Lead } from "@/lib/imob-app/types";
import { cn } from "@/lib/utils";
import { Card, Empty, Page, Pill, QueryState, inputClass } from "./ui";

export default function ClientsScreen() {
  const leads = useLeads();
  const stages = useStages();
  const [search, setSearch] = useState("");
  // Um cliente por telefone (ou e-mail); a lista já vem do mais recente para o mais antigo.
  const clients = new Map<string, { last: Lead; total: number }>();
  for (const l of leads.data ?? []) {
    if (isClick(l)) continue;
    const key = l.phone?.replace(/\D/g, "").slice(-8) || l.email?.toLowerCase() || l._id;
    const found = clients.get(key);
    if (found) found.total++;
    else clients.set(key, { last: l, total: 1 });
  }
  const term = search.trim().toLowerCase();
  const list = [...clients.values()].filter(({ last: l }) => `${l.name} ${l.phone} ${l.email}`.toLowerCase().includes(term));
  return (
    <Page title="Clientes" subtitle={`${clients.size} contatos`}>
      <input className={cn(inputClass, "max-w-sm")} placeholder="Buscar por nome, telefone ou e-mail" value={search} onChange={(e) => setSearch(e.target.value)} />
      <QueryState q={leads} />
      {leads.data && list.length === 0 && <Empty>Nenhum cliente por aqui ainda.</Empty>}
      <div className="grid gap-3 sm:grid-cols-2 xl:grid-cols-3">
        {list.map(({ last: l, total }) => (
          <Card key={l._id} className="space-y-2">
            <p className="font-semibold">{leadLabel(l)}</p>
            <p className="text-sm text-muted-foreground">{[l.phone, l.email].filter(Boolean).join(" · ")}</p>
            <div className="flex items-center gap-2 text-xs text-muted-foreground">
              <Pill color={stages.color(l.status)}>{stages.label(l.status)}</Pill>
              {dateTime(l.createdAt)}{total > 1 && ` · ${total} atendimentos`}
            </div>
            <div className="flex gap-4 text-sm font-semibold text-primary">
              <Link href={`/painel/atendimentos?lead=${l._id}`}>Abrir ficha</Link>
              {l.phone && <a href={whatsappUrl(l.phone)} onClick={() => registerContact(l._id)} target="_blank" rel="noreferrer">WhatsApp</a>}
            </div>
          </Card>
        ))}
      </div>
    </Page>
  );
}
