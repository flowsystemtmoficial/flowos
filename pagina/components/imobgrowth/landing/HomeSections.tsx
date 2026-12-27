"use client";

import { useState, type ReactNode } from "react";
import { BellRing, Check, FileText, MessageCircle, Sparkles, Target } from "lucide-react";
import { Reveal } from "@/components/ui/reveal";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { DEMO_HREF, IMOB_DEMO_SITE_URL, IMOB_PROPERTY_LIMIT } from "./config";
import { BrowserMockup, LeadsMockup, PhoneMockup } from "./mockups";
import { brl } from "./plans";
import { CtaButton, Eyebrow, SoonBadge } from "./shared";

export function SectionTitle({ eyebrow, title, text }: { eyebrow: string; title: string; text?: string }) {
  return (
    <Reveal className="mx-auto max-w-3xl text-center">
      <Eyebrow>{eyebrow}</Eyebrow>
      <h2 className="mt-5 text-4xl font-extrabold tracking-tight text-white md:text-5xl">{title}</h2>
      {text && <p className="mt-5 text-lg text-white/60">{text}</p>}
    </Reveal>
  );
}

function CheckList({ items }: { items: string[] }) {
  return (
    <ul className="space-y-3">
      {items.map((item) => (
        <li key={item} className="flex items-start gap-3 text-white/80">
          <span className="mt-0.5 grid h-5 w-5 shrink-0 place-items-center rounded-full bg-[#0EA5E9]/20">
            <Check className="h-3 w-3 text-[#38BDF8]" />
          </span>
          {item}
        </li>
      ))}
    </ul>
  );
}

/* ───────────────────────── Assistente no WhatsApp ───────────────────────── */

const SCENARIOS = [
  {
    id: "alugar",
    label: "Quero alugar",
    chat: [
      ["client", "Oi, vocês têm apartamento pra alugar?"],
      ["bot", "Sou o assistente virtual da imobiliária. Temos sim. Em qual bairro você procura?"],
      ["client", "Aldeota, 2 quartos, até 2.500"],
      ["bot", "Tenho um apartamento de 2 quartos na Aldeota por R$ 2.400 por mês. Para quando você precisa?"],
    ],
    summary: "Aluguel · Aldeota · 2 quartos · até R$ 2.500",
  },
  {
    id: "comprar",
    label: "Quero comprar",
    chat: [
      ["client", "Boa noite, procuro casa pra comprar"],
      ["bot", "Sou o assistente virtual da imobiliária. Qual faixa de valor você tem em mente?"],
      ["client", "Uns 700 mil, se tiver piscina melhor"],
      ["bot", "Temos uma casa com piscina no Centro por R$ 680 mil. Quantos quartos você precisa?"],
    ],
    summary: "Compra · casa com piscina · até R$ 700 mil",
  },
  {
    id: "visitar",
    label: "Quero visitar",
    chat: [
      ["client", "Vi a casa com piscina no site. Dá pra visitar?"],
      ["bot", "Sou o assistente virtual da imobiliária. Um corretor vai continuar com você para combinar a visita."],
    ],
    summary: "Pediu visita · casa com piscina",
  },
] as const;

