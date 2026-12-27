"use client";

import type { ReactNode } from "react";
import { motion } from "framer-motion";
import {
  ArrowRight,
  BarChart3,
  BedDouble,
  Building2,
  Camera,
  Car,
  Check,
  FileSearch,
  Gauge,
  Globe,
  Home,
  Image as ImageIcon,
  Link2,
  ListFilter,
  Lock,
  Calculator,
  Eye,
  FileText,
  Heart,
  Inbox,
  Monitor,
  Palette,
  Plug,
  Shuffle,
  MapPin,
  Megaphone,
  Newspaper,
  MessageCircle,
  MousePointerClick,
  Ruler,
  Search,
  Send,
  Share2,
  Smartphone,
  Sparkles,
  Star,
  Tag,
  Users,
} from "lucide-react";
import { Reveal } from "@/components/ui/reveal";
import { Accordion, AccordionContent, AccordionItem, AccordionTrigger } from "@/components/ui/accordion";
import { BrowserMockup } from "./mockups";
import { IMOB_APP_URL, IMOB_DEMO_SITE_URL, whatsappLink, IMOB_PROPERTY_LIMIT } from "./config";
import { Chip, CtaButton, Footer, Header, Kicker, SoonBadge } from "./shared";

const WA_SITES = "Olá! Quero um site ImobGrowth para minha imobiliária.";

function SectionTitle({ kicker, title, sub, text, light = false }: {
  kicker: string;
  title: ReactNode;
  sub?: ReactNode;
  text?: ReactNode;
  light?: boolean;
}) {
  return (
    <div className="grid gap-8 lg:grid-cols-[1.2fr_1fr] lg:items-end">
      <Reveal>
        <Kicker color={light ? "#2563EB" : "#38BDF8"}>{kicker}</Kicker>
        <h2
          className={`mt-5 text-4xl font-extrabold leading-[1.05] tracking-tight md:text-6xl ${light ? "text-[#0B1020]" : "text-white"}`}
        >
          {title}
          {sub && <span className={`block font-medium ${light ? "text-[#0B1020]/65" : "text-white/75"}`}>{sub}</span>}
        </h2>
      </Reveal>
      {text && (
        <Reveal delay={0.1}>
          <p className={`text-base leading-relaxed ${light ? "text-[#0B1020]/70" : "text-white/60"}`}>{text}</p>
        </Reveal>
      )}
    </div>
  );
}

/* ───────────────────────── Hero ───────────────────────── */

function Hero() {
  return (
    <section className="relative overflow-hidden pb-24 pt-32 md:pb-32 md:pt-44">
      <div className="pointer-events-none absolute inset-0">
        <div className="absolute -left-40 top-10 h-[480px] w-[480px] rounded-full bg-[#7C3AED]/25 blur-[140px]" />
        <div className="absolute -right-20 top-52 h-[420px] w-[420px] rounded-full bg-[#0EA5E9]/20 blur-[140px]" />
      </div>
      <div aria-hidden className="absolute -left-6 top-[38%] hidden gap-1 md:flex">
        <span className="h-20 w-10 rounded-r-full bg-[#A855F7]/80" />
        <span className="h-20 w-10 rounded-r-full bg-[#A855F7]/50" />
      </div>
      <div className="relative mx-auto max-w-7xl px-5">
        <Reveal>
          <Kicker color="#C084FC">ImobGrowth Sites</Kicker>
        </Reveal>
        <Reveal delay={0.05}>
          <h1 className="mt-6 max-w-5xl text-[2.6rem] font-extrabold leading-[1.02] tracking-tight text-white sm:text-6xl lg:text-[5rem]">
            Site para imobiliária:{" "}
            <span className="bg-gradient-to-r from-[#38BDF8] via-[#818CF8] to-[#C084FC] bg-clip-text font-semibold text-transparent">
              uma vitrine que gera leads
            </span>{" "}
            ligada ao seu painel.
          </h1>
        </Reveal>
        <div className="mt-12 grid items-center gap-14 lg:grid-cols-[1fr_1.1fr]">
          <Reveal delay={0.12}>
            <p className="max-w-xl text-lg leading-relaxed text-white/65">
              Seu catálogo online com a sua marca. Cada imóvel cadastrado no painel vai
              para o site na hora, e cada contato do site volta para o painel como lead.
            </p>
            <ul className="mt-6 space-y-2.5 text-white/75">
              {[
                "Busca por cidade, bairro ou rua e filtros por finalidade, tipo e quartos",
                "Página completa para cada imóvel, com galeria e ficha de valores",
                "WhatsApp e formulário de contato que viram leads no painel",
              ].map((t) => (
                <li key={t} className="flex items-start gap-2.5">
                  <Check className="mt-1 h-4 w-4 shrink-0 text-[#38BDF8]" /> {t}
                </li>
              ))}
            </ul>
            <div className="mt-9 flex flex-col gap-3 sm:flex-row">
              <CtaButton href={whatsappLink(WA_SITES)}>Quero meu site</CtaButton>
              <CtaButton href="#conversao" variant="ghost">
                Ver como funciona
              </CtaButton>
            </div>
          </Reveal>
          <Reveal delay={0.18}>
            <BrowserMockup />
          </Reveal>
        </div>
      </div>
    </section>
  );
}

