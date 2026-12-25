"use client";

// Extração de leads no Google Maps (`gt_leads:searchPlaces`) e importação para o CRM.
import Link from "next/link";
import { useState } from "react";
import { toast } from "sonner";
import { mutate, query } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { useAln } from "@/lib/imob-gestao/queries";
import { Btn, Card, Empty, Field, Page, Pill, Select, inputClass } from "../app/ui";

const SEGMENTS = ["Imobiliária", "Corretor de imóveis", "Construtora", "Incorporadora", "Loteadora", "Administradora de imóveis"];
const CSV: [string, string][] = [
  ["Nome", "name"], ["Telefone", "phone"], ["Endereço", "address"], ["Website", "website"], ["Instagram", "instagram"],
  ["Avaliação", "rating"], ["Reviews", "userRatingCount"], ["Link Maps", "googleMapsUri"], ["Nicho", "niche"], ["Cidade", "city"],
];

type Place = Record<string, unknown>;
const s = (p: Place, k: string) => String(p[k] ?? "");
const href = (url: string) => (/^https?:\/\//.test(url) ? url : `https://${url}`);

export function MapsScreen() {
  const [city, setCity] = useState("");
  const [segments, setSegments] = useState(["Imobiliária"]);
  const [whatsapp, setWhatsapp] = useState(true);
  const [results, setResults] = useState<Place[] | null>(null);
  const [selected, setSelected] = useState<number[]>([]);
  const [searching, setSearching] = useState(false);
  const { busy, run } = useAction();
  const [marketId, setMarketId] = useState("");
  const markets = useAln<{ markets?: { id: string; name: string }[] }>("listBusinessMarkets").data?.markets ?? [];
  const importable = (results ?? []).map((p, i) => (p.alreadyImported ? -1 : i)).filter((i) => i >= 0);
  const all = importable.length > 0 && importable.every((i) => selected.includes(i));

  const search = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!segments.length) return void toast.error("Selecione ao menos um segmento imobiliário.");
    setSearching(true);
    setResults(null);
    setSelected([]);
    try {
      const lists = await Promise.all(segments.map((niche) => query<Place[]>("gt_leads:searchPlaces", {
        niche, city: city.trim(), query: `${niche} em ${city.trim()}`, productId: "imobgrowth", requireWhatsapp: whatsapp,
      })));
      // Une os segmentos sem repetir a mesma empresa.
      const seen = new Map<string, Place>();
      for (const p of lists.flatMap((l) => l ?? [])) {
        const key = s(p, "googlePlaceId") || `${s(p, "name")}|${s(p, "address")}`;
        if (!seen.has(key)) seen.set(key, p);
      }
      const list = [...seen.values()];
      setResults(list);
      setSelected(list.map((p, i) => (p.alreadyImported ? -1 : i)).filter((i) => i >= 0));
    } catch (error) {
      toast.error(`Erro na busca no Google Maps: ${(error as Error).message}`);
    } finally {
      setSearching(false);
    }
  };

  const importSelected = () =>
    void run(async () => {
      const leads = selected.map((i) => results![i]);
      const result = await mutate<{ imported?: number; skipped?: number }>("gt_leads:importBatch", { leads });
      // Opcional: os mesmos leads no CRM do mercado escolhido.
      let failed = 0;
      for (const p of marketId ? leads : []) {
        await mutate("alinhamento:saveBusinessLead", {
          name: s(p, "name") || "Empresa Maps", contact_name: s(p, "name"), contact_phone: s(p, "phone"), market_id: marketId, status: "novo",
          notes: `Extraído via Google Maps · Cidade: ${city.trim()} · Endereço: ${s(p, "address")} · Site: ${s(p, "website") || "Sem site"}`,
        }).catch(() => failed++);
      }
      if (failed) toast.error(`${failed} leads não entraram no mercado.`);
      setResults((list) => list!.map((p, i) => (selected.includes(i) ? { ...p, alreadyImported: true } : p)));
      setSelected([]);
      toast.success(`${result?.imported ?? 0} leads importados (${result?.skipped ?? 0} já existiam).`);
    });

  const download = () => {
    const cell = (v: unknown) => {
      const text = String(v ?? "");
      // Texto de terceiros não pode virar fórmula na planilha.
      return `"${(/^[=+\-@]/.test(text) && !/^\+?[\d\s()-]+$/.test(text) ? `'${text}` : text).replace(/"/g, '""')}"`;
    };
    const csv = [CSV.map(([label]) => label).join(","), ...results!.map((p) => CSV.map(([, k]) => cell(p[k])).join(","))].join("\n");
    const url = URL.createObjectURL(new Blob(["\uFEFF" + csv], { type: "text/csv;charset=utf-8" }));
    const a = document.createElement("a");
    a.href = url;
    a.download = "leads-google-maps.csv";
    a.click();
    URL.revokeObjectURL(url);
  };

  return (
    <Page title="ImobGrowth · Extração Maps" subtitle="Imobiliárias, corretores e construtoras por cidade (Google Places)."
      actions={<Link href="/gestao/prospeccao"><Btn variant="ghost">Funil de prospecção</Btn></Link>}>
      <Card>
        <form className="space-y-3" onSubmit={search}>
          <Field label="Cidade / Região"><input className={inputClass} required placeholder="Itapipoca - CE" value={city} onChange={(e) => setCity(e.target.value)} /></Field>
          <div className="flex flex-wrap gap-3 text-sm">
            {SEGMENTS.map((seg) => (
              <label key={seg} className="flex cursor-pointer items-center gap-2">
                <input type="checkbox" className="size-4" checked={segments.includes(seg)}
                  onChange={(e) => setSegments(e.target.checked ? [...segments, seg] : segments.filter((x) => x !== seg))} />
                {seg}
              </label>
            ))}
          </div>
          <label className="flex cursor-pointer items-center gap-2 text-sm">
            <input type="checkbox" className="size-4" checked={whatsapp} onChange={(e) => setWhatsapp(e.target.checked)} /> Só com WhatsApp
          </label>
          <Btn type="submit" loading={searching}>Buscar no Maps</Btn>
        </form>
      </Card>
      {results && !results.length && <Empty>Nenhum resultado para essa busca.</Empty>}
      {results && results.length > 0 && (
        <Card className="space-y-2">
          <div className="flex flex-wrap items-center justify-between gap-2">
            <label className="flex cursor-pointer items-center gap-2 text-sm">
              <input type="checkbox" className="size-4" checked={all} onChange={() => setSelected(all ? [] : importable)} />
              {results.length} resultados · {selected.length} selecionados
            </label>
            <div className="flex flex-wrap items-center gap-2">
              {markets.length > 0 && (
                <Select aria-label="Registrar também no mercado" placeholder="Sem mercado" options={Object.fromEntries(markets.map((m) => [String(m.id), m.name]))}
                  value={marketId} onChange={(e) => setMarketId(e.target.value)} />
              )}
              <Btn variant="ghost" onClick={download}>Baixar CSV</Btn>
              <Btn loading={busy} disabled={!selected.length} onClick={importSelected}>Importar {selected.length} para o CRM</Btn>
            </div>
          </div>
          {results.map((p, i) => (
            <div key={i} className="flex items-start gap-3 border-t border-border pt-2">
              <input type="checkbox" className="mt-1 size-4" aria-label={`Selecionar ${s(p, "name")}`} disabled={!!p.alreadyImported} checked={selected.includes(i)}
                onChange={(e) => setSelected(e.target.checked ? [...selected, i] : selected.filter((x) => x !== i))} />
              <div className="min-w-0 flex-1">
                <div className="flex flex-wrap items-center gap-2 text-sm font-semibold">
                  {s(p, "name") || "Sem nome"} {!!p.alreadyImported && <Pill color="#10B981">já importado</Pill>}
                </div>
                <div className="text-xs text-muted-foreground">
                  {[s(p, "phone") || "Sem telefone", s(p, "address"), p.rating ? `${s(p, "rating")} ★ (${s(p, "userRatingCount")})` : "", s(p, "instagram")].filter(Boolean).join(" · ")}
                </div>
                <div className="flex gap-3 text-xs">
                  {s(p, "website") && <Link className="text-primary" target="_blank" rel="noopener noreferrer" href={href(s(p, "website"))}>Site</Link>}
                  {s(p, "googleMapsUri") && <Link className="text-primary" target="_blank" rel="noopener noreferrer" href={href(s(p, "googleMapsUri"))}>Maps</Link>}
                </div>
              </div>
            </div>
          ))}
        </Card>
      )}
    </Page>
  );
}
