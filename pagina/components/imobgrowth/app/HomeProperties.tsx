"use client";

// Início de quem não usa a Agenda: vender mais com a vitrine (divulgar, melhorar anúncios, ver o que puxa contato).
import { Camera, Copy, ExternalLink, Flame, Globe, Home, Plus, RefreshCw, Send, Sparkles } from "lucide-react";
import Link from "next/link";
import { useState } from "react";
import { toast } from "sonner";
import { useMyScreens, useProperties, useTenant } from "@/lib/imob-app/queries";
import { PURPOSES, money, priceText, siteUrl, type Property } from "@/lib/imob-app/types";
import { contacts, isActive, missing, score, scoreColor } from "./propertyQuality";
import { Btn, Card, QueryState, copy } from "./ui";

type Health = { pending: number; expiring: number; outdated: number };

const plural = (n: number, one: string, many: string) => `${n} ${n === 1 ? one : many}`;
const whatsapp = (text: string) => `https://wa.me/?text=${encodeURIComponent(text)}`;

const linkButton = "inline-flex items-center justify-center gap-2 rounded-lg px-3.5 py-2 text-sm font-semibold transition";
const primaryLink = `${linkButton} bg-primary text-primary-foreground hover:opacity-90`;
const ghostLink = `${linkButton} border border-border hover:bg-muted`;

function Cover({ p, className }: { p: Property; className: string }) {
  return p.photoUrls?.[0] ? (
    // eslint-disable-next-line @next/next/no-img-element
    <img src={p.photoUrls[0]} alt="" className={`${className} object-cover`} />
  ) : (
    <div className={`${className} flex items-center justify-center bg-muted text-muted-foreground`}><Camera className="size-5" /></div>
  );
}