/* ───────────────────────── Números ───────────────────────── */

const BADGES = [
  { big: "Seu domínio", small: "Como adicional" },
  { big: "SSL", small: "Cadeado de segurança incluso" },
  { big: "24/7", small: "Seu catálogo sempre no ar" },
  { big: "Painel", small: "Site e leads integrados" },
];

function Badges() {
  return (
    <section className="border-y border-white/10 bg-white/[0.02]">
      <div className="mx-auto max-w-7xl px-5 py-20">
        <SectionTitle
          kicker="Por que ImobGrowth Sites"
          title="Sites que trabalham"
          sub="para a sua imobiliária."
          text="Um site rápido, seguro e com a sua marca, conectado ao mesmo painel onde você cadastra imóveis e atende leads."
        />
        <div className="mt-12 grid grid-cols-2 gap-4 lg:grid-cols-4">
          {BADGES.map((b, i) => (
            <Reveal key={b.big} delay={i * 0.06}>
              <div className="h-full rounded-2xl border border-white/10 bg-[#0F1426] p-6">
                <p className="bg-gradient-to-b from-white to-white/60 bg-clip-text text-3xl font-extrabold tracking-tight text-transparent md:text-4xl">
                  {b.big}
                </p>
                <p className="mt-2 text-sm text-white/50">{b.small}</p>
              </div>
            </Reveal>
          ))}
        </div>
      </div>
    </section>
  );
}

/* ───────────────────────── Fluxo ───────────────────────── */

const FLOW = [
  { icon: Building2, title: "Cadastre no painel", text: "Fotos, valores, características e endereço. Marque os destaques que aparecem primeiro." },
  { icon: Globe, title: "Publique no site", text: "O imóvel entra no catálogo automaticamente, com página e link próprios, sem precisar de desenvolvedor." },
  { icon: Megaphone, title: "Atraia", text: "Divulgue o link no WhatsApp, nas redes e em anúncios. Nos portais, em breve." },
  { icon: Users, title: "Capte leads", text: "Formulário e cliques no WhatsApp chegam no painel já com o imóvel de interesse." },
  { icon: BarChart3, title: "Acompanhe", text: "Veja as visualizações, os imóveis mais vistos e de onde vêm os contatos." },
];

function Flow() {
  return (
    <section className="mx-auto max-w-7xl px-5 py-24 md:py-32">
      <SectionTitle
        kicker="Integração com o painel"
        title="Cadastre no painel."
        sub={
          <>
            Publique no site.{" "}
            <span className="bg-gradient-to-r from-[#38BDF8] to-[#C084FC] bg-clip-text text-transparent">Capte leads.</span>
          </>
        }
        text="Site e painel usam a mesma base de imóveis. Alterou o preço ou marcou como vendido? O site atualiza sozinho."
      />
      <div className="relative mt-14 grid gap-4 sm:grid-cols-2 lg:grid-cols-5">
        {FLOW.map((f, i) => (
          <Reveal key={f.title} delay={i * 0.08}>
            <div className="relative h-full rounded-2xl border border-white/10 bg-white/[0.03] p-6">
              <div className="flex items-center justify-between">
                <span className="grid h-10 w-10 place-items-center rounded-xl bg-[#0EA5E9]/15 text-[#38BDF8]">
                  <f.icon className="h-5 w-5" />
                </span>
                <span className="font-mono text-xs text-white/30">0{i + 1}</span>
              </div>
              <h3 className="mt-5 text-lg font-bold text-white">{f.title}</h3>
              <p className="mt-2 text-sm leading-relaxed text-white/60">{f.text}</p>
              {i < FLOW.length - 1 && (
                <ArrowRight className="absolute -right-3.5 top-1/2 z-10 hidden h-7 w-7 -translate-y-1/2 rounded-full border border-white/10 bg-[#0B0B14] p-1.5 text-[#38BDF8] lg:block" />
              )}
            </div>
          </Reveal>
        ))}
      </div>
    </section>
  );
}

/* ───────────────────────── Editor ───────────────────────── */

const EDITOR = [
  { icon: Palette, title: "Logo e cor da marca", text: "O catálogo e o ícone do site seguem a identidade da sua imobiliária." },
  { icon: ImageIcon, title: "Banner de campanha", text: "Destaque um lançamento ou uma promoção, com o link que você escolher." },
  { icon: Users, title: "Sobre e equipe", text: "Conte a sua história e, se quiser, mostre o nome da equipe no site." },
  { icon: Monitor, title: "Prévia antes de publicar", text: "Veja como fica no computador e no celular antes de salvar." },
];

