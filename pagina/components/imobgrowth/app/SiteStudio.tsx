"use client";

import { BarChart3, ExternalLink, Globe, Monitor, Newspaper, Palette, Share2, Smartphone } from "lucide-react";
import { useRouter, useSearchParams } from "next/navigation";
import { QRCodeSVG } from "qrcode.react";
import { useEffect, useRef, useState } from "react";
import { toast } from "sonner";
import { mutate, API_URL } from "@/lib/imob-app/api";
import { useAction, useImob, useMyScreens, useProperties, useTenant } from "@/lib/imob-app/queries";
import { siteUrl, type Tenant } from "@/lib/imob-app/types";
import { cn } from "@/lib/utils";
import { PREVIEW_DATA, PREVIEW_READY } from "../useImobPreview";
import { BrandForm, ImageField, toProfile } from "./BrandForm";
import { Blog, Tracking } from "./SiteContent";
import { Btn, Card, Field, Page, QueryState, copy, inputClass } from "./ui";

type Extras = { bannerUrl: string | null; bannerLink: string | null; teamOnSite: boolean; redirects: string };

const TABS = [
  { id: "aparencia", label: "Aparência", icon: Palette, manager: true },
  { id: "blog", label: "Blog", icon: Newspaper, manager: true },
  { id: "divulgar", label: "Divulgar", icon: Share2, manager: false },
  { id: "medicao", label: "Medição", icon: BarChart3, manager: true },
];

export default function SiteStudio() {
  const tenant = useTenant().data!;
  const extras = useImob<Extras>("getSiteExtras", {}, { enabled: tenant.isManager });
  if (tenant.isManager && !extras.data) return <Page title="Meu site"><QueryState q={extras} /></Page>;
  return <Studio tenant={tenant} extras={extras.data} />;
}

