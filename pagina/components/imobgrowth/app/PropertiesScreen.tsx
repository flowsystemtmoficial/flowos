"use client";

import {
  ArrowLeft, ArrowRight, Camera, Copy, ExternalLink, LayoutGrid, List, MoreHorizontal, Pencil, Plus, Search, Send, Star, Trash2,
} from "lucide-react";
import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { useContext, useState } from "react";
import { toast } from "sonner";
import {
  DropdownMenu, DropdownMenuContent, DropdownMenuItem, DropdownMenuLabel, DropdownMenuSeparator, DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { Acting, useAction, useImob, useProperties, useTenant } from "@/lib/imob-app/queries";
import { PROPERTY_STATUSES, PROPERTY_TYPES, PURPOSES, priceText, siteUrl, type Property } from "@/lib/imob-app/types";
import { cn } from "@/lib/utils";
import { contacts, isActive, missing, score, scoreColor, shareUrl } from "./propertyQuality";
import { Btn, Card, Empty, Page, Pill, QueryState, Select, copy, inputClass } from "./ui";

/** Abas do topo: cada uma responde "o que eu preciso ver agora". */
const TABS: { key: string; label: string; match: (p: Property) => boolean; hideEmpty?: boolean }[] = [
  { key: "todos", label: "Todos", match: () => true },
  { key: "disponiveis", label: "Disponíveis", match: (p) => p.status === "available" },
  { key: "reservados", label: "Reservados", match: (p) => p.status === "reserved" },
  { key: "fechados", label: "Fechados", match: (p) => p.status === "sold" || p.status === "rented" },
  { key: "completar", label: "A completar", match: (p) => isActive(p) && score(p) < 100, hideEmpty: true },
  { key: "parados", label: "Sem contato em 30 dias", match: (p) => p.status === "available" && contacts(p) === 0, hideEmpty: true },
  { key: "pendentes", label: "Em aprovação", match: (p) => !!p.pendingApproval, hideEmpty: true },
  { key: "ocultos", label: "Ocultos", match: (p) => p.status === "hidden", hideEmpty: true },
];

const SORTS: Record<string, string> = {
  site: "Ordem do site", contatos: "Mais procurados", caros: "Maior preço", baratos: "Menor preço", qualidade: "Anúncios mais fracos",
};
const COMPARE: Record<string, (a: Property, b: Property) => number> = {
  contatos: (a, b) => contacts(b) - contacts(a),
  caros: (a, b) => Number(b.price || 0) - Number(a.price || 0),
  baratos: (a, b) => Number(a.price || 0) - Number(b.price || 0),
  qualidade: (a, b) => score(a) - score(b),
};

const VIEW_KEY = "imob_properties_view";
const STATUS_COLORS: Record<string, string> = { available: "#34A853", reserved: "#F59E0B", sold: "#A78BFA", rented: "#A78BFA", hidden: "#94A3B8" };
const iconButton = "flex size-9 shrink-0 cursor-pointer items-center justify-center rounded-lg border border-border hover:bg-muted";

export default function PropertiesScreen() {
  const properties = useProperties();
  const { base } = useContext(Acting);
  const tenant = useTenant().data!;
  const shares = useImob<{ propertyId: string }[]>("listMyShares");
  const { save } = useAction();
  const params = useSearchParams();
  const [tab, setTab] = useState(params.has("pendentes") ? "pendentes" : (params.get("foco") ?? "todos"));
  const [f, setF] = useState({ search: "", purpose: "", type: "" });
  const [sort, setSort] = useState("site");
  const [view, setView] = useState(() => (typeof window !== "undefined" && window.localStorage.getItem(VIEW_KEY)) || "grid");
  const [dragId, setDragId] = useState<string | null>(null);
  const set = (k: keyof typeof f) => (e: { target: { value: string } }) => setF({ ...f, [k]: e.target.value });
  const changeView = (v: string) => {
    window.localStorage.setItem(VIEW_KEY, v);
    setView(v);
  };

  const all = properties.data ?? [];
  const current = TABS.find((t) => t.key === tab) ?? TABS[0];
  const term = f.search.trim().toLowerCase();
  const list = all.filter(
    (p) =>
      current.match(p) && (!f.purpose || p.purpose === f.purpose) && (!f.type || p.propertyType === f.type) &&
      (!term || `${p.title} ${p.neighborhood} ${p.city}`.toLowerCase().includes(term)),
  );
  if (COMPARE[sort]) list.sort(COMPARE[sort]);
  const filtered = tab !== "todos" || Object.values(f).some(Boolean);
  // Reordenar só na ordem do site e sem filtros: a posição aqui é a mesma do site.
  const sortable = tenant.isManager && !filtered && sort === "site";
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
      actions={
        <>
          <a href={siteUrl(tenant)} target="_blank" rel="noreferrer">
            <Btn variant="ghost"><ExternalLink className="size-4" /> Ver site</Btn>
          </a>
          <Link href={`${base}/novo`}><Btn><Plus className="size-4" /> Novo imóvel</Btn></Link>
        </>
      }
    >
      <div className="flex gap-2 overflow-x-auto pb-1">
        {TABS.map((t) => {
          const count = all.filter(t.match).length;
          if (t.hideEmpty && count === 0 && tab !== t.key) return null;
          return (
            <button key={t.key} type="button" onClick={() => setTab(t.key)}
              className={cn("flex shrink-0 cursor-pointer items-center gap-2 rounded-full border border-border px-3.5 py-1.5 text-sm hover:bg-muted",
                tab === t.key && "border-primary bg-primary font-semibold text-primary-foreground hover:bg-primary")}>
              {t.label}
              <span className={cn("rounded-full px-1.5 text-xs font-bold", tab === t.key ? "bg-black/20" : "bg-muted")}>{count}</span>
            </button>
          );
        })}
      </div>

      <div className="flex flex-wrap items-center gap-2">
        <div className="relative min-w-52 flex-1">
          <Search className="pointer-events-none absolute left-3 top-1/2 size-4 -translate-y-1/2 text-muted-foreground" />
          <input className={cn(inputClass, "pl-9")} placeholder="Título, bairro ou cidade" value={f.search} onChange={set("search")} />
        </div>
        <Select className="max-w-40" placeholder="Venda e aluguel" options={PURPOSES} value={f.purpose} onChange={set("purpose")} />
        <Select className="max-w-48" placeholder="Todos os tipos" options={PROPERTY_TYPES} value={f.type} onChange={set("type")} />
        <Select className="max-w-52" aria-label="Ordenar" options={SORTS} value={sort} onChange={(e) => setSort(e.target.value)} />
        <div className="flex gap-1">
          {([["grid", "Em grade", LayoutGrid], ["list", "Em lista", List]] as const).map(([key, label, Icon]) => (
            <button key={key} type="button" aria-label={label} title={label} aria-pressed={view === key} onClick={() => changeView(key)}
              className={cn(iconButton, view === key && "border-primary text-primary")}>
              <Icon className="size-4" />
            </button>
          ))}
        </div>
      </div>

      <QueryState q={properties} />
      {properties.data && list.length === 0 && <Empty>{filtered ? "Nenhum imóvel com esses filtros." : "Cadastre o primeiro imóvel: ele aparece na hora no seu site."}</Empty>}
      <div className={view === "grid" ? "grid gap-4 sm:grid-cols-2 xl:grid-cols-3 2xl:grid-cols-4" : "space-y-2"}>
        {list.map((p, i) => (
          <div
            key={p._id}
            draggable={sortable}
            onDragStart={() => setDragId(p._id)}
            onDragOver={(e) => sortable && e.preventDefault()}
            onDrop={() => { if (sortable && dragId && dragId !== p._id) moveTo(dragId, i); setDragId(null); }}
          >
            <PropertyItem p={p} row={view === "list"} url={`${siteUrl(tenant)}/${p.slug}`} manager={tenant.isManager} shared={shared.has(p._id)}
              onMove={sortable ? (delta) => moveTo(p._id, i + delta) : undefined} />
          </div>
        ))}
      </div>
    </Page>
  );
}