function Editor() {
  return (
    <section id="editor" className="scroll-mt-16 border-t border-white/10">
      <div className="mx-auto max-w-7xl px-5 py-24 md:py-32">
        <SectionTitle
          kicker="Editor do site"
          title="Um site com a cara"
          sub="da sua imobiliária."
          text="O gestor ajusta a marca e o conteúdo pelo painel, sem precisar de desenvolvedor."
        />
        <div className="mt-14 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
          {EDITOR.map((e, i) => (
            <Reveal key={e.title} delay={i * 0.05}>
              <div className="h-full rounded-2xl border border-white/10 bg-white/[0.03] p-6">
                <e.icon className="h-5 w-5 text-[#C084FC]" />
                <p className="mt-4 text-sm font-bold text-white">{e.title}</p>
                <p className="mt-2 text-sm leading-relaxed text-white/55">{e.text}</p>
              </div>
            </Reveal>
          ))}
        </div>
        {IMOB_DEMO_SITE_URL && (
          <div className="mt-8">
            <CtaButton href={IMOB_DEMO_SITE_URL} variant="ghost">
              Ver site de exemplo
            </CtaButton>
          </div>
        )}
      </div>
    </section>
  );
}

/* ───────────────────────── Catálogo ───────────────────────── */

const CATALOG = [
  {
    icon: Search,
    title: "Busca inteligente",
    text: "O visitante busca por cidade, bairro ou rua e encontra o imóvel certo em segundos.",
    bullets: ["Venda e aluguel separados", "Ordenação por preço e área"],
  },
  {
    icon: ListFilter,
    title: "Filtros que o cliente usa",
    text: "Finalidade, tipo de imóvel e número de quartos, no celular ou no computador.",
    bullets: ["Menu por tipo: casas, apartamentos, terrenos…", "Limpar filtros com um toque"],
  },
  {
    icon: Star,
    title: "Vitrine de destaques",
    text: "Escolha quais imóveis aparecem em evidência no topo do catálogo.",
    bullets: ["Carrossel de destaques", "Fotos em tela cheia"],
  },
  {
    icon: Home,
    title: "Captação de proprietários",
    text: "Atalhos “Quero vender meu imóvel” e “Quero alugar meu imóvel” levam o proprietário direto até você.",
    bullets: ["Novos imóveis para a carteira", "Contato direto no WhatsApp"],
  },
  {
    icon: Newspaper,
    title: "Blog e lançamentos",
    text: "Publique artigos e páginas de lançamento com formulário próprio, direto pelo app.",
    bullets: ["Conteúdo que ajuda o Google a encontrar você", "Leads do lançamento no painel"],
  },
  {
    icon: Megaphone,
    title: "Portais e anúncios",
    soon: true,
    text: "Um link de feed vai levar seus imóveis para ZAP, VivaReal e OLX, e os contatos vão voltar para o funil.",
    bullets: ["Feed que atualiza sozinho", "Leads dos portais no painel"],
  },
];

function Catalog() {
  return (
    <section id="catalogo" className="scroll-mt-16 border-t border-white/10">
      <div className="mx-auto max-w-7xl px-5 py-24 md:py-32">
        <SectionTitle
          kicker="Catálogo completo"
          title="Busca + Filtros"
          sub="+ Destaques + Captação."
          text="Tudo que o seu cliente espera de um bom site de imóveis, pronto desde o primeiro dia."
        />
        <div className="mt-14 grid gap-4 md:grid-cols-2">
          {CATALOG.map((c, i) => (
            <Reveal key={c.title} delay={(i % 2) * 0.08}>
              <div className="h-full rounded-2xl border border-white/10 bg-gradient-to-br from-white/[0.05] to-white/[0.01] p-7">
                <div className="flex items-center gap-3">
                  <span className="grid h-10 w-10 place-items-center rounded-xl bg-white/5 text-[#C084FC]">
                    <c.icon className="h-5 w-5" />
                  </span>
                  <h3 className="text-lg font-bold text-white">{c.title}</h3>
                  {"soon" in c && <SoonBadge />}
                </div>
                <p className="mt-4 text-sm leading-relaxed text-white/60">{c.text}</p>
                <ul className="mt-4 space-y-1.5">
                  {c.bullets.map((b) => (
                    <li key={b} className="flex items-center gap-2 text-sm text-white/75">
                      <span className="h-1 w-1 rounded-full bg-[#38BDF8]" /> {b}
                    </li>
                  ))}
                </ul>
              </div>
            </Reveal>
          ))}
        </div>
      </div>
    </section>
  );
}

/* ───────────────────────── Conversão ───────────────────────── */

