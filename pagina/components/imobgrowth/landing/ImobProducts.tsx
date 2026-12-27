"use client";

import type { ReactNode } from "react";
import { motion } from "framer-motion";
import {
  ArrowRight,
  Building2,
  Globe,
  Headphones,
  Home,
  KanbanSquare,
  Link2,
  Palette,
  Rocket,
  Share2,
  Smartphone,
  Star,
  Users,
} from "lucide-react";
import { Reveal } from "@/components/ui/reveal";
import { BrowserMockup } from "./mockups";
import { IMOB_APP_URL, whatsappLink, IMOB_PROPERTY_LIMIT } from "./config";
import { Chip, CtaButton, Footer, Header, Kicker, MoreLink } from "./shared";

/* ───────────────────────── Hero ───────────────────────── */

function Hero() {
  return (
    <section className="relative overflow-hidden pb-24 pt-32 md:pb-28 md:pt-44">
      <div className="pointer-events-none absolute inset-0">
        <div className="absolute -left-40 top-20 h-[460px] w-[460px] rounded-full bg-[#7C3AED]/25 blur-[140px]" />
        <div className="absolute right-0 top-0 h-[380px] w-[380px] rounded-full bg-[#0EA5E9]/15 blur-[140px]" />
      </div>
      {/* Formas decorativas, no espírito de "blocos de construção" */}
      <motion.div
        aria-hidden
        initial={{ opacity: 0, scale: 0.6 }}
        animate={{ opacity: 1, scale: 1 }}
        transition={{ duration: 0.8, delay: 0.3 }}
        className="absolute right-[18%] top-36 hidden h-14 w-14 rounded-xl bg-[#14B8A6]/70 lg:block"
      />
      <motion.div
        aria-hidden
        initial={{ opacity: 0, y: 20 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ duration: 0.8, delay: 0.45 }}
        className="absolute right-[14%] top-56 hidden h-10 w-10 rounded-full bg-[#EC4899]/80 lg:block"
      />
      <div aria-hidden className="absolute -left-6 top-[46%] hidden gap-1 md:flex">
        <span className="h-20 w-10 rounded-r-full bg-[#A855F7]/80" />
        <span className="h-20 w-10 rounded-r-full bg-[#A855F7]/50" />
      </div>

      <div className="relative mx-auto max-w-7xl px-5">
        <Reveal>
          <Kicker>Ecossistema ImobGrowth</Kicker>
        </Reveal>
        <Reveal delay={0.05}>
          <h1 className="mt-6 max-w-5xl text-[2.6rem] font-extrabold leading-[1.02] tracking-tight text-white sm:text-6xl lg:text-[5.2rem]">
            Tudo que sua imobiliária usa para vender.
            <span className="block bg-gradient-to-r from-[#38BDF8] via-[#818CF8] to-[#C084FC] bg-clip-text font-semibold text-transparent">
              Conectado num só lugar.
            </span>
          </h1>
        </Reveal>
        <div className="mt-12 grid gap-10 lg:grid-cols-[1.2fr_1fr] lg:items-end">
          <Reveal delay={0.12}>
            <p className="max-w-xl text-lg leading-relaxed text-white/65">
              Dois produtos que trabalham juntos: o site com a sua marca, que vende por você, e o app, onde
              você cadastra imóveis e atende leads. Do cadastro ao primeiro contato com o cliente.
            </p>
            <div className="mt-8 flex flex-col gap-3 sm:flex-row">
              <CtaButton href="#produtos">Ver produtos</CtaButton>
              <CtaButton href={whatsappLink("Olá! Quero conhecer os produtos do ImobGrowth.")} variant="ghost">
                Falar com especialista
              </CtaButton>
            </div>
          </Reveal>
          <Reveal delay={0.18} className="lg:justify-self-end">
            <p className="text-2xl font-bold leading-snug text-white">
              Sites e App
              <span className="block font-medium text-[#38BDF8]">numa única plataforma.</span>
            </p>
            <div className="mt-4 flex flex-wrap gap-2">
              {["ImobGrowth Sites", "ImobGrowth App"].map((c) => (
                <Chip key={c}>{c}</Chip>
              ))}
            </div>
          </Reveal>
        </div>
      </div>
    </section>
  );
}