function Studio({ tenant, extras }: { tenant: Tenant; extras?: Extras }) {
  const { busy, run } = useAction();
  const [profile, setProfile] = useState(() => toProfile(tenant));
  const [site, setSite] = useState(() => ({
    bannerUrl: extras?.bannerUrl ?? "", bannerLink: extras?.bannerLink ?? "",
    teamOnSite: !!extras?.teamOnSite, redirects: extras?.redirects ?? "",
  }));
  const [phone, setPhone] = useState(false);
  const frame = useRef<HTMLIFrameElement>(null);
  const [ready, setReady] = useState(0);
  const url = siteUrl(tenant);
  const router = useRouter();
  const wanted = useSearchParams().get("aba");
  // A tela "Blog e medição" (chave `blog`) cobre as duas abas.
  const blogOn = useMyScreens().allowed("blog");
  const tabs = TABS.filter((t) => (tenant.isManager || !t.manager) && (blogOn || (t.id !== "blog" && t.id !== "medicao")));
  const tab = tabs.find((t) => t.id === wanted)?.id ?? tabs[0].id;
  const [post, setPost] = useState("");
  // Na aba Blog a prévia mostra o blog; nas outras, a página inicial.
  const path = tab === "blog" ? `/blog${post ? `/${post}` : ""}` : "";
  const src = `/imoveis/${tenant.slug}${path}?previa=1`;

  useEffect(() => {
    const onMessage = (e: MessageEvent) => {
      if (e.origin === window.location.origin && e.data?.type === PREVIEW_READY) setReady((n) => n + 1);
    };
    window.addEventListener("message", onMessage);
    return () => window.removeEventListener("message", onMessage);
  }, []);
  useEffect(() => {
    frame.current?.contentWindow?.postMessage(
      { type: PREVIEW_DATA, tenant: { ...profile, bannerUrl: site.bannerUrl, bannerLink: site.bannerLink } },
      window.location.origin,
    );
  }, [profile, site.bannerUrl, site.bannerLink, ready]);

  async function publish() {
    await run(async () => {
      await mutate("imob:updateMyTenant", profile);
      await mutate("imob:saveSiteExtras", site);
    }, "Site atualizado. Pode levar um minuto para aparecer.");
  }

  const logo = tenant.logoUrl;
  return (
    <Page title="Meu site">
      <Card className="flex flex-wrap items-center gap-3">
        {logo ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={logo} alt="" className="size-12 rounded-xl object-cover" />
        ) : (
          <Globe className="size-12 text-muted-foreground" />
        )}
        <div className="min-w-0 flex-1">
          <p className="truncate font-bold">{tenant.appName || tenant.name}</p>
          <p className="truncate text-sm text-muted-foreground">{url}</p>
        </div>
        <Btn variant="ghost" onClick={() => void copy(url, toast.success)}>Copiar link</Btn>
        <a href={`https://wa.me/?text=${encodeURIComponent(`Veja nossos imóveis: ${url}`)}`} target="_blank" rel="noreferrer"><Btn variant="ghost">Enviar no WhatsApp</Btn></a>
        <a href={url} target="_blank" rel="noreferrer"><Btn><ExternalLink className="size-4" /> Abrir site</Btn></a>
      </Card>

      <div className="grid items-start gap-4 xl:grid-cols-[420px_1fr]">
        <div className="min-w-0 space-y-3">
          <div role="tablist" className="flex gap-1 rounded-xl border border-border bg-card p-1">
            {tabs.map((t) => (
              <button
                key={t.id}
                type="button"
                role="tab"
                aria-selected={tab === t.id}
                onClick={() => {
                  setPost("");
                  router.replace(`?aba=${t.id}`, { scroll: false });
                }}
                className={cn(
                  "flex flex-1 cursor-pointer flex-col items-center gap-1 rounded-lg px-1 py-2 text-xs font-semibold",
                  tab === t.id ? "bg-primary text-primary-foreground" : "text-muted-foreground hover:bg-muted",
                )}
              >
                <t.icon className="size-4" /> {t.label}
              </button>
            ))}
          </div>

          {/* Os painéis ficam montados: trocar de aba não apaga o que ainda não foi salvo. */}
          {tenant.isManager && (
            <>
              <Card className={cn("space-y-4", tab !== "aparencia" && "hidden")}>
                <BrandForm value={profile} onChange={setProfile} />
                <ImageField label="Banner de campanha" value={site.bannerUrl} onChange={(bannerUrl) => setSite((s) => ({ ...s, bannerUrl }))} />
                <Field label="Link do banner"><input className={inputClass} value={site.bannerLink} onChange={(e) => setSite({ ...site, bannerLink: e.target.value })} placeholder="https://" /></Field>
                <label className="flex items-center gap-2 text-sm"><input type="checkbox" checked={site.teamOnSite} onChange={(e) => setSite({ ...site, teamOnSite: e.target.checked })} /> Mostrar a equipe no site</label>
                <details>
                  <summary className="cursor-pointer text-sm font-semibold">Redirecionar endereços do site antigo</summary>
                  <textarea className={cn(inputClass, "mt-2")} rows={4} placeholder="/casa.php -> /casa-no-centro" value={site.redirects} onChange={(e) => setSite({ ...site, redirects: e.target.value })} />
                </details>
                <Btn className="w-full" loading={busy} onClick={publish}>Publicar alterações</Btn>
              </Card>
              {blogOn && (
                <>
                  <div className={cn(tab !== "blog" && "hidden")}><Blog onView={setPost} /></div>
                  <div className={cn(tab !== "medicao" && "hidden")}><Tracking /></div>
                </>
              )}
            </>
          )}
          <div className={cn(tab !== "divulgar" && "hidden")}><Sharing tenant={tenant} /></div>
        </div>

        <div className="min-w-0 overflow-hidden rounded-2xl border border-border bg-card xl:sticky xl:top-16">
          <div className="flex items-center gap-2 border-b border-border px-3 py-2">
            <span className="flex gap-1.5" aria-hidden>
              <span className="size-2.5 rounded-full bg-red-400" />
              <span className="size-2.5 rounded-full bg-amber-400" />
              <span className="size-2.5 rounded-full bg-green-400" />
            </span>
            <span className="min-w-0 flex-1 truncate rounded-md bg-muted px-3 py-1 text-xs text-muted-foreground">{url}{path}</span>
            <Btn variant={phone ? "ghost" : "primary"} onClick={() => setPhone(false)} aria-label="Ver no computador"><Monitor className="size-4" /></Btn>
            <Btn variant={phone ? "primary" : "ghost"} onClick={() => setPhone(true)} aria-label="Ver no celular"><Smartphone className="size-4" /></Btn>
          </div>
          {/* key: trocar de página recria o iframe, sem criar histórico no navegador. */}
          <iframe key={src} ref={frame} title="Prévia do site" src={src}
            className={cn("mx-auto block h-[75vh] w-full bg-white", phone && "max-w-[390px] border-x border-border")} />
        </div>
      </div>
    </Page>
  );
}