function PropertyPageMockup() {
  return (
    <div className="relative">
      <div className="absolute -inset-6 rounded-[2rem] bg-gradient-to-tr from-[#7C3AED]/30 via-[#0EA5E9]/20 to-transparent blur-3xl" />
      <div className="relative overflow-hidden rounded-2xl border border-white/10 bg-[#0A0F1E] shadow-2xl">
        <div className="grid h-40 grid-cols-3 gap-1 p-1 sm:h-48">
          <div className="col-span-2 rounded-l-xl bg-gradient-to-br from-sky-500/70 to-indigo-600/70" />
          <div className="grid gap-1">
            <div className="rounded-tr-xl bg-gradient-to-br from-violet-500/60 to-fuchsia-600/60" />
            <div className="relative rounded-br-xl bg-gradient-to-br from-emerald-500/60 to-teal-600/60">
              <span className="absolute bottom-2 right-2 flex items-center gap-1 rounded-md bg-black/50 px-2 py-1 text-[10px] text-white">
                <Camera className="h-3 w-3" /> 18 fotos
              </span>
            </div>
          </div>
        </div>
        <div className="grid gap-4 p-4 sm:grid-cols-[1.3fr_1fr] sm:p-5">
          <div>
            <p className="text-[10px] font-semibold uppercase tracking-wider text-[#7DD3FC]">Venda · Casa</p>
            <p className="mt-1 text-base font-bold text-white">Casa com piscina no Centro</p>
            <p className="mt-1 flex items-center gap-1 text-[11px] text-white/50">
              <MapPin className="h-3 w-3" /> Centro, Sua Cidade
            </p>
            <div className="mt-3 grid grid-cols-3 gap-2">
              {[
                [BedDouble, "3 quartos"],
                [Car, "2 vagas"],
                [Ruler, "180 m²"],
              ].map(([I, t]) => {
                const Icon = I as typeof BedDouble;
                return (
                  <div key={t as string} className="rounded-lg bg-white/5 px-2 py-2 text-center">
                    <Icon className="mx-auto h-3.5 w-3.5 text-[#7DD3FC]" />
                    <p className="mt-1 text-[10px] text-white/70">{t as string}</p>
                  </div>
                );
              })}
            </div>
            <div className="mt-3 space-y-1 rounded-lg border border-white/5 p-2.5 text-[11px]">
              {[
                ["Valor", "R$ 680.000"],
                ["Condomínio", "—"],
                ["IPTU", "R$ 1.200/ano"],
              ].map(([k, v]) => (
                <div key={k} className="flex justify-between text-white/60">
                  <span>{k}</span>
                  <span className="font-semibold text-white">{v}</span>
                </div>
              ))}
            </div>
          </div>
          <div className="rounded-xl border border-white/10 bg-white/[0.04] p-3">
            <p className="text-xs font-bold text-white">Contatar anunciante</p>
            <div className="mt-2 space-y-1.5">
              {["Seu nome", "Telefone"].map((ph) => (
                <div key={ph} className="rounded-md bg-white/5 px-2 py-1.5 text-[10px] text-white/35">
                  {ph}
                </div>
              ))}
              <div className="h-10 rounded-md bg-white/5 px-2 py-1.5 text-[10px] text-white/35">Mensagem…</div>
            </div>
            <div className="mt-2 flex items-center justify-center gap-1 rounded-md bg-[#0EA5E9] py-1.5 text-[10px] font-bold text-white">
              <Send className="h-3 w-3" /> Enviar
            </div>
            <div className="mt-1.5 flex items-center justify-center gap-1 rounded-md bg-[#22C55E] py-1.5 text-[10px] font-bold text-white">
              <MessageCircle className="h-3 w-3" /> WhatsApp
            </div>
          </div>
        </div>
      </div>
      <motion.div
        initial={{ opacity: 0, y: 16 }}
        whileInView={{ opacity: 1, y: 0 }}
        viewport={{ once: true }}
        transition={{ delay: 0.5, duration: 0.6 }}
        className="absolute -bottom-5 -right-3 hidden rounded-xl border border-white/10 bg-[#111A2E]/95 px-3 py-2 shadow-2xl backdrop-blur sm:block"
      >
        <p className="flex items-center gap-1.5 text-xs font-semibold text-white">
          <Users className="h-3.5 w-3.5 text-[#4ADE80]" /> Lead enviado ao painel
        </p>
      </motion.div>
    </div>
  );
}

const CONVERSION = [
  { icon: Send, title: "Formulário de contato", text: "Nome, telefone e mensagem viram lead no painel, ligado ao imóvel." },
  { icon: MessageCircle, title: "WhatsApp em um toque", text: "Botão flutuante com mensagem pronta, e cada clique é registrado." },
  { icon: ImageIcon, title: "Galeria em tela cheia", text: "Fotos grandes, navegação por setas e visualização imersiva." },
  { icon: Tag, title: "Ficha de valores", text: "Preço, condomínio, IPTU e, no aluguel, o total estimado por mês." },
  { icon: Share2, title: "Compartilhar", text: "O visitante envia o imóvel para a família com um toque." },
  { icon: Sparkles, title: "Imóveis parecidos", text: "Sugestões no fim da página mantêm o cliente navegando." },
  { icon: Calculator, title: "Simulador de financiamento", text: "Estimativa das parcelas pelas tabelas Price e SAC, nos imóveis à venda." },
  { icon: MapPin, title: "Mapa da região", text: "O visitante vê o bairro no mapa sem sair da página." },
  { icon: Heart, title: "Favoritos e visita", text: "O visitante salva os imóveis que gostou e pede o agendamento de uma visita." },
];

