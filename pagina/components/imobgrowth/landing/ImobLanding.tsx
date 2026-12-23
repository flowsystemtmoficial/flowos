"use client";

import type { ReactNode } from "react";
import { motion } from "framer-motion";
import {
  BarChart3,
  Bath,
  BedDouble,
  Camera,
  Check,
  Globe,
  Headphones,
  Home,
  Link2,
  MapPin,
  MessageCircle,
  Search,
  Share2,
  Smartphone,
  Users,
  Zap,
} from "lucide-react";
import { Reveal } from "@/components/ui/reveal";
import { Accordion, AccordionContent, AccordionItem, AccordionTrigger } from "@/components/ui/accordion";
import { IMOB_APP_URL, whatsappLink } from "./config";
import { CtaButton, Eyebrow, Footer, Header } from "./shared";

const ACCENT = "#0EA5E9";

/* ───────────────────────── Mockups ───────────────────────── */

const SAMPLE_PROPERTIES = [
  { title: "Casa com piscina", place: "Centro", price: "R$ 680 mil", beds: 3, baths: 2, hue: "from-sky-500/70 to-indigo-600/70" },
  { title: "Apartamento 2 quartos", place: "Aldeota", price: "R$ 2.400/mês", beds: 2, baths: 1, hue: "from-violet-500/70 to-fuchsia-600/70" },
  { title: "Terreno 360 m²", place: "Bairro Novo", price: "R$ 95 mil", beds: 0, baths: 0, hue: "from-emerald-500/70 to-teal-600/70" },
];

function PropertyCard({ p, compact = false }: { p: (typeof SAMPLE_PROPERTIES)[number]; compact?: boolean }) {
  return (
    <div className="overflow-hidden rounded-xl border border-white/10 bg-[#0F1526]">
      <div className={`relative bg-gradient-to-br ${p.hue} ${compact ? "h-16" : "h-24"}`}>
        <Home className="absolute bottom-2 right-2 h-5 w-5 text-white/60" />
      </div>
      <div className="space-y-1 p-2.5">
        <p className="truncate text-[11px] font-semibold text-white">{p.title}</p>
        <p className="flex items-center gap-1 text-[10px] text-white/50">
          <MapPin className="h-3 w-3" /> {p.place}
        </p>
        <div className="flex items-center justify-between pt-1">
          <span className="text-[11px] font-bold text-[#7DD3FC]">{p.price}</span>
          {p.beds > 0 && (
            <span className="flex items-center gap-1.5 text-[10px] text-white/50">
              <BedDouble className="h-3 w-3" /> {p.beds}
              <Bath className="h-3 w-3" /> {p.baths}
            </span>
          )}
        </div>
      </div>
    </div>
  );
}