/* ───────────────────────── Plataforma (cards pastel) ───────────────────────── */

const PLATFORM = [
  {
    icon: Building2,
    name: "Carteira de imóveis",
    sub: "Venda e aluguel",
    text: `Casas, apartamentos, terrenos e salas com fotos, valores, condomínio, IPTU, metragem e destaques. O plano vale para até ${IMOB_PROPERTY_LIMIT} imóveis.`,
    chips: ["Fotos ilimitadas", "Destaques", "Status do imóvel"],
    tint: "from-[#E0F2FE] to-[#F0F9FF]",
    accent: "#0284C7",
    wide: false,
  },
  {
    icon: KanbanSquare,
    name: "Funil de leads",
    sub: "Do contato ao fechamento",
    text: "Contatos do formulário e os que você cadastra avançam por etapa: novo, em contato, visita, proposta, fechado. Cliques no WhatsApp são contados.",
    chips: ["Origem do lead", "Imóvel de interesse", "Anotações"],
    tint: "from-[#F3E8FF] to-[#FAF5FF]",
    accent: "#7C3AED",
    wide: false,
  },
  {
    icon: Palette,
    name: "Marca própria",
    sub: "Adicional",
    text: "Logo, cores, tema claro ou escuro e até vídeo na tela de login. Seu cliente vê a sua imobiliária, não a nossa.",
    chips: ["Logo e cores", "Tema", "Nome do app"],
    tint: "from-[#FEF9C3] to-[#FEFCE8]",
    accent: "#CA8A04",
    wide: false,
  },
  {
    icon: Globe,
    name: "Domínio próprio",
    sub: "Adicional · suaimobiliaria.com.br",
    text: "Seu catálogo no seu endereço, com links curtos para cada imóvel e prévia bonita ao compartilhar no WhatsApp e redes sociais.",
    chips: ["SSL incluso", "Link por imóvel", "Prévia para redes"],
    tint: "from-[#FCE7F3] to-[#FDF2F8]",
    accent: "#DB2777",
    wide: true,
  },
  {
    icon: Headphones,
    name: "Suporte integrado",
    sub: "Dentro do app",
    text: "Abra chamados sem sair da plataforma e acompanhe a resposta da nossa equipe no histórico.",
    chips: ["Chamados", "Histórico", "WhatsApp do suporte"],
    tint: "from-[#DCFCE7] to-[#F0FDF4]",
    accent: "#16A34A",
    wide: true,
  },
];