function Conversion() {
  return (
    <section id="conversao" className="scroll-mt-20 border-t border-white/10 bg-gradient-to-b from-[#0E0B22] to-[#0B0B14]">
      <div className="mx-auto max-w-7xl px-5 py-24 md:py-32">
        <SectionTitle
          kicker="Página do imóvel"
          title="É aqui que a"
          sub="conversão acontece."
          text="Cada imóvel tem uma página feita para tirar dúvidas e levar o visitante ao contato, no celular ou no computador."
        />
        <div className="mt-14 grid items-center gap-14 lg:grid-cols-[1fr_1.1fr]">
          <div className="grid gap-3 sm:grid-cols-2">
            {CONVERSION.map((c, i) => (
              <Reveal key={c.title} delay={(i % 2) * 0.06}>
                <div className="h-full rounded-xl border border-white/10 bg-white/[0.03] p-4">
                  <c.icon className="h-5 w-5 text-[#38BDF8]" />
                  <p className="mt-3 text-sm font-bold text-white">{c.title}</p>
                  <p className="mt-1 text-xs leading-relaxed text-white/55">{c.text}</p>
                </div>
              </Reveal>
            ))}
          </div>
          <Reveal delay={0.1}>
            <PropertyPageMockup />
          </Reveal>
        </div>
      </div>
    </section>
  );
}

/* ───────────────────────── SEO ───────────────────────── */

const SEO = [
  { icon: Link2, title: "URLs amigáveis", text: "Endereços legíveis para cada imóvel, como /casa-com-piscina-centro." },
  { icon: FileSearch, title: "Título e descrição", text: "Gerados para cada página a partir dos dados do imóvel." },
  { icon: ImageIcon, title: "Imagem de prévia", text: "Cada imóvel tem a própria imagem de compartilhamento." },
  { icon: Gauge, title: "Carregamento rápido", text: "Páginas renderizadas no servidor, leves no celular." },
  { icon: Smartphone, title: "Mobile first", text: "Layout pensado primeiro para a tela do celular." },
  { icon: Lock, title: "HTTPS", text: "Certificado SSL em todas as páginas, inclusive no seu domínio." },
  { icon: Globe, title: "Sitemap e dados estruturados", text: "O Google recebe a lista das páginas e os dados de cada imóvel." },
  { icon: Gauge, title: "Analytics e Pixel", text: "Ligue seu Google Analytics e o Pixel da Meta, com aviso de cookies." },
  { icon: Link2, title: "Troca de site sem perder links", text: "Endereços do site antigo redirecionam para os novos." },
];

function Seo() {
  return (
    <section id="seo" className="scroll-mt-16 mx-auto max-w-7xl px-5 py-24 md:py-32">
      <SectionTitle
        kicker="Encontrável"
        title="SEO que ajuda"
        sub="seus imóveis a serem encontrados."
        text="A base técnica que os buscadores e as redes sociais esperam, configurada em todas as páginas."
      />
      <div className="mt-14 grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
        {SEO.map((s, i) => (
          <Reveal key={s.title} delay={(i % 3) * 0.05}>
            <div className="flex h-full items-start gap-3 rounded-xl border border-white/10 bg-white/[0.03] p-5">
              <span className="grid h-9 w-9 shrink-0 place-items-center rounded-lg bg-[#0EA5E9]/15 text-[#38BDF8]">
                <s.icon className="h-4 w-4" />
              </span>
              <div>
                <p className="text-sm font-bold text-white">{s.title}</p>
                <p className="mt-1 text-xs leading-relaxed text-white/55">{s.text}</p>
              </div>
            </div>
          </Reveal>
        ))}
      </div>
      <Reveal delay={0.1}>
        <div className="relative mt-8 overflow-hidden rounded-3xl bg-gradient-to-br from-[#2563EB] via-[#0EA5E9] to-[#6366F1] p-8 md:p-12">
          <div className="absolute -right-16 -top-16 h-64 w-64 rounded-full bg-white/15 blur-3xl" />
          <div className="relative grid items-center gap-8 md:grid-cols-[1.4fr_1fr]">
            <div>
              <p className="text-xl font-bold text-white md:text-2xl">Prévia bonita em todo compartilhamento</p>
              <p className="mt-2 max-w-lg text-white/85">
                Cole o link de um imóvel no WhatsApp, Instagram ou Facebook e ele aparece com foto, título e
                preço. Mais cliques, mais conversas.
              </p>
              <ul className="mt-4 grid gap-1.5 text-sm text-white/90 sm:grid-cols-2">
                {["Imagem gerada por imóvel", "Título com preço", "Link do catálogo inteiro", "Ícone com a sua marca"].map((t) => (
                  <li key={t} className="flex items-center gap-2">
                    <Check className="h-4 w-4" /> {t}
                  </li>
                ))}
              </ul>
            </div>
            <div className="rounded-2xl bg-white/15 p-3 backdrop-blur">
              <div className="overflow-hidden rounded-xl bg-[#0B141A]">
                <div className="h-24 bg-gradient-to-br from-sky-400 to-indigo-600" />
                <div className="p-3">
                  <p className="text-[10px] uppercase text-white/40">suaimobiliaria.com.br</p>
                  <p className="text-sm font-bold text-white">Casa com piscina · R$ 680 mil</p>
                  <p className="text-[11px] text-white/55">3 quartos · 2 vagas · 180 m² · Centro</p>
                </div>
              </div>
            </div>
          </div>
        </div>
      </Reveal>
    </section>
  );
}

