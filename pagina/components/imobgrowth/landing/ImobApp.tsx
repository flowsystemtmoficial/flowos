"use client";

import { useState, type ReactNode } from "react";
import { motion } from "framer-motion";
import {
  BedDouble,
  Camera,
  Check,
  Globe,
  Headphones,
  Home,
  ImagePlus,
  KanbanSquare,
  Link2,
  MessageCircle,
  Moon,
  Palette,
  PlayCircle,
  QrCode,
  Smartphone,
  Sun,
  Type,
  UserCircle2,
  Users,
} from "lucide-react";
import { Reveal } from "@/components/ui/reveal";
import { Accordion, AccordionContent, AccordionItem, AccordionTrigger } from "@/components/ui/accordion";
import { IMOB_APP_URL, IMOB_PROPERTY_LIMIT, whatsappLink } from "./config";
import { Chip, CtaButton, Footer, Header, Kicker } from "./shared";

const WA_APP = "Olá! Quero o ImobGrowth App com a marca da minha imobiliária.";

function SectionTitle({ kicker, title, sub, text }: { kicker: string; title: ReactNode; sub?: ReactNode; text?: ReactNode }) {
  return (
    <div className="grid gap-8 lg:grid-cols-[1.2fr_1fr] lg:items-end">
      <Reveal>
        <Kicker>{kicker}</Kicker>
        <h2 className="mt-5 text-4xl font-extrabold leading-[1.05] tracking-tight text-white md:text-6xl">
          {title}
          {sub && <span className="block font-medium text-white/75">{sub}</span>}
        </h2>
      </Reveal>
      {text && (
        <Reveal delay={0.1}>
          <p className="text-base leading-relaxed text-white/60">{text}</p>
        </Reveal>
      )}
    </div>
  );
}

/* ───────────────────────── Celular (prévia white-label) ───────────────────────── */

type Brand = { name: string; color: string; light: boolean };

