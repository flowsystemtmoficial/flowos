"use client";

// Radar de Território: busca no Google Maps (`gt_leads:searchPlaces`), prioriza, aborda e importa para o CRM.
import { useQuery } from "@tanstack/react-query";
import { Radar as RadarIcon } from "lucide-react";
import Link from "next/link";
import { useEffect, useState } from "react";
import { toast } from "sonner";
import { mutate, query } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { parseFunnel, targets as funnelTargets } from "@/lib/imob-gestao/funnel";
import { str, type Obj } from "@/lib/imob-gestao/mapping";
import { INFRA_KEY, useAln } from "@/lib/imob-gestao/queries";
import { cn } from "@/lib/utils";
import { Btn, Card, Empty, Field, Page, Select, inputClass } from "../app/ui";
import { DEFAULT_MESSAGE, fillMessage, isMobile, leadKey, priority, type Place, type Target } from "./maps/lead";
import { MissionBar } from "./maps/MissionBar";
import { Radar } from "./maps/Radar";
import { TargetList } from "./maps/TargetList";
import { Chips } from "./parts";

const PRODUCT = "imobgrowth";
const SEGMENTS = ["Imobiliária", "Corretor de imóveis", "Construtora", "Incorporadora", "Loteadora", "Administradora de imóveis"];
const FILTERS = { todos: "Todos", quentes: "Quentes", semsite: "Sem site" };
const PRODUCTS = { lotes: "lotes", casas: "casas", "imóveis": "imóveis" };
const CSV: [string, keyof Target][] = [
  ["Nome", "name"], ["Telefone", "phone"], ["Endereço", "address"], ["Website", "website"], ["Instagram", "instagram"],
  ["Avaliação", "googleRating"], ["Reviews", "googleRatingCount"], ["Link Maps", "googleMapsUrl"], ["Nicho", "niche"], ["Cidade", "city"],
  ["Prioridade", "score"],
];
const RECENT_KEY = "ig-maps-recentes";
const APPROACHED_KEY = "ig-maps-abordados";

type Search = { city: string; segments: string[] };

const today = () => new Date().toLocaleDateString("sv-SE");
function stored<T>(key: string, fallback: T): T {
  try {
    return (JSON.parse(localStorage.getItem(key) ?? "null") as T) ?? fallback;
  } catch {
    return fallback;
  }
}