/* ───────────────────────── Canais e CRM ───────────────────────── */

const CHANNELS = [
  { icon: Globe, title: "Seu site", text: "Formulários e cliques no WhatsApp, com o imóvel de interesse." },
  { icon: Building2, title: "Portais", soon: true, text: "Feed para ZAP, VivaReal e OLX, com os leads do Grupo OLX no funil." },
  { icon: Megaphone, title: "Anúncios", text: "Links com utm mostram qual campanha trouxe a visita e o contato." },
  { icon: Plug, title: "Make e Zapier", text: "Ligue outras origens, como o Facebook Lead Ads, por essas ferramentas." },
];

const CRM_STEPS = [
  { icon: Inbox, title: "Entrada", text: "Os contatos caem no mesmo funil, cada um com a sua origem." },
  { icon: Shuffle, title: "Distribuição", text: "A roleta entrega o lead ao corretor e pode repassar quando ninguém responde no prazo." },
  { icon: MessageCircle, title: "Atendimento", text: "Histórico, retornos e visitas na agenda de cada corretor." },
  { icon: FileText, title: "Proposta", text: "Propostas e contrapropostas, com a comissão calculada." },
];

function ChannelsAndCrm() {
  return (
    <section id="canais" className="scroll-mt-16 border-t border-white/10 bg-gradient-to-b from-[#0E0B22] to-[#0B0B14]">
      <div className="mx-auto max-w-7xl px-5 py-24 md:py-32">
        <SectionTitle
          kicker="Canais e CRM"
          title="Todos os contatos"
          sub="no mesmo funil."
          text="O site é uma das portas de entrada. Anúncios e integrações chegam ao mesmo painel, conforme o plano, e os portais chegam em breve."
        />
        <div className="mt-14 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
          {CHANNELS.map((c, i) => (
            <Reveal key={c.title} delay={i * 0.05}>
              <div className="h-full rounded-2xl border border-white/10 bg-white/[0.03] p-6">
                <c.icon className="h-5 w-5 text-[#38BDF8]" />
                <p className="mt-4 text-sm font-bold text-white">
                  {c.title}
                  {"soon" in c && <SoonBadge className="ml-2" />}
                </p>
                <p className="mt-2 text-sm leading-relaxed text-white/55">{c.text}</p>
              </div>
            </Reveal>
          ))}
        </div>
        <ol className="mt-6 grid gap-3 rounded-3xl bg-gradient-to-br from-[#2563EB] via-[#0EA5E9] to-[#6366F1] p-4 sm:grid-cols-2 md:p-6 lg:grid-cols-4">
          {CRM_STEPS.map((s, i) => (
            <li key={s.title} className="rounded-2xl bg-white/15 p-5 text-white backdrop-blur">
              <div className="flex items-center justify-between">
                <s.icon className="h-5 w-5" />
                <span className="font-mono text-xs text-white/70">0{i + 1}</span>
              </div>
              <p className="mt-4 text-sm font-bold">{s.title}</p>
              <p className="mt-2 text-sm leading-relaxed text-white/85">{s.text}</p>
            </li>
          ))}
        </ol>
      </div>
    </section>
  );
}

/* ───────────────────────── Indicadores ───────────────────────── */

const METRICS = [
  { icon: Eye, title: "Visualizações do site", text: "Quantas vezes a página inicial e os imóveis foram vistos no período." },
  { icon: Star, title: "Imóveis mais vistos", text: "Quais imóveis chamam atenção e quantos contatos cada um gerou." },
  { icon: Megaphone, title: "Origem e campanha", text: "De onde vêm os leads e o que cada campanha trouxe." },
  { icon: Gauge, title: "Tempo de resposta", text: "Quanto a equipe demora para responder e quem está sem resposta." },
];

const SAMPLE_VIEWS: [string, number][] = [
  ["Casa com piscina no Centro", 100],
  ["Apartamento 2 quartos", 68],
  ["Terreno 360 m²", 35],
];

function Indicators() {
  return (
    <section id="indicadores" className="scroll-mt-16 border-t border-white/10">
      <div className="mx-auto max-w-7xl px-5 py-24 md:py-32">
        <SectionTitle
          kicker="Indicadores"
          title="Saiba o que"
          sub="está trazendo contato."
          text="O gestor acompanha o site e o atendimento no painel, sem precisar configurar ferramenta externa."
        />
        <div className="mt-14 grid items-center gap-14 lg:grid-cols-[1fr_1.1fr]">
          <div className="grid gap-3 sm:grid-cols-2">
            {METRICS.map((m, i) => (
              <Reveal key={m.title} delay={(i % 2) * 0.06}>
                <div className="h-full rounded-xl border border-white/10 bg-white/[0.03] p-4">
                  <m.icon className="h-5 w-5 text-[#38BDF8]" />
                  <p className="mt-3 text-sm font-bold text-white">{m.title}</p>
                  <p className="mt-1 text-xs leading-relaxed text-white/55">{m.text}</p>
                </div>
              </Reveal>
            ))}
          </div>
          <Reveal delay={0.1}>
            <div className="rounded-2xl border border-white/10 bg-[#0A0F1E] p-5 shadow-2xl">
              <p className="text-sm font-bold text-white">Imóveis mais vistos</p>
              <div className="mt-4 space-y-3">
                {SAMPLE_VIEWS.map(([label, width]) => (
                  <div key={label}>
                    <p className="text-xs text-white/70">{label}</p>
                    <div className="mt-1.5 h-2 overflow-hidden rounded-full bg-white/5">
                      <div className="h-full rounded-full bg-gradient-to-r from-[#38BDF8] to-[#C084FC]" style={{ width: `${width}%` }} />
                    </div>
                  </div>
                ))}
              </div>
              <p className="mt-4 text-center text-xs text-white/35">Dados ilustrativos.</p>
            </div>
          </Reveal>
        </div>
      </div>
    </section>
  );
}

