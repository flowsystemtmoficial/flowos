"use client";

// Tela /download: APK padrão, como instalar em cada aparelho e os apps dos clientes.
import { useState, useSyncExternalStore } from "react";
import { Download, ExternalLink, Monitor, Search, Share, Smartphone } from "lucide-react";
import { QRCodeSVG } from "qrcode.react";
import { IMOB_APP_URL, IMOB_SITE_URL, whatsappLink } from "./config";
import { BrandMark, Eyebrow, Footer, Header, Kicker } from "./shared";

export type ApkInfo = { url: string; version: string | null; size: string | null; date: string | null };
export type ClientApk = ApkInfo & { slug: string; name: string; logo: string | null };

type Device = "android" | "iphone" | "computer";

const GUIDES: Record<Device, { label: string; icon: typeof Monitor; ways: { title: string; steps: string[] }[] }> = {
  android: {
    label: "Android",
    icon: Smartphone,
    ways: [
      { title: "Pelo APK (recomendado)", steps: [
        "Toque em “Baixar APK Android” no topo desta página.",
        "Abra o arquivo baixado. Se o Android pedir, permita instalar apps dessa fonte.",
        "Toque em Instalar, abra o ImobGrowth e entre com seu e-mail e senha.",
      ] },
      { title: "Sem baixar arquivo (PWA)", steps: [
        "Abra o app no Chrome pelo botão “Abrir no navegador” e entre na sua conta.",
        "Toque no menu ⋮ do Chrome.",
        "Escolha “Instalar app” ou “Adicionar à tela inicial”.",
      ] },
    ],
  },
  iphone: {
    label: "iPhone",
    icon: Share,
    ways: [
      { title: "Instalar pela Tela de Início (PWA)", steps: [
        "Abra esta página no Safari e toque em “Abrir no navegador”.",
        "Entre com seu e-mail e senha.",
        "Toque no botão Compartilhar, o quadrado com a seta para cima.",
        "Escolha “Adicionar à Tela de Início” e confirme em Adicionar.",
        "Abra o ImobGrowth pelo ícone novo, como qualquer app.",
      ] },
    ],
  },
  computer: {
    label: "Computador",
    icon: Monitor,
    ways: [
      { title: "Chrome ou Edge", steps: [
        "Clique em “Abrir no navegador” e entre na sua conta.",
        "Na barra de endereço, clique no ícone de instalar (uma tela com uma seta).",
        "Confirme em Instalar. O ImobGrowth passa a abrir em janela própria.",
      ] },
      { title: "Safari no Mac", steps: [
        "Abra o app no Safari e entre na sua conta.",
        "No menu Arquivo, escolha “Adicionar ao Dock”.",
      ] },
    ],
  },
};

const subscribe = () => () => {};
function detectDevice(): Device {
  const ua = navigator.userAgent;
  if (/android/i.test(ua)) return "android";
  // iPad se apresenta como Mac; o toque é o que o diferencia.
  if (/iphone|ipad|ipod/i.test(ua) || (/macintosh/i.test(ua) && navigator.maxTouchPoints > 1)) return "iphone";
  return "computer";
}

const meta = (a: ApkInfo) => [a.version && `v${a.version}`, a.size, a.date && `atualizado em ${a.date}`].filter(Boolean).join(" · ");