export function WhatsAppAssistant() {
  const [active, setActive] = useState<string>(SCENARIOS[0].id);
  const scenario = SCENARIOS.find((s) => s.id === active) ?? SCENARIOS[0];
  return (
    <section id="assistente" className="scroll-mt-24 mx-auto grid max-w-7xl items-center gap-14 px-5 py-24 md:py-32 lg:grid-cols-2">
      <Reveal>
        <Eyebrow>Assistente no WhatsApp</Eyebrow>
        <SoonBadge className="ml-2" />
        <h2 className="mt-5 text-4xl font-extrabold leading-tight tracking-tight text-white md:text-5xl">
          Chegou fora de hora? <span className="text-[#4ADE80]">O cliente vai ser atendido.</span>
        </h2>
        <p className="mt-5 text-lg leading-relaxed text-white/60">
          O assistente vai receber o contato novo, perguntar o que ele procura usando os seus imóveis e passar para o
          corretor com um resumo.
        </p>
        <div className="mt-6">
          <CheckList
            items={[
              "Vai se apresentar como assistente virtual",
              "Não vai negociar preço nem marcar data: isso é com o corretor",
              "Vai sair da conversa assim que alguém da equipe responder",
            ]}
          />
        </div>
        <p className="mt-6 text-sm text-white/45">
          Em breve, como adicional.
        </p>
        <div className="mt-8">
          <CtaButton href={DEMO_HREF}>Ver uma demonstração</CtaButton>
        </div>
      </Reveal>
      <Reveal delay={0.1}>
        <div className="mx-auto max-w-md">
          <p className="mb-3 text-sm text-white/55">Toque em uma situação:</p>
          <div className="mb-4 flex flex-wrap gap-2">
            {SCENARIOS.map((s) => (
              <button
                key={s.id}
                type="button"
                aria-pressed={active === s.id}
                onClick={() => setActive(s.id)}
                className={`rounded-full border px-4 py-2 text-sm font-semibold transition-colors ${
                  active === s.id ? "border-[#22C55E] bg-[#22C55E]/15 text-white" : "border-white/15 text-white/60 hover:text-white"
                }`}
              >
                {s.label}
              </button>
            ))}
          </div>
          <div aria-live="polite" className="min-h-[380px] space-y-3 rounded-3xl border border-white/10 bg-[#0B141A] p-4">
            {scenario.chat.map(([from, text]) => (
              <p
                key={text}
                className={`max-w-[85%] rounded-xl px-3 py-2 text-sm text-white ${
                  from === "bot" ? "ml-auto rounded-tr-none bg-[#005C4B]" : "rounded-tl-none bg-[#1F2C34]"
                }`}
              >
                {text}
              </p>
            ))}
            <div className="flex items-start gap-3 rounded-xl border border-[#0EA5E9]/30 bg-[#111A2E] p-3">
              <BellRing className="mt-0.5 h-4 w-4 shrink-0 text-[#38BDF8]" />
              <div>
                <p className="text-xs font-semibold text-white">Aviso para o corretor</p>
                <p className="text-xs text-white/60">{scenario.summary}</p>
              </div>
            </div>
          </div>
          <p className="mt-2 text-center text-xs text-white/35">Conversa ilustrativa.</p>
        </div>
      </Reveal>
    </section>
  );
}

/* ───────────────────────── Perguntar aos dados (MCP) ───────────────────────── */

const QUESTIONS: { id: string; label: string; question: string; columns: string[]; rows: string[][]; answer: string }[] = [
  {
    id: "corretores",
    label: "Desempenho dos corretores",
    question: "Como foi o desempenho dos corretores nos últimos seis meses?",
    columns: ["Corretor", "Leads", "Vendas", "Conversão"],
    rows: [
      ["Ana", "84", "11", "13%"],
      ["Bruno", "79", "8", "10%"],
      ["Carla", "91", "5", "5%"],
    ],
    answer: "Carla recebeu mais leads e converteu menos. Vale olhar o tempo de resposta e os motivos de perda.",
  },
  {
    id: "origem",
    label: "De onde vêm as vendas",
    question: "De onde estão vindo as vendas?",
    columns: ["Origem", "Leads", "Vendas", "Conversão"],
    rows: [
      ["Site", "120", "12", "10%"],
      ["WhatsApp", "88", "9", "10%"],
      ["Indicação", "96", "3", "3%"],
    ],
    answer: "O site e o WhatsApp trazem a maior parte das vendas. A indicação gera volume, mas fecha menos.",
  },
  {
    id: "funil",
    label: "Onde o funil trava",
    question: "Onde os atendimentos estão travando?",
    columns: ["Etapa", "Leads", "Parados", "Sem retorno"],
    rows: [
      ["Em contato", "34", "14", "9"],
      ["Visita", "12", "3", "2"],
      ["Proposta", "6", "1", "0"],
    ],
    answer: "O gargalo está em Em contato: 14 atendimentos parados e 9 sem retorno agendado.",
  },
  {
    id: "sem-visita",
    label: "Imóveis sem visita",
    question: "Quais imóveis estão sem visita?",
    columns: ["Imóvel", "Bairro", "Preço", "Leads"],
    rows: [
      ["Casa 3 quartos", "Centro", "R$ 520 mil", "0"],
      ["Apartamento 2 quartos", "Aldeota", "R$ 390 mil", "7"],
      ["Terreno", "Messejana", "R$ 180 mil", "1"],
    ],
    answer: "O apartamento na Aldeota tem 7 interessados e nenhuma visita. Comece por ele.",
  },
];