function PhonePreview({ brand, screen = "imoveis" }: { brand: Brand; screen?: "imoveis" | "leads" | "login" }) {
  const bg = brand.light ? "#F5F6FA" : "#0B0C10";
  const surface = brand.light ? "#FFFFFF" : "#161A24";
  const text = brand.light ? "#0B1020" : "#FFFFFF";
  const sub = brand.light ? "rgba(11,16,32,0.55)" : "rgba(255,255,255,0.5)";
  const line = brand.light ? "rgba(11,16,32,0.08)" : "rgba(255,255,255,0.07)";
  return (
    <div className="relative mx-auto w-[250px]">
      <div className="absolute -inset-10 rounded-full blur-3xl" style={{ background: `${brand.color}33` }} />
      <div className="relative rounded-[2.4rem] border border-white/15 bg-[#05070D] p-2.5 shadow-2xl">
        <div className="relative h-[500px] overflow-hidden rounded-[2rem] transition-colors duration-500" style={{ background: bg }}>
          <div className="absolute left-1/2 top-2 h-5 w-20 -translate-x-1/2 rounded-full bg-black" />
          {screen === "login" ? (
            <div className="flex h-full flex-col justify-end p-5" style={{ background: `linear-gradient(180deg, ${brand.color}55, ${bg} 70%)` }}>
              <div className="mb-auto mt-16 flex flex-col items-center gap-2">
                <span className="grid h-14 w-14 place-items-center rounded-2xl text-white shadow-lg" style={{ background: brand.color }}>
                  <Home className="h-6 w-6" />
                </span>
                <p className="text-base font-extrabold" style={{ color: text }}>{brand.name}</p>
                <span className="flex items-center gap-1 text-[10px]" style={{ color: sub }}>
                  <PlayCircle className="h-3 w-3" /> vídeo de fundo
                </span>
              </div>
              {["E-mail", "Senha"].map((f) => (
                <div key={f} className="mb-2 rounded-xl px-3 py-2.5 text-[11px]" style={{ background: surface, color: sub, border: `1px solid ${line}` }}>
                  {f}
                </div>
              ))}
              <div className="mt-1 rounded-xl py-2.5 text-center text-xs font-bold text-white" style={{ background: brand.color }}>
                Entrar
              </div>
            </div>
          ) : (
            <div className="flex h-full flex-col pt-10">
              <div className="flex items-center gap-2 px-4 pb-3">
                <span className="grid h-7 w-7 place-items-center rounded-lg text-white" style={{ background: brand.color }}>
                  <Home className="h-3.5 w-3.5" />
                </span>
                <p className="truncate text-sm font-extrabold" style={{ color: text }}>{brand.name}</p>
              </div>
              <div className="flex-1 space-y-2 overflow-hidden px-3">
                {screen === "imoveis" ? (
                  <>
                    <div className="flex items-center justify-between px-1">
                      <p className="text-xs font-bold" style={{ color: text }}>Meus imóveis</p>
                      <span className="rounded-full px-2 py-0.5 text-[9px] font-bold text-white" style={{ background: brand.color }}>+ Novo</span>
                    </div>
                    {[
                      ["Casa com piscina", "R$ 680 mil", "from-sky-500/70 to-indigo-600/70"],
                      ["Apartamento 2 quartos", "R$ 2.400/mês", "from-violet-500/70 to-fuchsia-600/70"],
                      ["Terreno 360 m²", "R$ 95 mil", "from-emerald-500/70 to-teal-600/70"],
                      ["Sala comercial", "R$ 1.800/mês", "from-amber-500/70 to-orange-600/70"],
                    ].map(([t, p, g]) => (
                      <div key={t} className="flex items-center gap-2.5 rounded-xl p-2" style={{ background: surface, border: `1px solid ${line}` }}>
                        <span className={`h-11 w-11 shrink-0 rounded-lg bg-gradient-to-br ${g}`} />
                        <div className="min-w-0">
                          <p className="truncate text-[11px] font-semibold" style={{ color: text }}>{t}</p>
                          <p className="text-[10px] font-bold" style={{ color: brand.color }}>{p}</p>
                          <p className="flex items-center gap-1 text-[9px]" style={{ color: sub }}>
                            <BedDouble className="h-2.5 w-2.5" /> Publicado
                          </p>
                        </div>
                      </div>
                    ))}
                  </>
                ) : (
                  <>
                    <p className="px-1 text-xs font-bold" style={{ color: text }}>Leads</p>
                    {[
                      ["Mariana S.", "Novo"],
                      ["Rafael O.", "Visita"],
                      ["Juliana P.", "Em contato"],
                      ["Carlos M.", "Fechado"],
                    ].map(([n, s]) => (
                      <div key={n} className="flex items-center justify-between rounded-xl p-2.5" style={{ background: surface, border: `1px solid ${line}` }}>
                        <div className="flex items-center gap-2">
                          <span className="grid h-7 w-7 place-items-center rounded-full text-[10px] font-bold text-white" style={{ background: `${brand.color}AA` }}>
                            {n[0]}
                          </span>
                          <p className="text-[11px] font-semibold" style={{ color: text }}>{n}</p>
                        </div>
                        <span className="rounded-full px-2 py-0.5 text-[9px] font-bold" style={{ background: `${brand.color}22`, color: brand.color }}>
                          {s}
                        </span>
                      </div>
                    ))}
                  </>
                )}
              </div>
              <div className="mt-2 grid grid-cols-5 border-t px-2 py-2.5" style={{ borderColor: line, background: surface }}>
                {[Home, KanbanSquare, Globe, Headphones, UserCircle2].map((I, i) => (
                  <I
                    key={i}
                    className="mx-auto h-4 w-4"
                    style={{ color: (screen === "imoveis" ? i === 0 : i === 1) ? brand.color : sub }}
                  />
                ))}
              </div>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}

/* ───────────────────────── Hero ───────────────────────── */

function Hero() {
  return (
    <section className="relative overflow-hidden pb-24 pt-32 md:pb-32 md:pt-44">
      <div className="pointer-events-none absolute inset-0">
        <div className="absolute -left-40 top-10 h-[480px] w-[480px] rounded-full bg-[#22C55E]/15 blur-[140px]" />
        <div className="absolute -right-20 top-52 h-[420px] w-[420px] rounded-full bg-[#0EA5E9]/20 blur-[140px]" />
      </div>
      <div className="relative mx-auto grid max-w-7xl items-center gap-14 px-5 lg:grid-cols-[1.15fr_1fr]">
        <div>
          <Reveal>
            <Kicker color="#4ADE80">ImobGrowth App</Kicker>
          </Reveal>
          <Reveal delay={0.05}>
            <h1 className="mt-6 text-[2.6rem] font-extrabold leading-[1.02] tracking-tight text-white sm:text-6xl lg:text-7xl">
              Sua imobiliária{" "}
              <span className="bg-gradient-to-r from-[#4ADE80] via-[#38BDF8] to-[#818CF8] bg-clip-text font-semibold text-transparent">
                no bolso
              </span>{" "}
              do corretor.
            </h1>
          </Reveal>
          <Reveal delay={0.12}>
            <p className="mt-6 max-w-xl text-lg leading-relaxed text-white/65">
              Cadastre imóveis com fotos do celular, acompanhe leads e compartilhe seu site de qualquer
              lugar, até durante a visita. O app ImobGrowth vem no plano. Com o nome, o logo e as cores da
              sua imobiliária, é um adicional, sob consulta.
            </p>
          </Reveal>
          <Reveal delay={0.18}>
            <div className="mt-9 flex flex-col gap-3 sm:flex-row">
              <CtaButton href={whatsappLink(WA_APP)}>Quero o app com minha marca</CtaButton>
              <CtaButton href="/download" variant="ghost">
                Baixar para Android
              </CtaButton>
              <CtaButton href="#sua-marca" variant="ghost">
                Personalizar agora
              </CtaButton>
            </div>
            <div className="mt-7 flex flex-wrap gap-2">
              {["Android", "Navegador", "Tema claro ou escuro", "White-label"].map((c) => (
                <Chip key={c}>{c}</Chip>
              ))}
            </div>
          </Reveal>
        </div>
        <Reveal delay={0.15} className="flex items-end justify-center gap-4">
          <div className="hidden -translate-y-6 -rotate-3 sm:block">
            <PhonePreview brand={{ name: "Sua Imobiliária", color: "#0EA5E9", light: false }} screen="login" />
          </div>
          <div className="rotate-2">
            <PhonePreview brand={{ name: "Sua Imobiliária", color: "#0EA5E9", light: false }} />
          </div>
        </Reveal>
      </div>
    </section>
  );
}

/* ───────────────────────── Personalizador ───────────────────────── */

const SWATCHES = ["#0EA5E9", "#7C3AED", "#16A34A", "#DB2777", "#EA580C", "#CA8A04", "#0F766E", "#DC2626"];

function Customizer() {
  const [brand, setBrand] = useState<Brand>({ name: "Sua Imobiliária", color: "#0EA5E9", light: false });
  const [screen, setScreen] = useState<"imoveis" | "leads" | "login">("imoveis");
  return (
    <section id="sua-marca" className="scroll-mt-16 border-y border-white/10 bg-gradient-to-b from-[#0B1124] to-[#0B0B14]">
      <div className="mx-auto max-w-7xl px-5 py-24 md:py-32">
        <SectionTitle
          kicker="White-label · Adicional"
          title="Seu app,"
          sub="com a cara da sua imobiliária."
          text="Teste aqui: troque o nome, a cor e o tema e veja como o app fica para a sua equipe."
        />
        <div className="mt-14 grid items-center gap-14 lg:grid-cols-[1fr_auto]">
          <Reveal>
            <div className="space-y-7 rounded-3xl border border-white/10 bg-white/[0.03] p-6 md:p-8">
              <label className="block">
                <span className="flex items-center gap-2 text-sm font-semibold text-white">
                  <Type className="h-4 w-4 text-[#38BDF8]" /> Nome do app
                </span>
                <input
                  value={brand.name}
                  maxLength={24}
                  onChange={(e) => setBrand((b) => ({ ...b, name: e.target.value || "Sua Imobiliária" }))}
                  className="mt-2.5 w-full rounded-xl border border-white/10 bg-[#0B0C10] px-4 py-3 text-sm text-white outline-none focus:border-[#0EA5E9]/60"
                />
              </label>
              <div>
                <span className="flex items-center gap-2 text-sm font-semibold text-white">
                  <Palette className="h-4 w-4 text-[#38BDF8]" /> Cor principal
                </span>
                <div className="mt-3 flex flex-wrap gap-2.5">
                  {SWATCHES.map((c) => (
                    <button
                      key={c}
                      type="button"
                      aria-label={`Cor ${c}`}
                      onClick={() => setBrand((b) => ({ ...b, color: c }))}
                      className={`grid h-9 w-9 place-items-center rounded-full transition-transform hover:scale-110 ${
                        brand.color === c ? "ring-2 ring-white ring-offset-2 ring-offset-[#0B1124]" : ""
                      }`}
                      style={{ background: c }}
                    >
                      {brand.color === c && <Check className="h-4 w-4 text-white" />}
                    </button>
                  ))}
                </div>
              </div>
              <div className="grid gap-6 sm:grid-cols-2">
                <div>
                  <span className="text-sm font-semibold text-white">Tema</span>
                  <div className="mt-2.5 grid grid-cols-2 rounded-full border border-white/10 bg-[#0B0C10] p-1">
                    {[
                      { v: false, l: "Escuro", I: Moon },
                      { v: true, l: "Claro", I: Sun },
                    ].map(({ v, l, I }) => (
                      <button
                        key={l}
                        type="button"
                        onClick={() => setBrand((b) => ({ ...b, light: v }))}
                        className={`flex items-center justify-center gap-1.5 rounded-full py-2 text-xs font-semibold transition-colors ${
                          brand.light === v ? "bg-white text-[#0B1020]" : "text-white/60"
                        }`}
                      >
                        <I className="h-3.5 w-3.5" /> {l}
                      </button>
                    ))}
                  </div>
                </div>
                <div>
                  <span className="text-sm font-semibold text-white">Tela</span>
                  <div className="mt-2.5 grid grid-cols-3 rounded-full border border-white/10 bg-[#0B0C10] p-1">
                    {[
                      { v: "login", l: "Login" },
                      { v: "imoveis", l: "Imóveis" },
                      { v: "leads", l: "Leads" },
                    ].map(({ v, l }) => (
                      <button
                        key={v}
                        type="button"
                        onClick={() => setScreen(v as typeof screen)}
                        className={`rounded-full py-2 text-xs font-semibold transition-colors ${
                          screen === v ? "bg-white text-[#0B1020]" : "text-white/60"
                        }`}
                      >
                        {l}
                      </button>
                    ))}
                  </div>
                </div>
              </div>
              <ul className="grid gap-2 border-t border-white/10 pt-6 text-sm text-white/70 sm:grid-cols-2">
                {["Logo da imobiliária", "Cor principal e secundária", "Tema claro ou escuro", "Vídeo na tela de login"].map((t) => (
                  <li key={t} className="flex items-center gap-2">
                    <Check className="h-4 w-4 text-[#4ADE80]" /> {t}
                  </li>
                ))}
              </ul>
            </div>
          </Reveal>
          <Reveal delay={0.1}>
            <motion.div key={screen} initial={{ opacity: 0.4, y: 8 }} animate={{ opacity: 1, y: 0 }} transition={{ duration: 0.35 }}>
              <PhonePreview brand={brand} screen={screen} />
            </motion.div>
          </Reveal>
        </div>
      </div>
    </section>
  );
}

/* ───────────────────────── O que dá para fazer ───────────────────────── */

const FEATURES = [
  { icon: Camera, title: "Cadastro pelo celular", text: "Tire as fotos na visita e publique o imóvel na hora, com valores, características e endereço." },
  { icon: KanbanSquare, title: "Funil de leads", text: "Novo, em contato, visita, proposta, fechado ou perdido: cada contato com o imóvel de interesse." },
  { icon: QrCode, title: "QR code do site", text: "Gere o QR code do seu catálogo para placas, cartões de visita e stories." },
  { icon: Link2, title: "Link de cada imóvel", text: "Copie ou envie o link de qualquer imóvel com um toque, pronto para o WhatsApp." },
  { icon: Headphones, title: "Suporte no app", text: "Abra chamados e acompanhe as respostas da nossa equipe sem sair do app." },
  { icon: UserCircle2, title: "Perfil da imobiliária", text: "CRECI, cidade, WhatsApp e texto de apresentação que aparecem no seu site." },
];

function Features() {
  return (
    <section className="mx-auto max-w-7xl px-5 py-24 md:py-32">
      <SectionTitle
        kicker="No dia a dia"
        title="Tudo que o corretor faz,"
        sub="num app só."
        text="Imóveis, leads, site e suporte na palma da mão. Funciona no Android e em qualquer navegador."
      />
      <div className="mt-14 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {FEATURES.map((f, i) => (
          <Reveal key={f.title} delay={(i % 3) * 0.06}>
            <motion.div
              whileHover={{ y: -5 }}
              transition={{ type: "spring", stiffness: 300, damping: 22 }}
              className="h-full rounded-2xl border border-white/10 bg-gradient-to-br from-white/[0.05] to-white/[0.01] p-6"
            >
              <span className="grid h-10 w-10 place-items-center rounded-xl bg-[#22C55E]/15 text-[#4ADE80]">
                <f.icon className="h-5 w-5" />
              </span>
              <h3 className="mt-5 text-lg font-bold text-white">{f.title}</h3>
              <p className="mt-2 text-sm leading-relaxed text-white/60">{f.text}</p>
            </motion.div>
          </Reveal>
        ))}
      </div>
    </section>
  );
}