/* ───────────────────────── Presença digital (bento) ───────────────────────── */

function Bento() {
  return (
    <section className="border-t border-white/10">
      <div className="mx-auto max-w-7xl px-5 py-24 md:py-32">
        <SectionTitle
          kicker="Presença digital"
          title="Tudo que você precisa"
          sub="para uma presença digital completa."
          text="Site, segurança e atendimento num lugar só, com domínio próprio como adicional, sem depender de agência."
        />
        <div className="mt-14 grid auto-rows-[minmax(150px,auto)] gap-4 md:grid-cols-4">
          <Reveal className="md:col-span-2 md:row-span-2">
            <div className="flex h-full flex-col justify-between rounded-3xl bg-gradient-to-br from-[#BBF7D0] to-[#DCFCE7] p-7 text-[#0B1020]">
              <Globe className="h-8 w-8 text-[#16A34A]" />
              <div>
                <p className="text-3xl font-extrabold tracking-tight md:text-4xl">suaimobiliaria.com.br</p>
                <p className="mt-2 max-w-sm text-[#0B1020]/70">
                  Use o seu domínio, como adicional. A gente configura e o catálogo abre no seu endereço, com links curtos para
                  cada imóvel.
                </p>
              </div>
            </div>
          </Reveal>
          <Reveal delay={0.05}>
            <div className="flex h-full flex-col justify-between rounded-3xl border border-white/10 bg-white/[0.04] p-6">
              <MousePointerClick className="h-6 w-6 text-[#38BDF8]" />
              <div>
                <p className="text-2xl font-extrabold text-white">Leads</p>
                <p className="mt-1 text-sm text-white/55">Formulário e WhatsApp no painel</p>
              </div>
            </div>
          </Reveal>
          <Reveal delay={0.1}>
            <div className="flex h-full flex-col justify-between rounded-3xl bg-gradient-to-br from-[#FBCFE8] to-[#FCE7F3] p-6 text-[#0B1020]">
              <Sparkles className="h-6 w-6 text-[#DB2777]" />
              <div>
                <p className="text-2xl font-extrabold">Sua marca</p>
                <p className="mt-1 text-sm text-[#0B1020]/65">Logo, cor e ícone do site</p>
              </div>
            </div>
          </Reveal>
          <Reveal delay={0.05}>
            <div className="flex h-full flex-col justify-between rounded-3xl border border-white/10 bg-white/[0.04] p-6">
              <Smartphone className="h-6 w-6 text-[#C084FC]" />
              <div>
                <p className="text-2xl font-extrabold text-white">24/7</p>
                <p className="mt-1 text-sm text-white/55">No celular e no computador</p>
              </div>
            </div>
          </Reveal>
          <Reveal delay={0.1}>
            <div className="flex h-full flex-col justify-between rounded-3xl bg-gradient-to-br from-[#99F6E4] to-[#CCFBF1] p-6 text-[#0B1020]">
              <Lock className="h-6 w-6 text-[#0D9488]" />
              <div>
                <p className="text-2xl font-extrabold">SSL</p>
                <p className="mt-1 text-sm text-[#0B1020]/65">HTTPS em todas as páginas</p>
              </div>
            </div>
          </Reveal>
        </div>
      </div>
    </section>
  );
}

/* ───────────────────────── FAQ e CTA ───────────────────────── */

