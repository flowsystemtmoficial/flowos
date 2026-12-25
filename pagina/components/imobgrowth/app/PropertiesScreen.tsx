"use client";

import { Home, Star } from "lucide-react";
import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { useContext, useState } from "react";
import { toast } from "sonner";
import { Acting, useAction, useImob, useProperties, useTenant } from "@/lib/imob-app/queries";
import { PROPERTY_STATUSES, PROPERTY_TYPES, PURPOSES, priceText, siteUrl, type Property } from "@/lib/imob-app/types";
import { cn } from "@/lib/utils";
import { Btn, Card, Empty, Page, Pill, QueryState, Select, copy, inputClass } from "./ui";

export default function PropertiesScreen() {
  const properties = useProperties();
  const { base } = useContext(Acting);
  const tenant = useTenant().data!;
  const shares = useImob<{ propertyId: string }[]>("listMyShares");
  const { save } = useAction();
  const [f, setF] = useState({ search: "", status: "", purpose: "", type: "" });
  const [onlyPending, setOnlyPending] = useState(useSearchParams().has("pendentes"));
  const pending = (properties.data ?? []).filter((p) => p.pendingApproval).length;
  const [dragId, setDragId] = useState<string | null>(null);
  const set = (k: keyof typeof f) => (e: { target: { value: string } }) => setF({ ...f, [k]: e.target.value });

  const all = properties.data ?? [];
  const filtered = onlyPending || Object.values(f).some(Boolean);
  const term = f.search.trim().toLowerCase();
  const list = all.filter(
    (p) =>
      (!onlyPending || p.pendingApproval) &&
      (!f.status || p.status === f.status) && (!f.purpose || p.purpose === f.purpose) && (!f.type || p.propertyType === f.type) &&
      (!term || `${p.title} ${p.neighborhood} ${p.city}`.toLowerCase().includes(term)),
  );
  // Reordenar só sem filtros: a ordem é a mesma do site.
  const sortable = tenant.isManager && !filtered;
  const shared = new Set(shares.data?.map((s) => s.propertyId));

  function moveTo(id: string, index: number) {
    const ids = all.map((p) => p._id).filter((x) => x !== id);
    ids.splice(Math.max(0, Math.min(index, ids.length)), 0, id);
    void save("reorderProperties", { ids });
  }

  return (
    <Page
      title="Imóveis"
      subtitle={`${all.length} no portfólio · ${all.filter((p) => p.status === "available").length} disponíveis`}
      actions={<Link href={`${base}/novo`}><Btn>Novo imóvel</Btn></Link>}
    >
      <div className="flex flex-wrap gap-2">
        <input className={cn(inputClass, "max-w-xs")} placeholder="Título, bairro ou cidade" value={f.search} onChange={set("search")} />
        <Select className="max-w-44" placeholder="Todos os status" options={PROPERTY_STATUSES} value={f.status} onChange={set("status")} />
        <Select className="max-w-40" placeholder="Venda e aluguel" options={PURPOSES} value={f.purpose} onChange={set("purpose")} />
        <Select className="max-w-52" placeholder="Todos os tipos" options={PROPERTY_TYPES} value={f.type} onChange={set("type")} />
        {(pending > 0 || onlyPending) && <Btn variant={onlyPending ? "primary" : "ghost"} onClick={() => setOnlyPending(!onlyPending)}>Em aprovação ({pending})</Btn>}
      </div>
      <QueryState q={properties} />
      {properties.data && list.length === 0 && <Empty>{filtered ? "Nenhum imóvel com esses filtros." : "Cadastre o primeiro imóvel: ele aparece na hora no seu site."}</Empty>}
      <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3 2xl:grid-cols-4">
        {list.map((p, i) => (
          <div
            key={p._id}
            draggable={sortable}
            onDragStart={() => setDragId(p._id)}
            onDragOver={(e) => sortable && e.preventDefault()}
            onDrop={() => { if (sortable && dragId && dragId !== p._id) moveTo(dragId, i); setDragId(null); }}
          >
            <PropertyCard p={p} url={`${siteUrl(tenant)}/${p.slug}`} manager={tenant.isManager} shared={shared.has(p._id)}
              onMove={sortable ? (delta) => moveTo(p._id, i + delta) : undefined} />
          </div>
        ))}
      </div>
    </Page>
  );
}