/* ───────────────────────── Na visita (destaque) ───────────────────────── */

function OnTheGo() {
  return (
    <section className="border-t border-white/10">
      <div className="mx-auto grid max-w-7xl items-center gap-14 px-5 py-24 md:py-32 lg:grid-cols-2">
        <Reveal className="order-2 lg:order-1">
          <div className="grid grid-cols-2 gap-4">
            {[
              { I: ImagePlus, big: "Fotos", small: "direto da câmera", tint: "from-[#BAE6FD] to-[#E0F2FE]", c: "#0284C7" },
              { I: Users, big: "Leads", small: "chegam no app", tint: "from-[#DDD6FE] to-[#EDE9FE]", c: "#7C3AED" },
              { I: MessageCircle, big: "WhatsApp", small: "envio em um toque", tint: "from-[#BBF7D0] to-[#DCFCE7]", c: "#16A34A" },
              { I: Smartphone, big: "Android", small: "e navegador", tint: "from-[#FDE68A] to-[#FEF3C7]", c: "#CA8A04" },
            ].map(({ I, big, small, tint, c }) => (
              <div key={big} className={`rounded-3xl bg-gradient-to-br ${tint} p-6 text-[#0B1020]`}>
                <I className="h-6 w-6" style={{ color: c }} />
                <p className="mt-8 text-2xl font-extrabold">{big}</p>
                <p className="text-sm text-[#0B1020]/60">{small}</p>
              </div>
            ))}
          </div>
        </Reveal>
        <Reveal delay={0.1} className="order-1 lg:order-2">
          <Kicker color="#4ADE80">Em campo</Kicker>
          <h2 className="mt-5 text-4xl font-extrabold leading-[1.05] tracking-tight text-white md:text-5xl">
            Da visita ao anúncio
            <span className="block font-medium text-white/75">sem voltar ao escritório.</span>
          </h2>
          <p className="mt-5 text-lg leading-relaxed text-white/60">
            Chegou no imóvel? Fotografe, preencha os dados e publique. Em minutos ele está no seu site e
            pronto para ser enviado aos clientes que você já atende.
          </p>
          <ul className="mt-6 space-y-3">
            {["Publicação direto no site", "Atualização de preço e status na hora", "Leads com o imóvel de interesse"].map((b) => (
              <li key={b} className="flex items-center gap-3 text-white/80">
                <span className="grid h-5 w-5 place-items-center rounded-full bg-[#22C55E]/20">
                  <Check className="h-3 w-3 text-[#4ADE80]" />
                </span>
                {b}
              </li>
            ))}
          </ul>
        </Reveal>
      </div>
    </section>
  );
}

