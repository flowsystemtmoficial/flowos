"use client";

import { MessageCircle, BarChart3, Check, Globe, Zap } from "lucide-react";
import { Reveal } from "@/components/ui/reveal";
import { Accordion, AccordionContent, AccordionItem, AccordionTrigger } from "@/components/ui/accordion";
import { DEMO_HREF, IMOB_APP_URL, IMOB_PROPERTY_LIMIT, whatsappLink } from "./config";
import { Agents, AskYourData, FeatureTabs, Integrations, PriceTeaser, WhatsAppAssistant } from "./HomeSections";
import { BrowserMockup } from "./mockups";
import { brl } from "./plans";
import { CtaButton, Eyebrow, Footer, Header } from "./shared";

const ACCENT = "#0EA5E9";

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
              Cadastre uma vez e tenha site com a sua marca e leads num funil só, tudo do celular.
              Portais e assistente no WhatsApp em breve. App com a sua marca e domínio próprio são
              adicionais.
            </p>
          </Reveal>
          <Reveal delay={0.18}>
            <div className="mt-9 flex flex-col gap-3 sm:flex-row">
              <CtaButton href={DEMO_HREF}>Ver uma demonstração</CtaButton>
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
                { icon: Globe, t: "Domínio próprio como adicional" },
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

const faq = (fromPrice?: number) => [
  {
    q: "Quanto custa?",
    a:
      fromPrice === undefined
        ? "Fale com a gente para saber os valores, a implantação e o que está incluído."
        : `Os planos começam em ${brl(fromPrice)} por mês, para até ${IMOB_PROPERTY_LIMIT} imóveis. A página de planos mostra a implantação, o que está incluído e os adicionais.`,
  },
  {
    q: "O ImobGrowth substitui os portais?",
    a: "Não. O envio dos imóveis para ZAP, VivaReal e OLX e a entrada dos leads do Grupo OLX no funil chegam em breve. O contrato com o portal é feito à parte.",
  },
  {
    q: "Como vai funcionar o assistente de IA no WhatsApp?",
    a: "Ele chega em breve, como adicional. Vai responder o contato novo, perguntar o que a pessoa procura, passar o resumo ao corretor e parar quando alguém da equipe responder.",
  },
  {
    q: "Posso perguntar sobre meus dados pelo ChatGPT ou Claude?",
    a: "Sim. O gestor gera um endereço no painel e o adiciona como conector na conta dele. A IA consulta funil, leads, imóveis, agenda, propostas e a equipe, sem alterar nada. De cliente, só o primeiro nome aparece.",
  },
  {
    q: "Consigo levar os imóveis que já tenho?",
    a: "Sim. Nossa equipe ajuda a importar os primeiros imóveis e a deixar o site no ar com você.",
  },
  {
    q: "Posso usar o domínio da minha imobiliária?",
    a: "Sim, como adicional. Seu catálogo pode ficar no seu próprio endereço (ex.: suaimobiliaria.com.br), e nossa equipe ajuda na configuração.",
  },
  {
    q: "Funciona no celular? Tem suporte?",
    a: "Sim. O painel funciona no navegador e há app Android. O site público é otimizado para celular, e você abre chamados direto pelo app.",
  },
];

function Faq({ fromPrice }: { fromPrice?: number }) {
  return (
    <section id="faq" className="scroll-mt-24 mx-auto max-w-4xl px-5 py-24 md:py-32">
      <Reveal className="text-center">
        <Eyebrow>Dúvidas frequentes</Eyebrow>
        <h2 className="mt-5 text-4xl font-extrabold tracking-tight text-white md:text-5xl">Respostas diretas.</h2>
      </Reveal>
      <Reveal delay={0.1} className="mt-12">
        <Accordion type="single" collapsible className="rounded-3xl border border-white/10 bg-white/[0.02] px-6">
          {faq(fromPrice).map((f, i) => (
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
          <CtaButton href={DEMO_HREF}>Ver uma demonstração</CtaButton>
          <CtaButton href={whatsappLink()} variant="ghost">
            <MessageCircle className="h-4 w-4" /> Chamar no WhatsApp
          </CtaButton>
        </div>
      </Reveal>
    </section>
  );
}

/* ───────────────────────── Página ───────────────────────── */

export function ImobLanding({ fromPrice }: { fromPrice?: number }) {
  return (
    <div
      className="min-h-screen overflow-x-clip bg-[#070A14] font-[family-name:var(--font-plus-jakarta-sans)] text-white antialiased selection:bg-[#0EA5E9]/40"
      style={{ ["--imob-accent" as string]: ACCENT }}
    >
      <Header />
      <main>
        <Hero />
        <Stats />
        <WhatsAppAssistant />
        <Agents />
        <AskYourData />
        <FeatureTabs />
        <Integrations />
        <HowItWorks />
        <PriceTeaser fromPrice={fromPrice} />
        <BlueBanner />
        <Faq fromPrice={fromPrice} />
        <FinalCta />
      </main>
      <Footer />
    </div>
  );
}