export function BrowserMockup() {
  return (
    <div className="relative">
      <div className="absolute -inset-6 rounded-[2rem] bg-gradient-to-tr from-[#0EA5E9]/30 via-[#7C3AED]/25 to-transparent blur-3xl" />
      <div className="relative overflow-hidden rounded-2xl border border-white/10 bg-[#0A0F1E] shadow-2xl">
        <div className="flex items-center gap-2 border-b border-white/10 px-4 py-3">
          <span className="h-2.5 w-2.5 rounded-full bg-red-400/70" />
          <span className="h-2.5 w-2.5 rounded-full bg-yellow-400/70" />
          <span className="h-2.5 w-2.5 rounded-full bg-green-400/70" />
          <div className="ml-3 flex flex-1 items-center gap-2 rounded-md bg-white/5 px-3 py-1 text-[11px] text-white/50">
            <Globe className="h-3 w-3" /> www.suaimobiliaria.com.br
          </div>
        </div>
        <div className="space-y-4 p-4 sm:p-5">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-sm font-bold text-white">Sua Imobiliária</p>
              <p className="text-[11px] text-white/50">CRECI 00000-J · 24 imóveis disponíveis</p>
            </div>
            <span className="rounded-full bg-[#22C55E] px-3 py-1 text-[11px] font-semibold text-white">WhatsApp</span>
          </div>
          <div className="flex items-center gap-2 rounded-lg border border-white/10 bg-white/5 px-3 py-2 text-[11px] text-white/40">
            <Search className="h-3.5 w-3.5" /> Buscar por bairro, tipo ou valor…
          </div>
          <div className="grid grid-cols-2 gap-3 sm:grid-cols-3">
            {SAMPLE_PROPERTIES.map((p, i) => (
              <div key={p.title} className={i === 2 ? "hidden sm:block" : ""}>
                <PropertyCard p={p} />
              </div>
            ))}
          </div>
        </div>
      </div>

      <motion.div
        initial={{ opacity: 0, y: 20 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ delay: 0.9, duration: 0.6 }}
        className="absolute -bottom-6 -left-4 hidden w-56 rounded-xl border border-white/10 bg-[#111A2E]/95 p-3 shadow-2xl backdrop-blur sm:block"
      >
        <div className="flex items-center gap-2">
          <span className="grid h-8 w-8 place-items-center rounded-full bg-[#22C55E]/20 text-[#4ADE80]">
            <Users className="h-4 w-4" />
          </span>
          <div>
            <p className="text-xs font-semibold text-white">Novo lead</p>
            <p className="text-[10px] text-white/50">Interesse: Casa com piscina</p>
          </div>
        </div>
      </motion.div>

      <motion.div
        initial={{ opacity: 0, y: -20 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ delay: 1.1, duration: 0.6 }}
        className="absolute -right-3 -top-5 hidden rounded-xl border border-white/10 bg-[#111A2E]/95 px-3 py-2 shadow-2xl backdrop-blur sm:block"
      >
        <p className="flex items-center gap-1.5 text-xs font-semibold text-white">
          <Zap className="h-3.5 w-3.5 text-[#FACC15]" /> Imóvel publicado
        </p>
      </motion.div>
    </div>
  );
}