function Platform() {
  return (
    <section id="plataforma" className="scroll-mt-16 relative overflow-hidden bg-[#C9CDD6] py-24 text-[#0B1020] md:py-32">
      <div aria-hidden className="absolute -right-24 top-10 h-64 w-64 rounded-full bg-[#A5B4FC]/60 blur-2xl" />
      <div className="relative mx-auto max-w-7xl px-5">
        <div className="grid gap-10 lg:grid-cols-[1.2fr_1fr] lg:items-end">
          <Reveal>
            <Kicker color="#2563EB">A plataforma</Kicker>
            <h2 className="mt-5 text-4xl font-extrabold leading-[1.05] tracking-tight md:text-6xl">
              <span className="text-[#0284C7]">ImobGrowth</span>: a base
              <span className="block font-medium text-[#0B1020]/70">da sua operação imobiliária.</span>
            </h2>
          </Reveal>
          <Reveal delay={0.1}>
            <p className="text-base leading-relaxed text-[#0B1020]/70">
              Todos os produtos compartilham a mesma base: seus imóveis, seus leads e a sua marca. Você
              cadastra uma vez e tudo aparece no painel, no site e no app.
            </p>
          </Reveal>
        </div>

        <div className="mt-14 grid gap-4 md:grid-cols-6">
          {PLATFORM.map((p, i) => (
            <Reveal key={p.name} delay={(i % 3) * 0.07} className={p.wide ? "md:col-span-3" : "md:col-span-2"}>
              <motion.article
                whileHover={{ y: -5 }}
                transition={{ type: "spring", stiffness: 300, damping: 22 }}
                className={`relative h-full overflow-hidden rounded-2xl border border-white/70 bg-gradient-to-br ${p.tint} p-6 shadow-sm`}
              >
                <span
                  aria-hidden
                  className="absolute -right-8 -top-8 h-28 w-28 rounded-full opacity-20 blur-xl"
                  style={{ background: p.accent }}
                />
                <div className="relative flex items-start justify-between">
                  <span className="grid h-10 w-10 place-items-center rounded-xl text-white" style={{ background: p.accent }}>
                    <p.icon className="h-5 w-5" />
                  </span>
                  <span className="font-mono text-[10px] text-[#0B1020]/40">[0{i + 1}]</span>
                </div>
                <h3 className="relative mt-5 text-lg font-bold">{p.name}</h3>
                <p className="relative font-mono text-[10px] uppercase tracking-[0.16em]" style={{ color: p.accent }}>
                  {p.sub}
                </p>
                <p className="relative mt-3 text-sm leading-relaxed text-[#0B1020]/70">{p.text}</p>
                <div className="relative mt-4 flex flex-wrap gap-1.5">
                  {p.chips.map((c) => (
                    <Chip key={c} light>
                      {c}
                    </Chip>
                  ))}
                </div>
              </motion.article>
            </Reveal>
          ))}
        </div>
      </div>
    </section>
  );
}

/* ───────────────────────── Produtos ───────────────────────── */

function AppMockup() {
  return (
    <div className="relative mx-auto flex items-end justify-center gap-4">
      {[
        { color: "#0EA5E9", name: "Sua Imobiliária", tilt: "-rotate-6 translate-y-4" },
        { color: "#A855F7", name: "Casa & Cia", tilt: "rotate-0 z-10" },
        { color: "#F59E0B", name: "Lar Ideal", tilt: "rotate-6 translate-y-4" },
      ].map((app) => (
        <div
          key={app.name}
          className={`w-[30%] max-w-[150px] rounded-[1.6rem] border border-white/15 bg-[#0A0F1E] p-1.5 shadow-2xl ${app.tilt}`}
        >
          <div className="overflow-hidden rounded-[1.3rem] bg-[#070A14]">
            <div className="flex h-24 flex-col items-center justify-center gap-2" style={{ background: `${app.color}33` }}>
              <span className="grid h-9 w-9 place-items-center rounded-xl text-white" style={{ background: app.color }}>
                <Home className="h-4 w-4" />
              </span>
              <span className="text-[9px] font-bold text-white">{app.name}</span>
            </div>
            <div className="space-y-1.5 p-2">
              {[0, 1, 2].map((r) => (
                <div key={r} className="flex items-center gap-1.5 rounded-md bg-white/5 p-1.5">
                  <span className="h-5 w-5 rounded" style={{ background: `${app.color}88` }} />
                  <span className="h-1.5 flex-1 rounded bg-white/15" />
                </div>
              ))}
              <div className="mt-1 rounded-md py-1.5 text-center text-[8px] font-bold text-white" style={{ background: app.color }}>
                Entrar
              </div>
            </div>
          </div>
        </div>
      ))}
    </div>
  );
}

const PRODUCTS: {
  id: string;
  href?: string;
  tag: string;
  tagColor: string;
  name: string;
  text: string;
  chips: string[];
  visual: ReactNode;
}[] = [
  {
    id: "sites",
    href: "/produtos/sites",
    tag: "Seu site que vende sozinho",
    tagColor: "#C084FC",
    name: "ImobGrowth Sites",
    text: "Catálogo online com a sua marca, busca e filtros, página para cada imóvel e botão direto para o WhatsApp.",
    chips: ["Domínio próprio (adicional)", "Busca e filtros", "Página por imóvel", "Prévia para redes", "Captura de leads"],
    visual: <BrowserMockup />,
  },
  {
    id: "app",
    href: "/produtos/app",
    tag: "Seus imóveis no bolso do corretor",
    tagColor: "#4ADE80",
    name: "ImobGrowth App",
    text: "Sua equipe gerencia imóveis e leads de qualquer lugar, até durante a visita. Com o nome, as cores e o logo da sua imobiliária, é um adicional.",
    chips: ["Sua marca (adicional)", "Android e navegador", "Tema claro/escuro", "Vídeo no login"],
    visual: <AppMockup />,
  },
];