function PropertyCard({ p, url, manager, shared, onMove }: { p: Property; url: string; manager: boolean; shared: boolean; onMove?: (delta: number) => void }) {
  const { save } = useAction();
  const { base } = useContext(Acting);
  const action = "cursor-pointer text-xs font-semibold text-primary";
  return (
    <Card className="flex h-full flex-col overflow-hidden p-0">
      <Link href={`${base}/${p._id}`} className="relative block aspect-video bg-muted">
        {p.photoUrls?.[0] ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={p.photoUrls[0]} alt="" loading="lazy" className="size-full object-cover" />
        ) : (
          <Home className="absolute inset-0 m-auto size-8 text-muted-foreground" />
        )}
      </Link>
      <div className="flex flex-1 flex-col gap-2 p-3">
        <div className="flex items-start justify-between gap-2">
          <p className="line-clamp-2 text-sm font-semibold">{p.title}</p>
          <button type="button" aria-label="Destaque no site" className="cursor-pointer" onClick={() => void save("updateProperty", { id: p._id, featured: !p.featured })}>
            <Star className={cn("size-4", p.featured ? "fill-amber-400 text-amber-400" : "text-muted-foreground")} />
          </button>
        </div>
        <p className="text-lg font-bold">{priceText(p)}</p>
        <p className="text-xs text-muted-foreground">
          {[p.neighborhood, p.city, p.bedrooms ? `${p.bedrooms} qtos` : "", Number(p.areaM2) ? `${Number(p.areaM2)} m²` : ""].filter(Boolean).join(" · ")}
        </p>
        <div className="flex flex-wrap gap-1">
          {p.pendingApproval && <Pill color="#2563EB">Em aprovação</Pill>}
          <Pill>{PROPERTY_STATUSES[p.status]}</Pill>
          <Pill>{PURPOSES[p.purpose]}</Pill>
          {shared && <Pill color="#A78BFA">Na comunidade</Pill>}
        </div>
        {p.pendingApproval && manager && (
          <div className="flex gap-2">
            <Btn className="flex-1 py-1.5" onClick={() => void save("approveProperty", { id: p._id, approve: true }, "Imóvel aprovado")}>Aprovar</Btn>
            <Btn variant="danger" className="py-1.5" onClick={() => confirm("Recusar deixa o imóvel oculto. Continuar?") && void save("approveProperty", { id: p._id, approve: false }, "Imóvel recusado")}>Recusar</Btn>
          </div>
        )}
        <p className="text-xs text-muted-foreground">30 dias: {p.leads30d ?? 0} contato(s) · {p.whatsapp30d ?? 0} clique(s) no WhatsApp</p>
        <div className="mt-auto flex flex-wrap items-center gap-3 border-t border-border pt-2">
          <Link href={`${base}/${p._id}`} className={action}>Editar</Link>
          <button type="button" className={action} onClick={() => void copy(url, toast.success)}>Copiar link</button>
          <a className={action} target="_blank" rel="noreferrer" href={`https://wa.me/?text=${encodeURIComponent(`${p.title}\n${url}`)}`}>WhatsApp</a>
          {onMove && (
            <span className="ml-auto flex gap-2">
              <button type="button" className={action} aria-label="Mover para antes" onClick={() => onMove(-1)}>←</button>
              <button type="button" className={action} aria-label="Mover para depois" onClick={() => onMove(1)}>→</button>
            </span>
          )}
          {manager && (
            <button type="button" className="cursor-pointer text-xs font-semibold text-red-500"
              onClick={() => confirm(`"${p.title}" sai do app e do site. Essa ação não pode ser desfeita.`) && void save("deleteProperty", { id: p._id }, "Imóvel excluído")}>
              Excluir
            </button>
          )}
        </div>
      </div>
    </Card>
  );
}