export function MapsScreen() {
  const [city, setCity] = useState("");
  const [segments, setSegments] = useState(["Imobiliária"]);
  const [results, setResults] = useState<Place[] | null>(null);
  const [selected, setSelected] = useState<string[]>([]);
  const [searching, setSearching] = useState(false);
  const [filter, setFilter] = useState("todos");
  const [mobileOnly, setMobileOnly] = useState(true);
  const [focus, setFocus] = useState("");
  const [marketId, setMarketId] = useState("");
  const [product, setProduct] = useState("lotes");
  const [draft, setDraft] = useState<string | null>(null);
  const [recent, setRecent] = useState<Search[]>([]);
  const [approached, setApproached] = useState<string[]>([]);
  const { busy, run } = useAction();

  useEffect(() => {
    setRecent(stored<Search[]>(RECENT_KEY, []));
    const saved = stored<{ day: string; keys: string[] } | null>(APPROACHED_KEY, null);
    if (saved?.day === today()) setApproached(saved.keys);
  }, []);

  const markets = useAln<{ markets?: { id: string; name: string }[] }>("listBusinessMarkets").data?.markets ?? [];
  const funnels = (useAln<Record<string, unknown>[]>("listFunis").data ?? []).map(parseFunnel)
    .filter((f) => f.kind !== "modelo" && f.infra === INFRA_KEY && f.estrategia === "presencial");
  const funnel = funnels.find((f) => f.status === "rodando") ?? funnels[0];
  const goal = Math.round((funnel && funnelTargets(funnel)[0]) || 30);
  const template = draft ?? (funnel?.etapas.find((e) => e.nome.trim().toLowerCase() === "abordagem")?.notas || DEFAULT_MESSAGE);
  const crm = useQuery({ queryKey: ["gt_leads", "missao"], queryFn: () => query<Obj[]>("gt_leads:list", { productId: PRODUCT }) });
  const listed = crm.data?.filter((l) => isMobile(str(l.whatsapp)) && !["perdido", "numero_invalido"].includes(str(l.status))).length ?? null;

  const all: Target[] = (results ?? []).map((p) => ({ ...p, ...priority(p), key: leadKey(p) })).sort((a, b) => b.score - a.score);
  const visible = all.filter((t) =>
    (!mobileOnly || isMobile(t.whatsapp)) && (filter !== "quentes" || t.tier === "quente") && (filter !== "semsite" || t.reasons.includes("sem site")));
  const importable = visible.filter((t) => !t.alreadyImported).map((t) => t.key);
  // Só importa o que está à vista: filtro escondido não leva lead junto.
  const chosen = visible.filter((t) => !t.alreadyImported && selected.includes(t.key));
  const allChosen = importable.length > 0 && chosen.length === importable.length;

  const search = async (target: Search) => {
    const where = target.city.trim();
    if (!where) return void toast.error("Informe a cidade ou região.");
    if (!target.segments.length) return void toast.error("Selecione ao menos um segmento imobiliário.");
    setSearching(true);
    setResults(null);
    setSelected([]);
    setFocus("");
    try {
      const lists = await Promise.all(SEGMENTS.filter((s) => target.segments.includes(s)).map((niche) => query<Place[]>("gt_leads:searchPlaces", {
        niche, city: where, query: `${niche} em ${where}`, productId: PRODUCT, requireWhatsapp: false,
      })));
      // Une os segmentos sem repetir a mesma empresa.
      const seen = new Map<string, Place>();
      for (const p of lists.flatMap((l) => l ?? [])) if (!seen.has(leadKey(p))) seen.set(leadKey(p), p);
      const list = [...seen.values()];
      setResults(list);
      setSelected(list.filter((p) => !p.alreadyImported && isMobile(p.whatsapp)).map(leadKey));
      const next = [{ city: where, segments: target.segments }, ...recent.filter((r) => r.city.toLowerCase() !== where.toLowerCase())].slice(0, 4);
      setRecent(next);
      localStorage.setItem(RECENT_KEY, JSON.stringify(next));
    } catch (error) {
      toast.error(`Erro na busca no Google Maps: ${(error as Error).message}`);
    } finally {
      setSearching(false);
    }
  };

  /** Importa para o CRM e, se houver mercado escolhido, registra lá também. */
  const importLeads = async (leads: Target[]) => {
    const result = await mutate<{ imported?: number; skipped?: number }>("gt_leads:importBatch", { leads });
    let failed = 0;
    for (const p of marketId ? leads : []) {
      await mutate("alinhamento:saveBusinessLead", {
        name: p.name || "Empresa Maps", contact_name: p.name ?? "", contact_phone: p.phone ?? "", market_id: marketId, status: "novo",
        notes: `Extraído via Google Maps · Cidade: ${p.city ?? ""} · Endereço: ${p.address ?? ""} · Site: ${p.website || "Sem site"}`,
      }).catch(() => failed++);
    }
    if (failed) toast.error(`${failed} leads não entraram no mercado.`);
    const keys = new Set(leads.map((l) => l.key));
    setResults((list) => list?.map((p) => (keys.has(leadKey(p)) ? { ...p, alreadyImported: true } : p)) ?? null);
    setSelected((current) => current.filter((k) => !keys.has(k)));
    return result;
  };

  const importSelected = () =>
    void run(async () => {
      const result = await importLeads(chosen);
      toast.success(`${result?.imported ?? 0} leads importados (${result?.skipped ?? 0} já existiam).`);
    });

  const approach = (t: Target) => {
    if (!approached.includes(t.key)) {
      const keys = [...approached, t.key];
      setApproached(keys);
      localStorage.setItem(APPROACHED_KEY, JSON.stringify({ day: today(), keys }));
    }
    void run(async () => {
      if (!t.alreadyImported) await importLeads([t]);
      await mutate("gt_leads:markContacted", { googlePlaceId: t.googlePlaceId, phone: t.phone, whatsapp: t.whatsapp });
    });
  };

  const download = () => {
    const cell = (v: unknown) => {
      const text = String(v ?? "");
      // Texto de terceiros não pode virar fórmula na planilha.
      return `"${(/^[=+\-@]/.test(text) && !/^\+?[\d\s()-]+$/.test(text) ? `'${text}` : text).replace(/"/g, '""')}"`;
    };
    const csv = [CSV.map(([label]) => label).join(","), ...visible.map((t) => CSV.map(([, k]) => cell(t[k])).join(","))].join("\n");
    const url = URL.createObjectURL(new Blob(["\uFEFF" + csv], { type: "text/csv;charset=utf-8" }));
    const a = document.createElement("a");
    a.href = url;
    a.download = "leads-google-maps.csv";
    a.click();
    URL.revokeObjectURL(url);
  };

  const toggle = (list: string[], value: string) => (list.includes(value) ? list.filter((x) => x !== value) : [...list, value]);

  return (
    <Page title="ImobGrowth · Radar de Território" subtitle="Ache quem vende imóvel na região, veja quem abordar primeiro e chame no WhatsApp."
      actions={<Link href="/gestao/prospeccao"><Btn variant="ghost">Funil de prospecção</Btn></Link>}>
      <MissionBar goal={goal} done={listed} today={approached.length} funnelId={funnel?.id} />

      <Card>
        <form className="space-y-3" onSubmit={(e) => { e.preventDefault(); void search({ city, segments }); }}>
          <div className="flex flex-wrap items-end gap-3">
            <Field label="Cidade / Região" className="min-w-60 flex-1">
              <input className={inputClass} required placeholder="Itapipoca - CE" value={city} onChange={(e) => setCity(e.target.value)} />
            </Field>
            <Btn type="submit" loading={searching}><RadarIcon className="size-4" /> Varrer território</Btn>
          </div>
          <div className="flex flex-wrap gap-2">
            {SEGMENTS.map((seg) => (
              <button key={seg} type="button" aria-pressed={segments.includes(seg)} onClick={() => setSegments(toggle(segments, seg))}
                className={cn("cursor-pointer rounded-full border px-3 py-1 text-xs font-semibold",
                  segments.includes(seg) ? "border-primary bg-primary/15" : "border-border text-muted-foreground hover:bg-muted")}>
                {seg}
              </button>
            ))}
          </div>
          {recent.length > 0 && (
            <div className="flex flex-wrap items-center gap-2 text-xs text-muted-foreground">
              Recentes:
              {recent.map((r) => (
                <button key={r.city} type="button" disabled={searching} className="cursor-pointer text-primary hover:underline"
                  onClick={() => { setCity(r.city); setSegments(r.segments); void search(r); }}>
                  {r.city}
                </button>
              ))}
            </div>
          )}
        </form>
      </Card>

      <div className={cn("grid gap-4", all.length > 0 && "lg:grid-cols-[minmax(0,2fr)_minmax(0,3fr)]")}>
        <Card className="self-start">
          <Radar targets={visible} searching={searching} searched={results !== null} focus={focus} onFocus={setFocus} />
        </Card>
        {all.length > 0 && (
          <Card className="space-y-3">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <Chips options={FILTERS} value={filter} onChange={setFilter} />
              <label className="flex cursor-pointer items-center gap-2 text-xs">
                <input type="checkbox" className="size-4" checked={mobileOnly} onChange={(e) => setMobileOnly(e.target.checked)} /> Só celular
              </label>
            </div>
            <label className="flex cursor-pointer items-center gap-2 text-xs text-muted-foreground">
              <input type="checkbox" className="size-4" checked={allChosen} disabled={!importable.length}
                onChange={() => setSelected(allChosen ? [] : importable)} />
              {visible.length} de {all.length} alvos · {chosen.length} selecionados
            </label>
            {!visible.length && <Empty>Nenhum alvo com esse filtro.</Empty>}
            <TargetList targets={visible} selected={selected} focus={focus} approached={approached}
              message={(t) => fillMessage(template, t, product)} onToggle={(key) => setSelected(toggle(selected, key))}
              onFocus={setFocus} onApproach={approach} />
          </Card>
        )}
      </div>

      {results && !results.length && <Empty>Nada no radar. Tente outra cidade ou marque mais segmentos.</Empty>}

      {all.length > 0 && (
        <Card className="space-y-3">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <span className="text-sm font-semibold">Mensagem de abordagem</span>
            <div className="flex items-center gap-2 text-xs text-muted-foreground">
              Trabalha com
              <Select aria-label="O que a empresa vende" className="w-auto" options={PRODUCTS} value={product} onChange={(e) => setProduct(e.target.value)} />
            </div>
          </div>
          <textarea className={inputClass} rows={3} aria-label="Mensagem de abordagem" value={template} onChange={(e) => setDraft(e.target.value)} />
          <p className="text-xs text-muted-foreground">
            [nome] e [lotes/casas] são preenchidos em cada envio. A edição vale só agora; para mudar de vez, edite a etapa Abordagem do funil.
          </p>
          <div className="flex flex-wrap items-center justify-end gap-2 border-t border-border pt-3">
            {markets.length > 0 && (
              <Select aria-label="Registrar também no mercado" placeholder="Sem mercado" className="w-auto"
                options={Object.fromEntries(markets.map((m) => [String(m.id), m.name]))} value={marketId} onChange={(e) => setMarketId(e.target.value)} />
            )}
            <Btn variant="ghost" disabled={!visible.length} onClick={download}>Baixar CSV</Btn>
            <Btn loading={busy} disabled={!chosen.length} onClick={importSelected}>Importar {chosen.length} para o CRM</Btn>
          </div>
        </Card>
      )}
    </Page>
  );
}