/* ───────────────────────── FAQ e CTA ───────────────────────── */

const FAQ = [
  {
    q: "O app fica com o nome e a marca da minha imobiliária?",
    a: "Sim, como adicional sob consulta. Nome, logo, cores, tema claro ou escuro e o vídeo da tela de login são configurados com a identidade da sua imobiliária.",
  },
  {
    q: "Funciona em iPhone?",
    a: "Hoje o app é distribuído para Android. No iPhone e no computador, sua equipe usa a mesma plataforma direto pelo navegador.",
  },
  {
    q: "Preciso de computador para cadastrar imóveis?",
    a: "Não. Todo o cadastro, com fotos, pode ser feito pelo celular. O computador é opcional.",
  },
  {
    q: "Os imóveis do app aparecem no meu site?",
    a: "Sim. App e site usam a mesma base. O que você publica no app vai para o site, e os leads do site chegam no app.",
  },
  {
    q: "Quanto custa?",
    a: `O app está incluído no plano, que vale para até ${IMOB_PROPERTY_LIMIT} imóveis. A versão com o nome e a marca da sua imobiliária é um adicional, sob consulta.`,
  },
];

function Faq() {
  return (
    <section className="border-t border-white/10">
      <div className="mx-auto max-w-7xl px-5 py-24 md:py-32">
        <SectionTitle
          kicker="Dúvidas frequentes"
          title="Tudo sobre o"
          sub="ImobGrowth App."
          text={
            <>
              Ainda com dúvida?{" "}
              <a href={whatsappLink(WA_APP)} target="_blank" rel="noopener noreferrer" className="font-semibold text-[#38BDF8] hover:underline">
                Fale com a gente no WhatsApp
              </a>
              .
            </>
          }
        />
        <Reveal delay={0.1} className="mt-12">
          <Accordion type="single" collapsible defaultValue="q0" className="rounded-3xl border border-white/10 bg-white/[0.02] px-6">
            {FAQ.map((f, i) => (
              <AccordionItem key={f.q} value={`q${i}`} className="border-white/10 last:border-b-0">
                <AccordionTrigger className="py-5 text-left text-base font-semibold text-white hover:no-underline">
                  <span className="flex items-center gap-4">
                    <span className="font-mono text-xs text-white/30">0{i + 1}</span>
                    {f.q}
                  </span>
                </AccordionTrigger>
                <AccordionContent className="pb-5 pl-9 text-base leading-relaxed text-white/60">{f.a}</AccordionContent>
              </AccordionItem>
            ))}
          </Accordion>
        </Reveal>
      </div>
    </section>
  );
}