/** Endereço para o Claude ou o ChatGPT consultarem os dados da imobiliária (só leitura). */
function McpConnector() {
  const mcp = useImob<{ active: boolean }>("getMcp");
  const { busy, save } = useAction();
  const [url, setUrl] = useState("");
  if (!mcp.data) return null;
  return (
    <Card className="space-y-2">
      <p className="text-sm font-semibold">Perguntar pelo Claude ou ChatGPT</p>
      <p className="text-xs text-muted-foreground">
        Adicione o endereço como conector personalizado, sem login. Ele consulta funil, leads parados, imóveis (inclusive sem visita),
        agenda, propostas, desempenho dos corretores e origem das vendas. De cliente, só o primeiro nome. Quem tiver o endereço vê esses dados.
      </p>
      {url && (
        <>
          <p className="text-xs font-semibold">Copie agora: ele não aparece de novo.</p>
          <Btn variant="ghost" onClick={() => void copy(url, toast.success)}>Copiar endereço do conector</Btn>
        </>
      )}
      <Btn loading={busy} onClick={async () => {
        if (mcp.data!.active && !confirm("O endereço atual para de funcionar. Gerar outro?")) return;
        const out = await save<{ path: string }>("createMcpToken");
        if (out) setUrl(`${API_URL}${out.path}`);
      }}>{mcp.data.active ? "Gerar novo endereço" : "Gerar endereço"}</Btn>
      {mcp.data.active && (
        <Btn variant="danger" loading={busy} onClick={async () => {
          if (confirm("Desligar o conector?") && (await save("revokeMcpToken", {}, "Desligado"))) setUrl("");
        }}>Desligar</Btn>
      )}
    </Card>
  );
}

/** Links dos imóveis, feed dos portais e entrada automática de leads. */
function Sharing({ tenant }: { tenant: Tenant }) {
  const properties = useProperties();
  const feed = useImob<{ feedPath: string; ready: number; pending: { id: string; title: string; reasons: string[] }[]; warnings: { id: string; title: string; reasons: string[] }[] }>("getMyFeedInfo");
  const integrations = useImob<{ olxPath: string | null; inboundPath: string | null }>("getIntegrations", {}, { enabled: tenant.isManager });
  const { busy, save } = useAction();
  const url = siteUrl(tenant);
  const published = (properties.data ?? []).filter((p) => p.status !== "hidden");
  const link = "cursor-pointer text-xs font-semibold text-primary";
  return (
    <div className="space-y-3">
      <Card className="max-h-96 space-y-2 overflow-y-auto">
        <div className="flex items-center gap-3">
          <div className="rounded-lg bg-white p-2"><QRCodeSVG value={url} size={112} /></div>
          <p className="text-xs text-muted-foreground">Use o QR Code em placas, cartões e no stories.</p>
        </div>
        <p className="text-sm font-semibold">Link de cada imóvel</p>
        {published.length === 0 && <p className="text-sm text-muted-foreground">Nenhum imóvel publicado ainda.</p>}
        {published.map((p) => (
          <div key={p._id} className="flex items-center gap-2 text-sm">
            <span className="min-w-0 flex-1 truncate">{p.title}</span>
            <button type="button" className={link} onClick={() => void copy(`${url}/${p.slug}`, toast.success)}>Copiar</button>
            <a className={link} target="_blank" rel="noreferrer" href={`https://wa.me/?text=${encodeURIComponent(`${p.title}\n${url}/${p.slug}`)}`}>WhatsApp</a>
          </div>
        ))}
      </Card>
      <Card className="max-h-96 space-y-2 overflow-y-auto">
        <p className="text-sm font-semibold">Anunciar em portais</p>
        {feed.data && (
          <>
            <p className="text-sm text-muted-foreground">{feed.data.ready} imóvel(is) prontos para o feed.</p>
            <Btn variant="ghost" onClick={() => void copy(`${API_URL}${feed.data!.feedPath}`, toast.success)}>Copiar link do feed</Btn>
            {[...feed.data.pending, ...feed.data.warnings].map((p) => (
              <p key={p.id} className="text-xs"><strong>{p.title}:</strong> {p.reasons.join(", ")}</p>
            ))}
          </>
        )}
      </Card>
      {tenant.isManager && integrations.data && (
        <Card className="space-y-2">
          <p className="text-sm font-semibold">Receber leads automaticamente</p>
          {integrations.data.inboundPath ? (
            <>
              <Btn variant="ghost" onClick={() => void copy(`${API_URL}${integrations.data!.olxPath}`, toast.success)}>Copiar endereço OLX / ZAP</Btn>
              <Btn variant="ghost" onClick={() => void copy(`${API_URL}${integrations.data!.inboundPath}`, toast.success)}>Copiar endereço para automações</Btn>
              <Btn variant="danger" loading={busy} onClick={() => confirm("Os endereços atuais param de funcionar. Trocar?") && void save("createLeadToken", { rotate: true }, "Endereços trocados")}>Trocar endereços</Btn>
            </>
          ) : (
            <Btn loading={busy} onClick={() => void save("createLeadToken", {}, "Ativado")}>Ativar</Btn>
          )}
        </Card>
      )}
      {tenant.isManager && <McpConnector />}
    </div>
  );
}