export function AskYourData() {
  const [active, setActive] = useState<string>(QUESTIONS[0].id);
  const item = QUESTIONS.find((q) => q.id === active) ?? QUESTIONS[0];
  return (
    <section id="pergunte" className="scroll-mt-24 mx-auto grid max-w-7xl items-center gap-14 px-5 py-24 md:py-32 lg:grid-cols-2">
      <Reveal>
        <Eyebrow>Claude e ChatGPT</Eyebrow>
        <h2 className="mt-5 text-4xl font-extrabold leading-tight tracking-tight text-white md:text-5xl">
          Pergunte à IA sobre <span className="text-[#38BDF8]">a sua imobiliária.</span>
        </h2>
        <p className="mt-5 text-lg leading-relaxed text-white/60">
          Conecte o ImobGrowth à sua conta do Claude ou do ChatGPT e pergunte em português. A resposta sai dos dados do seu
          CRM, pelo padrão MCP.
        </p>
        <div className="mt-6">
          <CheckList
            items={[
              "Só leitura: a IA consulta, não altera nada",
              "Só o gestor gera o endereço de conexão, e desliga quando quiser",
              "Clientes aparecem apenas pelo primeiro nome",
            ]}
          />
        </div>
        <div className="mt-8">
          <CtaButton href={DEMO_HREF}>Ver uma demonstração</CtaButton>
        </div>
      </Reveal>
      <Reveal delay={0.1} className="min-w-0">
        <p className="mb-3 text-sm text-white/55">Toque em uma pergunta:</p>
        <div className="mb-4 flex flex-wrap gap-2">
          {QUESTIONS.map((q) => (
            <button
              key={q.id}
              type="button"
              aria-pressed={active === q.id}
              onClick={() => setActive(q.id)}
              className={`rounded-full border px-4 py-2 text-sm font-semibold transition-colors ${
                active === q.id ? "border-[#0EA5E9] bg-[#0EA5E9]/15 text-white" : "border-white/15 text-white/60 hover:text-white"
              }`}
            >
              {q.label}
            </button>
          ))}
        </div>
        <div aria-live="polite" className="min-h-[360px] space-y-4 rounded-3xl border border-white/10 bg-[#0B1124] p-4">
          <p className="ml-auto max-w-[85%] rounded-xl rounded-tr-none bg-white/10 px-3 py-2 text-sm text-white">{item.question}</p>
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="text-white/45">
                <tr>
                  {item.columns.map((c) => (
                    <th key={c} className="border-b border-white/10 px-2 py-2 font-semibold">
                      {c}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody className="text-white/80">
                {item.rows.map((row) => (
                  <tr key={row[0]}>
                    {row.map((cell, i) => (
                      <td key={i} className="border-b border-white/5 px-2 py-2.5">
                        {cell}
                      </td>
                    ))}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <p className="text-sm leading-relaxed text-white/70">{item.answer}</p>
        </div>
        <p className="mt-2 text-center text-xs text-white/35">Conversa ilustrativa, com dados fictícios.</p>
      </Reveal>
    </section>
  );
}

/* ───────────────────────── IA e automação ───────────────────────── */

const AGENTS = [
  {
    icon: MessageCircle,
    name: "Atendimento no WhatsApp",
    text: "Vai responder o contato novo, entender o que ele procura e entregar o resumo para o corretor.",
    color: "bg-[#16A34A]",
    soon: true,
  },
  {
    icon: FileText,
    name: "Descrição de anúncio",
    text: "Escreve o texto do imóvel a partir dos dados que você cadastrou, sem inventar o que ele não tem.",
    color: "bg-[#7C3AED]",
  },
  {
    icon: Target,
    name: "Sugestão de imóveis",
    text: "Mostra quais imóveis da carteira combinam com cada lead: bairro, tipo, quartos e preço.",
    color: "bg-[#0EA5E9]",
  },
];

export function Agents() {
  return (
    <section className="border-y border-white/10 bg-white/[0.02]">
      <div className="mx-auto max-w-7xl px-5 py-24">
        <SectionTitle eyebrow="IA e automação" title="Menos digitação, mais atendimento." />
        <div className="mt-14 grid gap-5 md:grid-cols-3">
          {AGENTS.map((a, i) => (
            <Reveal key={a.name} delay={i * 0.07}>
              <div className="h-full rounded-3xl border border-white/10 bg-[#0B1124] p-7">
                <span className={`grid h-12 w-12 place-items-center rounded-2xl ${a.color} text-white`}>
                  <a.icon className="h-6 w-6" />
                </span>
                <h3 className="mt-6 text-xl font-bold text-white">
                  {a.name}
                  {a.soon && <SoonBadge className="ml-2 align-middle" />}
                </h3>
                <p className="mt-2 leading-relaxed text-white/60">{a.text}</p>
              </div>
            </Reveal>
          ))}
        </div>
      </div>
    </section>
  );
}

/* ───────────────────────── Recursos em abas ───────────────────────── */

function ListCard({ title, rows }: { title: string; rows: [string, string][] }) {
  return (
    <div className="rounded-2xl border border-white/10 bg-[#0A0F1E] p-5 shadow-2xl">
      <p className="mb-4 text-sm font-bold text-white">{title}</p>
      <div className="space-y-2">
        {rows.map(([label, value]) => (
          <div key={label} className="flex items-center justify-between gap-3 rounded-lg border border-white/5 bg-white/[0.03] px-3 py-3 text-xs">
            <span className="font-semibold text-white">{label}</span>
            <span className="text-right text-white/55">{value}</span>
          </div>
        ))}
      </div>
    </div>
  );
}

const TABS: { id: string; label: string; title: string; bullets: string[]; visual: ReactNode; soon?: boolean }[] = [
  {
    id: "site",
    label: "Site",
    title: "Seu site, com a sua marca.",
    bullets: ["Catálogo com busca e filtros", "Uma página para cada imóvel", "Link com foto e preço na prévia do WhatsApp", "Domínio próprio como adicional"],
    visual: <BrowserMockup />,
  },
  {
    id: "leads",
    label: "Leads",
    title: "Cada interessado com nome, imóvel e etapa.",
    bullets: ["Contatos do site e do WhatsApp no mesmo funil", "Visitas e retornos na agenda", "Histórico de cada atendimento"],
    visual: <LeadsMockup />,
  },
  {
    id: "whatsapp",
    label: "WhatsApp",
    title: "O número da imobiliária dentro do CRM.",
    bullets: ["Quem chama vira lead", "Resposta pelo próprio painel", "Catálogo inteiro em um link"],
    visual: <PhoneMockup />,
  },
  {
    id: "portais",
    label: "Portais",
    soon: true,
    title: "Cadastre uma vez, anuncie nos portais.",
    bullets: ["Feed de imóveis para ZAP, VivaReal e OLX", "Leads do Grupo OLX direto no funil", "O contrato com o portal é feito à parte"],
    visual: (
      <ListCard
        title="Anunciar em portais (em breve)"
        rows={[
          ["ZAP", "Vai receber o seu feed"],
          ["VivaReal", "Vai receber o seu feed"],
          ["OLX", "Vai receber o seu feed"],
          ["Lead do portal", "Vai entrar no funil"],
        ]}
      />
    ),
  },
  {
    id: "equipe",
    label: "Equipe",
    title: "Cada corretor com o próprio acesso.",
    bullets: ["Roleta de leads para quem está há mais tempo sem receber", "Ranking da equipe", "Propostas e comissões"],
    visual: (
      <ListCard
        title="Equipe"
        rows={[
          ["Gestor", "Vê todos os leads"],
          ["Corretor", "Vê os próprios leads"],
          ["Roleta", "Distribui os contatos"],
          ["Propostas", "Com comissão calculada"],
        ]}
      />
    ),
  },
];

export function FeatureTabs() {
  return (
    <section id="recursos" className="scroll-mt-24 mx-auto max-w-7xl px-5 py-24 md:py-32">
      <SectionTitle eyebrow="Recursos" title="Do anúncio à proposta, no mesmo lugar." />
      <Tabs defaultValue={TABS[0].id} className="mt-12">
        <TabsList className="mx-auto flex h-auto max-w-full flex-wrap justify-center gap-2 bg-transparent p-0">
          {TABS.map((t) => (
            <TabsTrigger
              key={t.id}
              value={t.id}
              className="flex-none rounded-full border border-white/15 px-5 py-2.5 text-sm font-semibold text-white/60 data-[state=active]:border-[#0EA5E9] data-[state=active]:bg-[#0EA5E9] data-[state=active]:text-white dark:text-white/60 dark:data-[state=active]:bg-[#0EA5E9] dark:data-[state=active]:text-white"
            >
              {t.label}
              {t.soon && <SoonBadge className="ml-2" />}
            </TabsTrigger>
          ))}
        </TabsList>
        {TABS.map((t) => (
          <TabsContent key={t.id} value={t.id} className="mt-14">
            <div className="grid items-center gap-14 lg:grid-cols-2">
              <div>
                {t.soon && <SoonBadge className="mb-3" />}
                <h3 className="text-3xl font-extrabold leading-tight tracking-tight text-white md:text-4xl">{t.title}</h3>
                <div className="mt-6">
                  <CheckList items={t.bullets} />
                </div>
                {t.id === "site" && IMOB_DEMO_SITE_URL && (
                  <div className="mt-8">
                    <CtaButton href={IMOB_DEMO_SITE_URL} variant="ghost">
                      Ver site de exemplo
                    </CtaButton>
                  </div>
                )}
              </div>
              <div>{t.visual}</div>
            </div>
          </TabsContent>
        ))}
      </Tabs>
    </section>
  );
}

/* ───────────────────────── Integrações e preço ───────────────────────── */

const INTEGRATIONS = ["WhatsApp", "Google Analytics", "Meta Pixel", "Make", "Zapier"];

export function Integrations() {
  return (
    <section className="border-y border-white/10 bg-white/[0.02]">
      <div className="mx-auto max-w-5xl px-5 py-16 text-center">
        <p className="text-sm font-semibold text-white/60">Funciona junto com o que você já usa</p>
        <ul className="mt-6 flex flex-wrap justify-center gap-3">
          {INTEGRATIONS.map((name) => (
            <li key={name} className="rounded-full border border-white/15 bg-white/[0.04] px-5 py-2.5 text-sm font-semibold text-white/80">
              {name}
            </li>
          ))}
        </ul>
        <p className="mt-5 text-sm text-white/45">
          <SoonBadge className="mr-2" />
          ZAP, VivaReal e OLX
        </p>
      </div>
    </section>
  );
}

export function PriceTeaser({ fromPrice }: { fromPrice?: number }) {
  return (
    <section className="mx-auto max-w-4xl px-5 py-24 text-center">
      <Reveal>
        <Sparkles className="mx-auto h-6 w-6 text-[#38BDF8]" />
        <h2 className="mt-4 text-4xl font-extrabold tracking-tight text-white md:text-5xl">
          {fromPrice === undefined ? (
            "Planos e preços"
          ) : (
            <>
              A partir de {brl(fromPrice)}
              <span className="text-2xl font-semibold text-white/55">/mês</span>
            </>
          )}
        </h2>
        <p className="mx-auto mt-4 max-w-xl text-lg text-white/60">
          Plano com até {IMOB_PROPERTY_LIMIT} imóveis. Veja o que vem nele e quais são os adicionais. Carteira maior? Fale
          com a gente.
        </p>
        <div className="mt-8 flex flex-col justify-center gap-3 sm:flex-row">
          <CtaButton href="/planos">Ver planos</CtaButton>
          <CtaButton href={DEMO_HREF} variant="ghost">
            Ver uma demonstração
          </CtaButton>
        </div>
      </Reveal>
    </section>
  );
}