export function ImobDownload({ app, clients }: { app: ApkInfo; clients: ClientApk[] }) {
  const detected = useSyncExternalStore<Device>(subscribe, detectDevice, () => "android");
  const [picked, setPicked] = useState<Device | null>(null);
  const device = picked ?? detected;
  const [query, setQuery] = useState("");
  const found = clients.filter((c) => `${c.name} ${c.slug}`.toLowerCase().includes(query.trim().toLowerCase()));
  const apkButton = (
    <a href={app.url} className="inline-flex items-center justify-center gap-2 rounded-full bg-[#0EA5E9] px-6 py-3.5 text-sm font-semibold text-white shadow-[0_0_40px_-8px_rgba(14,165,233,0.7)] transition-colors hover:bg-[#38BDF8]">
      <Download className="h-4 w-4" /> Baixar APK Android
    </a>
  );
  const webButton = (
    <a href={IMOB_APP_URL} className="inline-flex items-center justify-center gap-2 rounded-full border border-white/15 bg-white/5 px-6 py-3.5 text-sm font-semibold text-white hover:bg-white/10">
      <ExternalLink className="h-4 w-4" /> Abrir no navegador
    </a>
  );

  return (
    <div className="min-h-screen overflow-x-clip bg-[#070A14] font-[family-name:var(--font-plus-jakarta-sans)] text-white antialiased selection:bg-[#0EA5E9]/40">
      <Header />
      <main>
        <section className="relative px-5 pb-16 pt-32 md:pt-40">
          <div aria-hidden className="pointer-events-none absolute left-1/2 top-0 h-96 w-[48rem] -translate-x-1/2 rounded-full bg-gradient-to-r from-[#7C3AED]/25 to-[#0EA5E9]/25 blur-3xl" />
          <div className="relative mx-auto flex max-w-5xl flex-col items-center gap-10 lg:flex-row lg:justify-between">
            <div className="max-w-xl text-center lg:text-left">
              <Eyebrow>Download</Eyebrow>
              <h1 className="mt-6 text-4xl font-extrabold leading-[1.05] tracking-tight md:text-6xl">Baixe o ImobGrowth.</h1>
              <p className="mt-5 text-lg leading-relaxed text-white/65">
                Imóveis e leads na palma da mão. Instale no Android ou use direto pelo navegador no iPhone e no computador.
              </p>
              {/* No iPhone o APK não instala: o navegador vem primeiro. */}
              <div className="mt-8 flex flex-col justify-center gap-3 sm:flex-row lg:justify-start">
                {device === "iphone" ? <>{webButton}{apkButton}</> : <>{apkButton}{webButton}</>}
              </div>
              <p className="mt-3 text-xs text-white/45">{meta(app) || "APK para Android"}</p>
            </div>
            <div className="hidden shrink-0 rounded-3xl border border-white/10 bg-white/[0.04] p-6 text-center lg:block">
              <div className="rounded-2xl bg-white p-4">
                <QRCodeSVG value={`${IMOB_SITE_URL}/download`} size={168} />
              </div>
              <p className="mt-4 text-sm font-semibold">Abra no celular</p>
              <p className="text-xs text-white/50">Aponte a câmera para o código.</p>
            </div>
          </div>
        </section>

        <section className="mx-auto max-w-5xl px-5 py-12">
          <Kicker>Como instalar</Kicker>
          <div role="tablist" aria-label="Aparelho" className="mt-6 flex flex-wrap gap-2">
            {(Object.keys(GUIDES) as Device[]).map((key) => {
              const { label, icon: Icon } = GUIDES[key];
              return (
                <button key={key} type="button" role="tab" aria-selected={device === key} onClick={() => setPicked(key)}
                  className={`inline-flex cursor-pointer items-center gap-2 rounded-full border px-4 py-2 text-sm font-semibold transition-colors ${
                    device === key ? "border-[#0EA5E9] bg-[#0EA5E9]/15 text-white" : "border-white/10 text-white/60 hover:text-white"
                  }`}>
                  <Icon className="h-4 w-4" /> {label}
                </button>
              );
            })}
          </div>
          <div role="tabpanel" className={`mt-6 grid gap-4 ${GUIDES[device].ways.length > 1 ? "md:grid-cols-2" : ""}`}>
            {GUIDES[device].ways.map((way) => (
              <div key={way.title} className="rounded-2xl border border-white/10 bg-white/[0.03] p-6">
                <h2 className="text-lg font-bold">{way.title}</h2>
                <ol className="mt-5 space-y-4">
                  {way.steps.map((step, i) => (
                    <li key={step} className="flex gap-3 text-sm leading-relaxed text-white/70">
                      <span className="grid h-6 w-6 shrink-0 place-items-center rounded-full bg-[#0EA5E9]/15 text-xs font-bold text-[#7DD3FC]">{i + 1}</span>
                      {step}
                    </li>
                  ))}
                </ol>
              </div>
            ))}
          </div>
        </section>

        <section className="mx-auto max-w-5xl px-5 py-12 pb-24">
          <Kicker>Apps dos clientes</Kicker>
          <h2 className="mt-4 text-3xl font-extrabold tracking-tight">O app da sua imobiliária</h2>
          <p className="mt-2 text-white/60">Versões com nome, logo e cores próprios, para Android.</p>
          {clients.length > 3 && (
            <label className="relative mt-6 block max-w-md">
              <span className="sr-only">Buscar imobiliária</span>
              <Search className="pointer-events-none absolute left-4 top-1/2 h-4 w-4 -translate-y-1/2 text-white/40" />
              <input value={query} onChange={(e) => setQuery(e.target.value)} placeholder="Buscar imobiliária"
                className="w-full rounded-full border border-white/10 bg-white/[0.04] py-3 pl-11 pr-4 text-sm outline-none placeholder:text-white/35 focus:border-[#0EA5E9]" />
            </label>
          )}
          <div className="mt-6 grid gap-3 md:grid-cols-2">
            {found.map((c) => (
              <div key={c.slug} className="flex items-center gap-4 rounded-2xl border border-white/10 bg-white/[0.03] p-4 transition-colors hover:border-[#0EA5E9]/40">
                {c.logo ? (
                  // eslint-disable-next-line @next/next/no-img-element
                  <img src={c.logo} alt="" className="h-12 w-12 shrink-0 rounded-xl bg-white/5 object-contain" />
                ) : (
                  <BrandMark box="h-12 w-12 shrink-0 rounded-xl" icon="h-5 w-5" />
                )}
                <div className="min-w-0 flex-1">
                  <p className="truncate font-bold">{c.name}</p>
                  <p className="text-xs text-white/45">{meta(c)}</p>
                </div>
                <a href={c.url} aria-label={`Baixar o app ${c.name}`} className="inline-flex shrink-0 items-center gap-1.5 rounded-full border border-white/15 bg-white/5 px-4 py-2 text-xs font-semibold hover:bg-white/10">
                  <Download className="h-3.5 w-3.5" /> Baixar
                </a>
              </div>
            ))}
          </div>
          {found.length === 0 && (
            <p className="mt-6 text-sm text-white/50">
              {clients.length ? "Nenhuma imobiliária encontrada com esse nome." : "Nenhum app de cliente publicado no momento."}
            </p>
          )}
          <p className="mt-8 text-sm text-white/60">
            Quer um app com a sua marca?{" "}
            <a href={whatsappLink("Olá! Quero o app ImobGrowth com a minha marca.")} target="_blank" rel="noopener noreferrer" className="font-semibold text-[#38BDF8] hover:text-[#7DD3FC]">
              Fale com a gente
            </a>
          </p>
        </section>
      </main>
      <Footer />
    </div>
  );
}