type ItemProps = { p: Property; row: boolean; url: string; manager: boolean; shared: boolean; onMove?: (delta: number) => void };

function PropertyItem({ p, row, url, manager, shared, onMove }: ItemProps) {
  const { save } = useAction();
  const { base } = useContext(Acting);
  const href = `${base}/${p._id}`;
  const value = score(p);
  const photos = p.photoUrls?.length ?? 0;
  const closing = p.purpose === "sale" ? "sold" : "rented";

  const star = (
    <button type="button" aria-label="Destaque no site" title={p.featured ? "Remover destaque" : "Destacar no site"}
      className="flex size-8 shrink-0 cursor-pointer items-center justify-center rounded-full bg-black/55"
      onClick={() => void save("updateProperty", { id: p._id, featured: !p.featured })}>
      <Star className={cn("size-4", p.featured ? "fill-amber-400 text-amber-400" : "text-white")} />
    </button>
  );
  const photo = (
    <Link href={href} className={cn("relative block shrink-0 overflow-hidden bg-muted", row ? "h-20 w-32 rounded-lg" : "aspect-video w-full")}>
      {photos ? (
        // eslint-disable-next-line @next/next/no-img-element
        <img src={p.photoUrls![0]} alt="" loading="lazy" className="size-full object-cover transition group-hover:scale-105" />
      ) : (
        <Camera className="absolute inset-0 m-auto size-7 text-muted-foreground" />
      )}
      {!row && (
        <span className="absolute bottom-2 right-2 flex items-center gap-1 rounded-full bg-black/60 px-2 py-0.5 text-xs font-semibold text-white">
          <Camera className="size-3" /> {photos}
        </span>
      )}
    </Link>
  );
  const pills = (
    <div className="flex flex-wrap gap-1">
      {p.pendingApproval && <Pill color="#2563EB">Em aprovação</Pill>}
      <Pill color={STATUS_COLORS[p.status]}>{PROPERTY_STATUSES[p.status]}</Pill>
      <Pill>{PURPOSES[p.purpose]}</Pill>
      {shared && <Pill color="#A78BFA">Na comunidade</Pill>}
    </div>
  );
  const place = [p.neighborhood, p.city, p.bedrooms ? `${p.bedrooms} qtos` : "", Number(p.areaM2) ? `${Number(p.areaM2)} m²` : ""].filter(Boolean).join(" · ");
  const interest = (
    <p className={cn("text-xs", contacts(p) ? "font-semibold text-emerald-500" : "text-muted-foreground")}>
      {contacts(p) ? `${p.leads30d ?? 0} contato(s) · ${p.whatsapp30d ?? 0} no WhatsApp em 30 dias` : "Sem contatos em 30 dias"}
    </p>
  );
  const quality = isActive(p) && value < 100 && (
    <Link href={href} className="block space-y-1">
      <div className="h-1.5 rounded-full bg-muted">
        <div className="h-full rounded-full" style={{ width: `${value}%`, background: scoreColor(value) }} />
      </div>
      <p className="truncate text-xs text-muted-foreground" title={missing(p)}>Anúncio {value}% · falta {missing(p)}</p>
    </Link>
  );
  const approval = p.pendingApproval && manager && (
    <div className="flex gap-2">
      <Btn className="flex-1 py-1.5" onClick={() => void save("approveProperty", { id: p._id, approve: true }, "Imóvel aprovado")}>Aprovar</Btn>
      <Btn variant="danger" className="py-1.5" onClick={() => confirm("Recusar deixa o imóvel oculto. Continuar?") && void save("approveProperty", { id: p._id, approve: false }, "Imóvel recusado")}>Recusar</Btn>
    </div>
  );
  const actions = (
    <div className="flex items-center gap-2">
      <a className="inline-flex flex-1 items-center justify-center gap-2 whitespace-nowrap rounded-lg bg-primary px-3 py-2 text-sm font-semibold text-primary-foreground hover:opacity-90"
        target="_blank" rel="noreferrer" href={shareUrl(p, url)}>
        <Send className="size-4" /> Enviar
      </a>
      <button type="button" className={iconButton} aria-label="Copiar link" title="Copiar link" onClick={() => void copy(url, toast.success)}>
        <Copy className="size-4" />
      </button>
      <Link href={href} className={iconButton} aria-label="Editar" title="Editar"><Pencil className="size-4" /></Link>
      <DropdownMenu>
        <DropdownMenuTrigger aria-label="Mais ações" className={iconButton}><MoreHorizontal className="size-4" /></DropdownMenuTrigger>
        <DropdownMenuContent align="end" className="w-52">
          <DropdownMenuLabel className="text-xs font-normal text-muted-foreground">Marcar como</DropdownMenuLabel>
          {["available", "reserved", closing, "hidden"].filter((s) => s !== p.status).map((s) => (
            <DropdownMenuItem key={s} className="cursor-pointer gap-2" onSelect={() => void save("updateProperty", { id: p._id, status: s }, "Status atualizado")}>
              <span className="size-2 rounded-full" style={{ background: STATUS_COLORS[s] }} /> {PROPERTY_STATUSES[s]}
            </DropdownMenuItem>
          ))}
          {onMove && (
            <>
              <DropdownMenuSeparator />
              <DropdownMenuItem className="cursor-pointer gap-2" onSelect={() => onMove(-1)}><ArrowLeft className="size-4" /> Mover para antes</DropdownMenuItem>
              <DropdownMenuItem className="cursor-pointer gap-2" onSelect={() => onMove(1)}><ArrowRight className="size-4" /> Mover para depois</DropdownMenuItem>
            </>
          )}
          {manager && (
            <>
              <DropdownMenuSeparator />
              <DropdownMenuItem className="cursor-pointer gap-2 text-red-500"
                onSelect={() => confirm(`"${p.title}" sai do app e do site. Essa ação não pode ser desfeita.`) && void save("deleteProperty", { id: p._id }, "Imóvel excluído")}>
                <Trash2 className="size-4" /> Excluir
              </DropdownMenuItem>
            </>
          )}
        </DropdownMenuContent>
      </DropdownMenu>
    </div>
  );

  if (row) {
    return (
      <Card className="group flex flex-wrap items-center gap-3 p-2">
        {photo}
        <div className="min-w-48 flex-1 space-y-1">
          <Link href={href} className="block truncate text-sm font-semibold">{p.title}</Link>
          <p className="truncate text-xs text-muted-foreground">{place}</p>
          {pills}
        </div>
        <div className="w-56 space-y-1">
          <p className="font-bold">{priceText(p)}</p>
          {interest}
          {quality}
        </div>
        <div className="flex items-center gap-2">
          {star}
          <div className="w-60">{approval || actions}</div>
        </div>
      </Card>
    );
  }

  return (
    <Card className="group flex h-full flex-col overflow-hidden p-0 hover:border-primary">
      <div className="relative">
        {photo}
        <div className="absolute right-2 top-2">{star}</div>
      </div>
      <div className="flex flex-1 flex-col gap-2 p-3">
        <p className="text-xl font-bold tracking-tight">{priceText(p)}</p>
        <div>
          <Link href={href} className="line-clamp-1 text-sm font-semibold">{p.title}</Link>
          <p className="truncate text-xs text-muted-foreground">{place}</p>
        </div>
        {pills}
        {interest}
        {quality}
        <div className="mt-auto space-y-2 pt-1">
          {approval}
          {actions}
        </div>
      </div>
    </Card>
  );
}