export function PhoneMockup() {
  return (
    <div className="relative mx-auto w-[260px]">
      <div className="absolute -inset-8 rounded-full bg-[#22C55E]/20 blur-3xl" />
      <div className="relative rounded-[2.2rem] border border-white/15 bg-[#0A0F1E] p-2.5 shadow-2xl">
        <div className="overflow-hidden rounded-[1.8rem] bg-[#0B141A]">
          <div className="flex items-center gap-2 bg-[#1F2C34] px-4 py-3">
            <span className="grid h-7 w-7 place-items-center rounded-full bg-[#0EA5E9] text-[10px] font-bold text-white">CL</span>
            <div>
              <p className="text-xs font-semibold text-white">Cliente</p>
              <p className="text-[10px] text-white/50">online</p>
            </div>
          </div>
          <div className="space-y-3 p-3">
            <div className="ml-auto w-[85%] rounded-lg rounded-tr-none bg-[#005C4B] p-2">
              <p className="text-[11px] text-white">Separei estas opções pra você 👇</p>
              <div className="mt-2 overflow-hidden rounded-md bg-[#0F1526]">
                <div className="h-20 bg-gradient-to-br from-sky-500/70 to-indigo-600/70" />
                <div className="p-2">
                  <p className="text-[10px] font-semibold text-white">Casa com piscina · R$ 680 mil</p>
                  <p className="flex items-center gap-1 text-[9px] text-[#7DD3FC]">
                    <Link2 className="h-2.5 w-2.5" /> suaimobiliaria.com.br/casa-com-piscina
                  </p>
                </div>
              </div>
            </div>
            <div className="w-[70%] rounded-lg rounded-tl-none bg-[#1F2C34] p-2">
              <p className="text-[11px] text-white">Adorei! Dá pra visitar amanhã?</p>
            </div>
            <div className="ml-auto w-[55%] rounded-lg rounded-tr-none bg-[#005C4B] p-2">
              <p className="text-[11px] text-white">Claro! 10h fica bom? ✅</p>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}

export function LeadsMockup() {
  const leads = [
    { name: "Mariana S.", interest: "Apartamento 2 quartos", tag: "Novo", color: "bg-[#0EA5E9]/20 text-[#7DD3FC]" },
    { name: "Rafael O.", interest: "Casa com piscina", tag: "Visita", color: "bg-[#A855F7]/20 text-[#D8B4FE]" },
    { name: "Juliana P.", interest: "Terreno 360 m²", tag: "Proposta", color: "bg-[#22C55E]/20 text-[#86EFAC]" },
    { name: "Carlos M.", interest: "Sala comercial", tag: "Novo", color: "bg-[#0EA5E9]/20 text-[#7DD3FC]" },
  ];
  return (
    <div className="relative">
      <div className="absolute -inset-6 rounded-[2rem] bg-[#7C3AED]/25 blur-3xl" />
      <div className="relative rounded-2xl border border-white/10 bg-[#0A0F1E] p-5 shadow-2xl">
        <div className="mb-4 flex items-center justify-between">
          <p className="text-sm font-bold text-white">Leads</p>
          <span className="rounded-full bg-white/5 px-2.5 py-1 text-[11px] text-white/60">Esta semana</span>
        </div>
        <div className="mb-4 grid grid-cols-3 gap-2">
          {[
            ["Recebidos", "38"],
            ["Em visita", "12"],
            ["Propostas", "5"],
          ].map(([l, v]) => (
            <div key={l} className="rounded-lg bg-white/5 p-2.5">
              <p className="text-[10px] text-white/50">{l}</p>
              <p className="text-lg font-bold text-white">{v}</p>
            </div>
          ))}
        </div>
        <div className="space-y-2">
          {leads.map((l) => (
            <div key={l.name} className="flex items-center justify-between rounded-lg border border-white/5 bg-white/[0.03] px-3 py-2.5">
              <div className="flex items-center gap-2.5">
                <span className="grid h-7 w-7 place-items-center rounded-full bg-white/10 text-[10px] font-bold text-white">
                  {l.name[0]}
                </span>
                <div>
                  <p className="text-xs font-semibold text-white">{l.name}</p>
                  <p className="text-[10px] text-white/50">{l.interest}</p>
                </div>
              </div>
              <span className={`rounded-full px-2 py-0.5 text-[10px] font-semibold ${l.color}`}>{l.tag}</span>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}

/* ───────────────────────── Seções ───────────────────────── */

function Hero() {
  return (
    <section id="topo" className="relative overflow-hidden pb-24 pt-32 md:pb-32 md:pt-44">
      <div className="pointer-events-none absolute inset-0">
        <div className="absolute -left-40 top-0 h-[520px] w-[520px] rounded-full bg-[#7C3AED]/25 blur-[140px]" />
        <div className="absolute -right-32 top-40 h-[480px] w-[480px] rounded-full bg-[#0EA5E9]/20 blur-[140px]" />
        <div className="absolute inset-0 bg-[linear-gradient(rgba(255,255,255,0.03)_1px,transparent_1px),linear-gradient(90deg,rgba(255,255,255,0.03)_1px,transparent_1px)] bg-[size:64px_64px] [mask-image:radial-gradient(ellipse_at_top,black,transparent_70%)]" />
      </div>
      <div className="relative mx-auto grid max-w-7xl items-center gap-16 px-5 lg:grid-cols-[1.05fr_1fr]">
        <div>
          <Reveal>
            <Eyebrow>Plataforma para corretores e imobiliárias</Eyebrow>
          </Reveal>
          <Reveal delay={0.05}>
            <h1 className="mt-6 text-[2.6rem] font-extrabold leading-[1.02] tracking-tight text-white sm:text-6xl lg:text-7xl">
              Seus imóveis na{" "}
              <span className="bg-gradient-to-r from-[#38BDF8] via-[#818CF8] to-[#C084FC] bg-clip-text text-transparent">
                vitrine certa
              </span>{" "}
              vendem mais.
            </h1>
          </Reveal>
          <Reveal delay={0.12}>
            <p className="mt-6 max-w-xl text-lg leading-relaxed text-white/65">
              Cadastre seus imóveis em minutos, ganhe um site profissional com domínio próprio e
              transforme cada visita em lead direto no seu WhatsApp. Tudo num só lugar, do celular.
            </p>
          </Reveal>
          <Reveal delay={0.18}>
            <div className="mt-9 flex flex-col gap-3 sm:flex-row">
              <CtaButton href={whatsappLink()}>Quero conhecer</CtaButton>
              <CtaButton href={IMOB_APP_URL} variant="ghost">
                Já sou cliente
              </CtaButton>
            </div>
          </Reveal>
          <Reveal delay={0.24}>
            <ul className="mt-8 flex flex-wrap gap-x-6 gap-y-2 text-sm text-white/55">
              {["Sem instalação", "Funciona no celular", "Suporte humano"].map((t) => (
                <li key={t} className="flex items-center gap-1.5">
                  <Check className="h-4 w-4 text-[#38BDF8]" /> {t}
                </li>
              ))}
            </ul>
          </Reveal>
        </div>
        <Reveal delay={0.15}>
          <BrowserMockup />
        </Reveal>
      </div>
    </section>
  );
}

const STATS = [
  { value: "5 min", label: "para publicar seu primeiro imóvel" },
  { value: "24h", label: "seu catálogo no ar, todos os dias" },
  { value: "1 link", label: "para enviar todo o portfólio ao cliente" },
  { value: "100%", label: "pensado para o celular do corretor" },
];

function Stats() {
  return (
    <section className="relative border-y border-white/10 bg-white/[0.02]">
      <div className="mx-auto grid max-w-7xl grid-cols-2 gap-y-10 px-5 py-14 md:grid-cols-4">
        {STATS.map((s, i) => (
          <Reveal key={s.value} delay={i * 0.06} className="px-2 text-center md:text-left">
            <p className="bg-gradient-to-b from-white to-white/60 bg-clip-text text-4xl font-extrabold tracking-tight text-transparent md:text-5xl">
              {s.value}
            </p>
            <p className="mt-2 text-sm text-white/55">{s.label}</p>
          </Reveal>
        ))}
      </div>
    </section>
  );
}

function Manifesto() {
  return (
    <section className="mx-auto max-w-7xl px-5 py-24 md:py-32">
      <div className="grid gap-12 lg:grid-cols-2">
        <Reveal>
          <Eyebrow>Por que ImobGrowth</Eyebrow>
          <h2 className="mt-5 text-4xl font-extrabold leading-tight tracking-tight text-white md:text-5xl">
            Não é só um site.{" "}
            <span className="bg-gradient-to-r from-[#38BDF8] to-[#C084FC] bg-clip-text text-transparent">
              É a infraestrutura
            </span>{" "}
            da sua operação imobiliária.
          </h2>
        </Reveal>
        <Reveal delay={0.1} className="space-y-5 text-lg leading-relaxed text-white/65 lg:pt-14">
          <p>
            Portais cobram caro e misturam seus anúncios com os da concorrência. Planilhas e fotos
            soltas no celular fazem você perder tempo e oportunidade.
          </p>
          <p>
            O ImobGrowth junta cadastro, vitrine online, compartilhamento e captação de leads numa
            plataforma só, com a <strong className="text-white">sua marca</strong> e o{" "}
            <strong className="text-white">seu domínio</strong>. Você foca em atender e fechar
            negócio.
          </p>
        </Reveal>
      </div>
    </section>
  );
}

const FEATURES = [
  {
    icon: Camera,
    title: "Cadastro completo de imóveis",
    text: "Fotos, valores, características, endereço e status de venda ou aluguel, direto do celular.",
    card: "from-[#E0F2FE] to-[#BAE6FD]",
    iconBg: "bg-[#0EA5E9]",
  },
  {
    icon: Globe,
    title: "Site próprio com sua marca",
    text: "Catálogo público com busca e filtros, pronto para divulgar. Use seu domínio, como suaimobiliaria.com.br.",
    card: "from-[#EDE9FE] to-[#DDD6FE]",
    iconBg: "bg-[#7C3AED]",
  },
  {
    icon: Users,
    title: "Captação e gestão de leads",
    text: "Cada contato do site vira um lead organizado, com o imóvel de interesse e o histórico de atendimento.",
    card: "from-[#DCFCE7] to-[#BBF7D0]",
    iconBg: "bg-[#16A34A]",
  },
  {
    icon: Share2,
    title: "Links com prévia bonita",
    text: "Compartilhe um imóvel ou o catálogo inteiro no WhatsApp e nas redes com foto, título e preço na prévia.",
    card: "from-[#FCE7F3] to-[#FBCFE8]",
    iconBg: "bg-[#DB2777]",
  },
  {
    icon: Smartphone,
    title: "App para o corretor",
    text: "Gerencie tudo pelo navegador ou pelo app Android. Seus imóveis sempre à mão, até na visita.",
    card: "from-[#FEF3C7] to-[#FDE68A]",
    iconBg: "bg-[#D97706]",
  },
  {
    icon: Headphones,
    title: "Suporte dentro do app",
    text: "Abra um chamado sem sair da plataforma e fale com uma equipe que entende do seu negócio.",
    card: "from-[#E0E7FF] to-[#C7D2FE]",
    iconBg: "bg-[#4F46E5]",
  },
];

function Features() {
  return (
    <section id="recursos" className="scroll-mt-24 mx-auto max-w-7xl px-5 py-24 md:py-32">
      <Reveal className="mx-auto max-w-3xl text-center">
        <Eyebrow>Recursos</Eyebrow>
        <h2 className="mt-5 text-4xl font-extrabold tracking-tight text-white md:text-5xl">
          Tudo que sua imobiliária precisa para vender online.
        </h2>
        <p className="mt-5 text-lg text-white/60">
          Uma plataforma integrada, do cadastro do imóvel até a conversa com o cliente.
        </p>
      </Reveal>
      <div className="mt-16 grid gap-5 sm:grid-cols-2 lg:grid-cols-3">
        {FEATURES.map((f, i) => (
          <Reveal key={f.title} delay={(i % 3) * 0.07}>
            <motion.div
              whileHover={{ y: -6 }}
              transition={{ type: "spring", stiffness: 300, damping: 22 }}
              className={`h-full rounded-3xl bg-gradient-to-br ${f.card} p-7 text-[#0B1020]`}
            >
              <span className={`grid h-12 w-12 place-items-center rounded-2xl ${f.iconBg} text-white shadow-lg`}>
                <f.icon className="h-6 w-6" />
              </span>
              <h3 className="mt-6 text-xl font-bold">{f.title}</h3>
              <p className="mt-2 leading-relaxed text-[#0B1020]/70">{f.text}</p>
            </motion.div>
          </Reveal>
        ))}
      </div>
    </section>
  );
}

const STEPS = [
  { n: "01", title: "Cadastre", text: "Suba fotos e dados do imóvel pelo app. Em poucos minutos ele está pronto." },
  { n: "02", title: "Publique", text: "O imóvel entra automaticamente no seu site, com link próprio e prévia para redes sociais." },
  { n: "03", title: "Receba leads", text: "Interessados chegam pelo site e pelo WhatsApp, organizados no painel para você atender." },
];

function HowItWorks() {
  return (
    <section id="como-funciona" className="scroll-mt-24 relative border-y border-white/10 bg-gradient-to-b from-[#0B1124] to-[#070A14]">
      <div className="mx-auto max-w-7xl px-5 py-24 md:py-32">
        <Reveal className="max-w-2xl">
          <Eyebrow>Como funciona</Eyebrow>
          <h2 className="mt-5 text-4xl font-extrabold tracking-tight text-white md:text-5xl">
            Do cadastro ao fechamento em três passos.
          </h2>
        </Reveal>
        <div className="relative mt-16 grid gap-10 md:grid-cols-3">
          <div className="absolute left-0 right-0 top-7 hidden h-px bg-gradient-to-r from-[#0EA5E9]/0 via-[#0EA5E9]/50 to-[#7C3AED]/0 md:block" />
          {STEPS.map((s, i) => (
            <Reveal key={s.n} delay={i * 0.1} className="relative">
              <span className="relative grid h-14 w-14 place-items-center rounded-2xl border border-[#0EA5E9]/40 bg-[#0B1124] text-lg font-extrabold text-[#7DD3FC]">
                {s.n}
              </span>
              <h3 className="mt-6 text-2xl font-bold text-white">{s.title}</h3>
              <p className="mt-2 leading-relaxed text-white/60">{s.text}</p>
            </Reveal>
          ))}
        </div>
      </div>
    </section>
  );
}

function Highlight({ eyebrow, title, text, bullets, visual, reverse = false }: {
  eyebrow: string;
  title: ReactNode;
  text: string;
  bullets: string[];
  visual: ReactNode;
  reverse?: boolean;
}) {
  return (
    <div className="grid items-center gap-14 lg:grid-cols-2">
      <Reveal className={reverse ? "lg:order-2" : ""}>{visual}</Reveal>
      <Reveal delay={0.1} className={reverse ? "lg:order-1" : ""}>
        <Eyebrow>{eyebrow}</Eyebrow>
        <h3 className="mt-5 text-3xl font-extrabold leading-tight tracking-tight text-white md:text-4xl">{title}</h3>
        <p className="mt-4 text-lg leading-relaxed text-white/60">{text}</p>
        <ul className="mt-6 space-y-3">
          {bullets.map((b) => (
            <li key={b} className="flex items-start gap-3 text-white/80">
              <span className="mt-0.5 grid h-5 w-5 shrink-0 place-items-center rounded-full bg-[#0EA5E9]/20">
                <Check className="h-3 w-3 text-[#38BDF8]" />
              </span>
              {b}
            </li>
          ))}
        </ul>
      </Reveal>
    </div>
  );
}

function Highlights() {
  return (
    <section className="mx-auto max-w-7xl space-y-28 px-5 py-24 md:space-y-36 md:py-32">
      <Highlight
        eyebrow="Compartilhamento"
        title={
          <>
            Seu catálogo inteiro <span className="text-[#4ADE80]">no WhatsApp</span>, em um link.
          </>
        }
        text="Pare de mandar dezenas de fotos soltas. Envie um link com a cara da sua imobiliária e deixe o cliente navegar pelos imóveis."
        bullets={[
          "Prévia com foto, título e preço ao colar o link",
          "Página individual para cada imóvel",
          "Botão de contato direto com o corretor",
        ]}
        visual={<PhoneMockup />}
      />
      <Highlight
        reverse
        eyebrow="Leads"
        title={
          <>
            Nenhum interessado <span className="text-[#C084FC]">fica sem resposta</span>.
          </>
        }
        text="Cada contato que chega pelo site entra no painel com o imóvel de interesse. Você acompanha quem está em visita, em proposta e quem precisa de retorno."
        bullets={[
          "Leads centralizados num só lugar",
          "Imóvel de interesse vinculado a cada contato",
          "Acompanhamento simples por etapa",
        ]}
        visual={<LeadsMockup />}
      />
    </section>
  );
}

function BlueBanner() {
  return (
    <section className="mx-auto max-w-7xl px-5">
      <Reveal>
        <div className="relative overflow-hidden rounded-[2rem] bg-gradient-to-br from-[#0284C7] via-[#0EA5E9] to-[#6366F1] px-7 py-14 md:px-14 md:py-20">
          <div className="absolute -right-20 -top-20 h-72 w-72 rounded-full bg-white/15 blur-3xl" />
          <div className="absolute -bottom-24 left-1/3 h-72 w-72 rounded-full bg-[#7C3AED]/40 blur-3xl" />
          <div className="relative grid items-center gap-10 lg:grid-cols-[1.4fr_1fr]">
            <div>
              <h2 className="text-3xl font-extrabold leading-tight tracking-tight text-white md:text-5xl">
                Simples para o corretor. Profissional para o cliente.
              </h2>
              <p className="mt-4 max-w-xl text-lg text-white/85">
                Nossa equipe configura sua conta, importa seus primeiros imóveis e deixa seu site no ar
                com você.
              </p>
            </div>
            <div className="grid gap-3">
              {[
                { icon: Zap, t: "Implantação assistida" },
                { icon: Globe, t: "Domínio próprio configurado" },
                { icon: BarChart3, t: "Plataforma em evolução constante" },
              ].map(({ icon: I, t }) => (
                <div key={t} className="flex items-center gap-3 rounded-2xl bg-white/15 px-4 py-3.5 text-white backdrop-blur">
                  <I className="h-5 w-5" />
                  <span className="font-semibold">{t}</span>
                </div>
              ))}
              <CtaButton href={whatsappLink()} variant="light" className="mt-2">
                Falar com especialista
              </CtaButton>
            </div>
          </div>
        </div>
      </Reveal>
    </section>
  );
}

const FAQ = [
  {
    q: "Preciso entender de tecnologia para usar?",
    a: "Não. O ImobGrowth foi feito para o dia a dia do corretor: você cadastra o imóvel pelo celular e ele aparece no seu site automaticamente.",
  },
  {
    q: "Posso usar o domínio da minha imobiliária?",
    a: "Sim. Seu catálogo pode ficar no seu próprio endereço (ex.: suaimobiliaria.com.br). Nossa equipe ajuda na configuração.",
  },
  {
    q: "Como os clientes entram em contato?",
    a: "Pelo botão de contato no site e em cada imóvel. Os interessados viram leads no seu painel e podem falar direto com você no WhatsApp.",
  },
  {
    q: "Funciona no celular?",
    a: "Sim. O painel funciona no navegador e há app Android. O site público também é otimizado para celular, onde está a maioria dos seus clientes.",
  },
  {
    q: "Quanto custa?",
    a: "Os planos variam conforme o tamanho da sua operação. Fale com um especialista pelo WhatsApp para receber uma proposta.",
  },
  {
    q: "Tem suporte?",
    a: "Sim. Você abre chamados direto pelo app e fala com a nossa equipe.",
  },
];

function Faq() {
  return (
    <section id="faq" className="scroll-mt-24 mx-auto max-w-4xl px-5 py-24 md:py-32">
      <Reveal className="text-center">
        <Eyebrow>Dúvidas frequentes</Eyebrow>
        <h2 className="mt-5 text-4xl font-extrabold tracking-tight text-white md:text-5xl">Respostas diretas.</h2>
      </Reveal>
      <Reveal delay={0.1} className="mt-12">
        <Accordion type="single" collapsible className="rounded-3xl border border-white/10 bg-white/[0.02] px-6">
          {FAQ.map((f, i) => (
            <AccordionItem key={f.q} value={`q${i}`} className="border-white/10 last:border-b-0">
              <AccordionTrigger className="py-5 text-left text-base font-semibold text-white hover:no-underline">
                {f.q}
              </AccordionTrigger>
              <AccordionContent className="pb-5 text-base leading-relaxed text-white/60">{f.a}</AccordionContent>
            </AccordionItem>
          ))}
        </Accordion>
      </Reveal>
    </section>
  );
}

function FinalCta() {
  return (
    <section className="relative overflow-hidden px-5 py-28 text-center md:py-36">
      <div className="pointer-events-none absolute left-1/2 top-1/2 h-[420px] w-[720px] -translate-x-1/2 -translate-y-1/2 rounded-full bg-[#0EA5E9]/15 blur-[120px]" />
      <Reveal className="relative mx-auto max-w-3xl">
        <h2 className="text-4xl font-extrabold leading-tight tracking-tight text-white md:text-6xl">
          Coloque seus imóveis{" "}
          <span className="bg-gradient-to-r from-[#38BDF8] to-[#C084FC] bg-clip-text text-transparent">para crescer</span>.
        </h2>
        <p className="mx-auto mt-5 max-w-xl text-lg text-white/60">
          Converse com um especialista e veja o ImobGrowth funcionando com os imóveis da sua imobiliária.
        </p>
        <div className="mt-9 flex flex-col justify-center gap-3 sm:flex-row">
          <CtaButton href={whatsappLink()}>
            <MessageCircle className="h-4 w-4" /> Chamar no WhatsApp
          </CtaButton>
          <CtaButton href={IMOB_APP_URL} variant="ghost">
            Entrar na minha conta
          </CtaButton>
        </div>
      </Reveal>
    </section>
  );
}

/* ───────────────────────── Página ───────────────────────── */

export function ImobLanding() {
  return (
    <div
      className="min-h-screen overflow-x-clip bg-[#070A14] font-[family-name:var(--font-plus-jakarta-sans)] text-white antialiased selection:bg-[#0EA5E9]/40"
      style={{ ["--imob-accent" as string]: ACCENT }}
    >
      <Header />
      <main>
        <Hero />
        <Stats />
        <Manifesto />
        <Features />
        <HowItWorks />
        <Highlights />
        <BlueBanner />
        <Faq />
        <FinalCta />
      </main>
      <Footer />
    </div>
  );
}