function FinalCta() {
  return (
    <section className="relative overflow-hidden border-t border-white/10 px-5 py-28 text-center md:py-36">
      <div className="pointer-events-none absolute left-1/2 top-1/2 h-[380px] w-[680px] -translate-x-1/2 -translate-y-1/2 rounded-full bg-[#22C55E]/10 blur-[120px]" />
      <Reveal className="relative mx-auto max-w-3xl">
        <h2 className="text-4xl font-extrabold leading-tight tracking-tight text-white md:text-6xl">
          Leve seus imóveis{" "}
          <span className="bg-gradient-to-r from-[#4ADE80] to-[#38BDF8] bg-clip-text text-transparent">no celular</span>.
        </h2>
        <p className="mx-auto mt-5 max-w-xl text-lg text-white/60">
          Fale com um especialista e veja o app funcionando com os imóveis da sua imobiliária.
        </p>
        <div className="mt-9 flex flex-col justify-center gap-3 sm:flex-row">
          <CtaButton href={whatsappLink(WA_APP)}>Falar com especialista</CtaButton>
          <CtaButton href="/planos" variant="ghost">
            Ver planos
          </CtaButton>
        </div>
        <a href={IMOB_APP_URL} className="mt-6 inline-block text-sm text-white/45 hover:text-white">
          Já sou cliente: entrar
        </a>
      </Reveal>
    </section>
  );
}

export function ImobApp() {
  return (
    <div className="min-h-screen overflow-x-clip bg-[#0B0B14] font-[family-name:var(--font-plus-jakarta-sans)] text-white antialiased selection:bg-[#22C55E]/40">
      <Header />
      <main>
        <Hero />
        <Customizer />
        <Features />
        <OnTheGo />
        <Faq />
        <FinalCta />
      </main>
      <Footer />
    </div>
  );
}