function Products() {
  return (
    <section id="produtos" className="scroll-mt-20 mx-auto max-w-7xl px-5 py-24 md:py-32">
      <div className="grid gap-8 lg:grid-cols-[1.2fr_1fr] lg:items-end">
        <Reveal>
          <Kicker>Produtos principais</Kicker>
          <h2 className="mt-5 text-4xl font-extrabold leading-[1.05] tracking-tight text-white md:text-6xl">
            2 produtos que
            <span className="block font-medium text-white/80">movem sua imobiliária.</span>
          </h2>
        </Reveal>
        <Reveal delay={0.1}>
          <p className="text-base leading-relaxed text-white/60">
            Cada produto cuida de uma frente: o site para captar e o app para organizar e levar tudo com
            você. Juntos, formam o ecossistema ImobGrowth.
          </p>
        </Reveal>
      </div>

      <div className="mt-20 space-y-24 md:space-y-32">
        {PRODUCTS.map((p, i) => {
          const reverse = i % 2 === 1;
          return (
            <div key={p.id} id={p.id} className="scroll-mt-24 grid items-center gap-12 lg:grid-cols-2">
              <Reveal className={reverse ? "lg:order-2" : ""}>
                <p
                  className="inline-flex items-center gap-2 rounded-md border px-2.5 py-1 font-mono text-[10px] uppercase tracking-[0.16em]"
                  style={{ color: p.tagColor, borderColor: `${p.tagColor}55` }}
                >
                  <Star className="h-3 w-3" /> {p.tag}
                </p>
                <h3 className="mt-5 text-4xl font-extrabold tracking-tight text-white md:text-5xl">{p.name}</h3>
                <p className="mt-4 max-w-lg text-lg leading-relaxed text-white/60">{p.text}</p>
                <div className="mt-6 flex max-w-lg flex-wrap gap-2">
                  {p.chips.map((c) => (
                    <Chip key={c}>{c}</Chip>
                  ))}
                </div>
                <div className="mt-8">
                  <MoreLink light href={p.href ?? whatsappLink(`Olá! Quero saber mais sobre o ${p.name}.`)} />
                </div>
              </Reveal>
              <Reveal delay={0.1} className={reverse ? "lg:order-1" : ""}>
                <div className="rounded-3xl border border-white/10 bg-gradient-to-br from-white/[0.06] to-white/[0.01] p-6 sm:p-10">
                  {p.visual}
                </div>
              </Reveal>
            </div>
          );
        })}
      </div>
    </section>
  );
}

/* ───────────────────────── Recursos extras ───────────────────────── */

const EXTRAS = [
  { icon: Globe, name: "Domínio próprio", tag: "Sites · Adicional", text: "Configuramos seu endereço, com SSL, para o catálogo abrir em suaimobiliaria.com.br." },
  { icon: Palette, name: "App com sua marca", tag: "App · Adicional", text: "Nome, logo, cores, tema e vídeo de login personalizados para a sua imobiliária." },
  { icon: Rocket, name: "Implantação assistida", tag: "Sites · App", text: "Nossa equipe configura sua conta e coloca o site no ar junto com você." },
  { icon: Share2, name: "Prévia para redes", tag: "Sites", text: "Cada imóvel compartilhado mostra foto, título e preço no WhatsApp, Instagram e Facebook." },
  { icon: Users, name: "Captura de leads", tag: "Sites · App", text: "Formulário e cliques no WhatsApp viram leads no painel, já ligados ao imóvel." },
  { icon: Link2, name: "Link do catálogo", tag: "Sites", text: "Um único link com todo o seu portfólio, pronto para a bio e para mensagens." },
];