const FAQ = [
  {
    q: "O que é o ImobGrowth Sites?",
    a: "É o site da sua imobiliária, com catálogo de imóveis, página para cada imóvel e captação de leads, conectado ao painel ImobGrowth onde você cadastra e gerencia tudo.",
  },
  {
    q: "Preciso saber programar ou contratar uma agência?",
    a: "Não. Você cadastra os imóveis pelo painel ou pelo app e eles aparecem no site automaticamente. Nossa equipe ajuda na configuração inicial.",
  },
  {
    q: "Posso usar o domínio da minha imobiliária?",
    a: "Sim, como adicional. O site pode abrir no seu endereço (ex.: suaimobiliaria.com.br), com HTTPS. Sem ele, você começa na hora com um endereço ImobGrowth.",
  },
  {
    q: "Como os leads chegam até mim?",
    a: "Pelo formulário “Contatar anunciante” de cada imóvel e pelos cliques no WhatsApp. Os leads do formulário entram no painel com o imóvel de interesse, e você acompanha cada um por etapa.",
  },
  {
    q: "Tem blog e página de lançamento?",
    a: "Sim. Você escreve artigos e lançamentos pelo app. O lançamento tem formulário próprio, e o contato entra no painel.",
  },
  {
    q: "Posso medir visitas e anúncios?",
    a: "Sim. O painel mostra as visualizações do site, os imóveis mais vistos e as campanhas. Se quiser, informe também o ID do seu Google Analytics e do Pixel da Meta: eles só carregam depois que o visitante aceita os cookies.",
  },
  {
    q: "O site integra com portais imobiliários?",
    a: "Em breve. Um link de feed vai levar seus imóveis para ZAP, VivaReal e OLX, e os leads do Grupo OLX vão entrar no funil. O contrato com o portal é feito à parte.",
  },
  {
    q: "Consigo ver o site antes de publicar as alterações?",
    a: "Sim. O editor mostra a prévia da sua marca e do banner no computador e no celular antes de salvar.",
  },
  {
    q: "Como os dados ficam protegidos?",
    a: "O site usa HTTPS, cada pessoa da equipe entra com o próprio acesso e o formulário pede o aceite da política de privacidade (LGPD).",
  },
  {
    q: "Já tenho um site. O que acontece com os links antigos?",
    a: "Você cadastra os endereços antigos e para onde cada um deve ir. Quem clicar no link antigo é levado à página nova.",
  },
  {
    q: "O site tem páginas institucionais e banners?",
    a: "Sim. Sobre, Áreas atendidas e, se você quiser, a página da equipe. Você também coloca um banner de campanha pelo app.",
  },
  {
    q: "O site funciona bem no celular?",
    a: "Sim. Todo o layout foi pensado primeiro para o celular, onde está a maior parte dos visitantes de sites de imóveis.",
  },
  {
    q: "Quando eu vendo ou alugo um imóvel, preciso mexer no site?",
    a: "Não. Basta atualizar o status no painel e o site reflete a mudança.",
  },
  {
    q: "Quanto custa?",
    a: `O plano vale para até ${IMOB_PROPERTY_LIMIT} imóveis, e os valores estão na página de planos. Para uma carteira maior, fale com um especialista pelo WhatsApp.`,
  },
];

function Faq() {
  return (
    <section id="faq-sites" className="border-t border-white/10">
      <div className="mx-auto max-w-7xl px-5 py-24 md:py-32">
        <SectionTitle
          kicker="Dúvidas frequentes"
          title="Tudo sobre o"
          sub="ImobGrowth Sites, direto ao ponto."
          text={
            <>
              Não encontrou sua dúvida?{" "}
              <a href={whatsappLink(WA_SITES)} target="_blank" rel="noopener noreferrer" className="font-semibold text-[#38BDF8] hover:underline">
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
                    <span className="font-mono text-xs text-white/30">{String(i + 1).padStart(2, "0")}</span>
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
    <section className="relative overflow-hidden bg-[#F4F5F8] px-5 py-28 text-center text-[#0B1020] md:py-36">
      <div className="pointer-events-none absolute left-1/2 top-1/2 h-[380px] w-[680px] -translate-x-1/2 -translate-y-1/2 rounded-full bg-[#C7D2FE]/60 blur-[110px]" />
      <Reveal className="relative mx-auto max-w-4xl">
        <h2 className="text-4xl font-extrabold leading-[1.05] tracking-tight md:text-6xl">
          Quer transformar seu site em um canal previsível de{" "}
          <span className="bg-gradient-to-r from-[#0284C7] to-[#7C3AED] bg-clip-text text-transparent">geração de leads</span>?
        </h2>
        <p className="mx-auto mt-5 max-w-xl text-lg text-[#0B1020]/60">
          Coloque seus imóveis no ar com a sua marca e comece a receber contatos no painel.
        </p>
        <div className="mt-9 flex flex-col justify-center gap-3 sm:flex-row">
          <CtaButton href={whatsappLink(WA_SITES)}>Falar com especialista</CtaButton>
          <a
            href={IMOB_APP_URL}
            className="inline-flex items-center justify-center gap-2 rounded-full border border-[#0B1020]/15 px-6 py-3 text-sm font-semibold text-[#0B1020] hover:bg-[#0B1020]/5"
          >
            Já sou cliente
          </a>
        </div>
        <div className="mt-8 flex flex-wrap justify-center gap-2">
          {["Domínio próprio (adicional)", "SSL", "Leads no painel", "Mobile first"].map((c) => (
            <Chip key={c} light>
              {c}
            </Chip>
          ))}
        </div>
      </Reveal>
    </section>
  );
}

export function ImobSites() {
  return (
    <div className="min-h-screen overflow-x-clip bg-[#0B0B14] font-[family-name:var(--font-plus-jakarta-sans)] text-white antialiased selection:bg-[#0EA5E9]/40">
      <Header />
      <main>
        <Hero />
        <Badges />
        <Flow />
        <Editor />
        <Catalog />
        <Conversion />
        <Seo />
        <ChannelsAndCrm />
        <Indicators />
        <Bento />
        <Faq />
        <FinalCta />
      </main>
      <Footer />
    </div>
  );
}