export function HomeProperties({ health }: { health?: Health }) {
  const tenant = useTenant();
  const q = useProperties();
  const showSite = useMyScreens().allowed("site");
  const [turn, setTurn] = useState(() => Math.floor(Date.now() / 86_400_000));
  const [hour] = useState(() => new Date().getHours());
  if (!q.data || !tenant.data) return <QueryState q={q} />;

  const all = q.data;
  const site = siteUrl(tenant.data);
  const active = all.filter(isActive);
  const available = all.filter((p) => p.status === "available");
  const forSale = available.filter((p) => p.purpose === "sale").reduce((sum, p) => sum + Number(p.price || 0), 0);
  const total30 = all.reduce((sum, p) => sum + contacts(p), 0);
  const quality = active.length ? Math.round(active.reduce((sum, p) => sum + score(p), 0) / active.length) : 0;
  const incomplete = active.filter((p) => score(p) < 100).sort((a, b) => score(a) - score(b));
  const ranking = all.filter((p) => contacts(p) > 0).sort((a, b) => contacts(b) - contacts(a)).slice(0, 5);
  // Quem tem foto e menos contato aparece primeiro; a sugestão muda a cada dia.
  const pool = available.filter((p) => !p.pendingApproval && p.photoUrls?.length).sort((a, b) => contacts(a) - contacts(b));
  const pick = pool.length ? pool[turn % pool.length] : undefined;
  const stale = health ? [
    [health.pending, "em aprovação", "?pendentes=1"], [health.expiring, "expirando", ""], [health.outdated, "desatualizados", ""],
  ].filter(([n]) => Number(n) > 0) : [];
  const first = (tenant.data.ownerName || tenant.data.name).trim().split(" ")[0];
  const hello = hour < 12 ? "Bom dia" : hour < 18 ? "Boa tarde" : "Boa noite";

  return (
    <div className="space-y-4">
      <Card className="flex flex-wrap items-center justify-between gap-4 bg-gradient-to-br from-primary/20 via-card to-card p-5">
        <div className="min-w-0 space-y-1">
          <h1 className="text-2xl font-bold tracking-tight">{hello}, {first}</h1>
          <p className="text-sm text-muted-foreground">
            {total30 > 0 ? `Sua vitrine gerou ${plural(total30, "contato", "contatos")} nos últimos 30 dias.` : "Divulgue seu site para começar a receber contatos."}
          </p>
          {showSite && <p className="flex items-center gap-1.5 truncate text-sm font-semibold text-primary"><Globe className="size-4 shrink-0" /> {site.replace("https://", "")}</p>}
        </div>
        <div className="flex flex-wrap gap-2">
          {showSite && (
            <>
              <a className={primaryLink} target="_blank" rel="noreferrer" href={whatsapp(`Veja os imóveis que separei: ${site}`)}><Send className="size-4" /> Divulgar site</a>
              <Btn variant="ghost" onClick={() => void copy(site, toast.success)}><Copy className="size-4" /> Copiar link</Btn>
              <a className={ghostLink} target="_blank" rel="noreferrer" href={site}><ExternalLink className="size-4" /> Abrir</a>
            </>
          )}
          <Link className={ghostLink} href="/painel/imoveis/novo"><Plus className="size-4" /> Novo imóvel</Link>
        </div>
      </Card>

      {all.length === 0 ? (
        <Card className="space-y-3 p-8 text-center">
          <Home className="mx-auto size-10 text-primary" />
          <h2 className="text-lg font-bold">Sua vitrine começa com o primeiro imóvel</h2>
          <p className="text-sm text-muted-foreground">1. Cadastre com boas fotos · 2. Publique no seu site · 3. Envie o link no WhatsApp</p>
          <Link className={primaryLink} href="/painel/imoveis/novo"><Plus className="size-4" /> Cadastrar imóvel</Link>
        </Card>
      ) : (
        <>
          <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
            {([
              ["Disponíveis", String(available.length), `de ${plural(all.length, "imóvel", "imóveis")}`],
              ["Carteira à venda", forSale > 0 ? money(forSale) : "—", "valor dos disponíveis"],
              ["Contatos em 30 dias", String(total30), "formulários e WhatsApp"],
              ["Qualidade dos anúncios", active.length ? `${quality}%` : "—", incomplete.length ? `${plural(incomplete.length, "anúncio", "anúncios")} a completar` : "tudo completo"],
            ] as const).map(([label, value, hint]) => (
              <Link key={label} href="/painel/imoveis">
                <Card className="h-full hover:border-primary">
                  <p className="text-xs font-semibold text-muted-foreground">{label}</p>
                  <p className="truncate text-3xl font-bold tracking-tight">{value}</p>
                  <p className="text-xs text-muted-foreground">{hint}</p>
                </Card>
              </Link>
            ))}
          </div>

          {stale.length > 0 && (
            <div className="flex flex-wrap gap-2">
              {stale.map(([n, label, search]) => (
                <Link key={label} href={`/painel/imoveis${search}`} className="rounded-full border border-amber-500/40 bg-amber-500/10 px-3 py-1 text-xs font-semibold text-amber-500">
                  {n} {label}
                </Link>
              ))}
            </div>
          )}

          <div className="grid items-start gap-4 lg:grid-cols-3">
            {pick && (
              <Card className="space-y-3">
                <div className="flex items-center justify-between gap-2">
                  <h2 className="flex items-center gap-2 font-bold"><Sparkles className="size-4 text-primary" /> Divulgue hoje</h2>
                  {pool.length > 1 && (
                    <button type="button" onClick={() => setTurn(turn + 1)} className="flex cursor-pointer items-center gap-1 text-xs font-semibold text-primary">
                      <RefreshCw className="size-3" /> Outro
                    </button>
                  )}
                </div>
                <Link href={`/painel/imoveis/${pick._id}`} className="block space-y-2">
                  <Cover p={pick} className="aspect-video w-full rounded-xl" />
                  <p className="truncate font-semibold">{pick.title}</p>
                  <p className="text-sm text-muted-foreground">
                    <strong className="text-primary">{priceText(pick)}</strong> · {PURPOSES[pick.purpose]}{pick.neighborhood ? ` · ${pick.neighborhood}` : ""}
                  </p>
                </Link>
                <div className="grid grid-cols-2 gap-2">
                  <a className={primaryLink} target="_blank" rel="noreferrer"
                    href={whatsapp(`${pick.title}${pick.neighborhood ? ` no ${pick.neighborhood}` : ""}\n${priceText(pick)}\n${site}/${pick.slug}`)}>
                    <Send className="size-4" /> WhatsApp
                  </a>
                  <Btn variant="ghost" onClick={() => void copy(`${site}/${pick.slug}`, toast.success)}><Copy className="size-4" /> Link</Btn>
                </div>
              </Card>
            )}

            <Card className="space-y-3">
              <h2 className="flex items-center gap-2 font-bold"><Camera className="size-4 text-primary" /> Melhore seus anúncios</h2>
              {incomplete.length === 0 && <p className="text-sm text-muted-foreground">Todos os anúncios ativos estão completos.</p>}
              {incomplete.slice(0, 4).map((p) => (
                <Link key={p._id} href={`/painel/imoveis/${p._id}`} className="flex gap-3 rounded-xl border border-border p-2 hover:border-primary">
                  <Cover p={p} className="size-12 shrink-0 rounded-lg" />
                  <div className="min-w-0 flex-1 space-y-1">
                    <p className="truncate text-sm font-semibold">{p.title}</p>
                    <p className="truncate text-xs text-muted-foreground">Falta: {missing(p)}</p>
                    <div className="h-1.5 rounded-full bg-muted">
                      <div className="h-full rounded-full" style={{ width: `${score(p)}%`, background: scoreColor(score(p)) }} />
                    </div>
                  </div>
                </Link>
              ))}
              {incomplete.length > 4 && <Link href="/painel/imoveis?foco=completar" className="block text-xs font-semibold text-primary">Ver os outros {incomplete.length - 4}</Link>}
            </Card>

            <Card className="space-y-3">
              <h2 className="flex items-center gap-2 font-bold"><Flame className="size-4 text-primary" /> Mais procurados</h2>
              {ranking.length === 0 && <p className="text-sm text-muted-foreground">Ainda sem contatos em 30 dias. Comece divulgando um imóvel.</p>}
              {ranking.map((p, i) => (
                <Link key={p._id} href={`/painel/imoveis/${p._id}`} className="flex items-center gap-3 rounded-lg hover:bg-muted">
                  <span className="w-4 text-center text-sm font-bold text-muted-foreground">{i + 1}</span>
                  <Cover p={p} className="size-10 shrink-0 rounded-lg" />
                  <div className="min-w-0 flex-1">
                    <p className="truncate text-sm font-semibold">{p.title}</p>
                    <p className="truncate text-xs text-muted-foreground">{priceText(p)}</p>
                  </div>
                  <span className="text-sm font-bold text-primary">{contacts(p)}</span>
                </Link>
              ))}
            </Card>
          </div>
        </>
      )}
    </div>
  );
}