function Extras() {
  return (
    <section className="border-t border-white/10">
      <div className="mx-auto max-w-7xl px-5 py-24 md:py-32">
        <div className="grid gap-8 lg:grid-cols-[1.2fr_1fr] lg:items-end">
          <Reveal>
            <Kicker>Recursos</Kicker>
            <h2 className="mt-5 text-4xl font-extrabold leading-[1.05] tracking-tight text-white md:text-6xl">
              Potencialize sua
              <span className="block font-medium text-white/80">operação com o ImobGrowth.</span>
            </h2>
          </Reveal>
          <Reveal delay={0.1}>
            <p className="text-base leading-relaxed text-white/60">
              Recursos que se conectam aos Sites e ao App para ampliar o que sua imobiliária já faz.
            </p>
          </Reveal>
        </div>
        <div className="mt-14 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {EXTRAS.map((e, i) => (
            <Reveal key={e.name} delay={(i % 3) * 0.06}>
              <article className="group h-full rounded-2xl border border-white/10 bg-white/[0.03] p-6 transition-colors hover:border-[#0EA5E9]/40 hover:bg-white/[0.05]">
                <div className="flex items-start gap-3">
                  <span className="grid h-9 w-9 shrink-0 place-items-center rounded-lg bg-white/5 text-[#38BDF8]">
                    <e.icon className="h-4.5 w-4.5" />
                  </span>
                  <div>
                    <h3 className="font-bold text-white">{e.name}</h3>
                    <span className="mt-1 inline-block rounded bg-[#0EA5E9]/15 px-1.5 py-0.5 font-mono text-[10px] uppercase tracking-wider text-[#7DD3FC]">
                      {e.tag}
                    </span>
                  </div>
                </div>
                <p className="mt-4 text-sm leading-relaxed text-white/60">{e.text}</p>
                <a
                  href={whatsappLink(`Olá! Quero saber mais sobre: ${e.name}.`)}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="mt-4 inline-flex items-center gap-1 font-mono text-[11px] uppercase tracking-wider text-[#38BDF8] hover:text-white"
                >
                  Saiba mais <ArrowRight className="h-3 w-3" />
                </a>
              </article>
            </Reveal>
          ))}
        </div>
      </div>
    </section>
  );
}

function ClosingCta() {
  return (
    <section className="relative overflow-hidden border-t border-white/10 bg-gradient-to-b from-[#120B2A] to-[#070A14] px-5 py-24 text-center">
      <Reveal className="relative mx-auto max-w-3xl">
        <h2 className="text-3xl font-extrabold tracking-tight text-white md:text-5xl">Qual produto combina com você?</h2>
        <p className="mx-auto mt-4 max-w-xl text-lg text-white/60">
          Conte como funciona sua imobiliária e montamos a combinação ideal com você.
        </p>
        <div className="mt-8 flex flex-col justify-center gap-3 sm:flex-row">
          <CtaButton href={whatsappLink("Olá! Quero ajuda para escolher os produtos do ImobGrowth.")}>
            Falar com especialista
          </CtaButton>
          <CtaButton href={IMOB_APP_URL} variant="ghost">
            Entrar na minha conta
          </CtaButton>
        </div>
        <p className="mt-6 flex items-center justify-center gap-2 text-sm text-white/45">
          <Smartphone className="h-4 w-4" /> Funciona no celular e no navegador
        </p>
      </Reveal>
    </section>
  );
}

export function ImobProducts() {
  return (
    <div className="min-h-screen overflow-x-clip bg-[#0B0B14] font-[family-name:var(--font-plus-jakarta-sans)] text-white antialiased selection:bg-[#0EA5E9]/40">
      <Header />
      <main>
        <Hero />
        <Platform />
        <Products />
        <Extras />
        <ClosingCta />
      </main>
      <Footer />
    </div>
  );
}
