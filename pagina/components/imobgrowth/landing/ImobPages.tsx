"use client";

import type { ReactNode } from "react";
import { Check, Minus } from "lucide-react";
import { Reveal } from "@/components/ui/reveal";
import { DEMO_HREF, IMOB_APP_URL, whatsappLink } from "./config";
import { findFeature } from "./features";
import { SectionTitle } from "./HomeSections";
import { brl } from "./plans";
import { formatPostDate, POSTS, type Post } from "./posts";
import { CtaButton, Eyebrow, Footer, Header, SoonBadge } from "./shared";

/* ───────────────────────── Moldura ───────────────────────── */

function PageShell({ children }: { children: ReactNode }) {
  return (
    <div className="min-h-screen overflow-x-clip bg-[#070A14] font-[family-name:var(--font-plus-jakarta-sans)] text-white antialiased selection:bg-[#0EA5E9]/40">
      <Header />
      <main>
        {children}
        <section className="px-5 py-24 text-center">
          <h2 className="text-3xl font-extrabold tracking-tight md:text-5xl">Quer ver funcionando?</h2>
          <p className="mx-auto mt-4 max-w-xl text-lg text-white/60">
            Mostramos o ImobGrowth com imóveis de verdade e tiramos suas dúvidas.
          </p>
          <div className="mt-8 flex flex-col justify-center gap-3 sm:flex-row">
            <CtaButton href={DEMO_HREF}>Ver uma demonstração</CtaButton>
            <CtaButton href="/planos" variant="ghost">
              Ver planos
            </CtaButton>
          </div>
        </section>
      </main>
      <Footer />
    </div>
  );
}

function PageHero({ eyebrow, title, text, soon }: { eyebrow: string; title: string; text: string; soon?: boolean }) {
  return (
    <section className="mx-auto max-w-4xl px-5 pb-16 pt-32 text-center md:pt-44">
      <Eyebrow>{eyebrow}</Eyebrow>
      {soon && <SoonBadge className="ml-2" />}
      <h1 className="mt-6 text-4xl font-extrabold leading-[1.05] tracking-tight md:text-6xl">{title}</h1>
      <p className="mx-auto mt-6 max-w-2xl text-lg leading-relaxed text-white/65">{text}</p>
    </section>
  );
}

/* ───────────────────────── Soluções ───────────────────────── */

const SOLUTIONS = {
  autonomo: {
    eyebrow: "Para corretor autônomo",
    title: "Sua carteira organizada e com a sua marca.",
    text: "Você atende, visita e anuncia sozinho. O ImobGrowth junta o catálogo, os contatos e os retornos no celular.",
    pains: [
      ["Fotos espalhadas no celular", "Cada imóvel fica cadastrado uma vez, com fotos, preço e status."],
      ["Cliente pede opções e você monta na mão", "Envie o link do catálogo ou a sugestão de imóveis que combinam com o pedido."],
      ["Retorno que ficou para depois", "Visitas e retornos entram na agenda, com o histórico de cada contato."],
      ["Mensagem chega durante a visita", "Em breve, o assistente de IA, como adicional, vai fazer o primeiro atendimento."],
    ],
  },
  imobiliaria: {
    eyebrow: "Para imobiliárias",
    title: "A equipe inteira no mesmo funil.",
    text: "Cada corretor com o próprio acesso, e o gestor enxergando quem está atendendo o quê.",
    pains: [
      ["Lead parado no WhatsApp de um corretor", "Os contatos entram no sistema, com responsável e histórico."],
      ["Discussão sobre de quem é o cliente", "A roleta entrega o lead a quem está há mais tempo sem receber."],
      ["Gestor sem saber o andamento", "Funil por etapa e ranking da equipe."],
      ["Proposta e comissão em planilha", "Propostas e comissões registradas junto do imóvel e do lead."],
    ],
  },
} as const;

export function ImobSolution({ profile }: { profile: keyof typeof SOLUTIONS }) {
  const s = SOLUTIONS[profile];
  return (
    <PageShell>
      <PageHero eyebrow={s.eyebrow} title={s.title} text={s.text} />
      <section className="mx-auto grid max-w-5xl gap-5 px-5 md:grid-cols-2">
        {s.pains.map(([pain, answer], i) => (
          <Reveal key={pain} delay={(i % 2) * 0.07}>
            <div className="h-full rounded-3xl border border-white/10 bg-[#0B1124] p-7">
              <p className="text-sm font-semibold text-white/45">{pain}</p>
              <p className="mt-3 text-lg leading-relaxed text-white/85">{answer}</p>
            </div>
          </Reveal>
        ))}
      </section>
    </PageShell>
  );
}

/* ───────────────────────── Recursos ───────────────────────── */

export function ImobFeature({ slug }: { slug: string }) {
  const f = findFeature(slug);
  if (!f) return null;
  return (
    <PageShell>
      <PageHero eyebrow={f.label} title={f.title} text={f.text} soon={f.soon} />
      <section className="mx-auto grid max-w-5xl gap-5 px-5 md:grid-cols-2">
        {f.blocks.map(([title, text], i) => (
          <Reveal key={title} delay={(i % 2) * 0.07}>
            <div className="h-full rounded-3xl border border-white/10 bg-[#0B1124] p-7">
              <h2 className="text-lg font-bold">{title}</h2>
              <p className="mt-3 leading-relaxed text-white/65">{text}</p>
            </div>
          </Reveal>
        ))}
      </section>
      {f.note && <p className="mx-auto mt-8 max-w-3xl px-5 text-center text-sm text-white/45">{f.note}</p>}
    </PageShell>
  );
}

/* ───────────────────────── Comparativo ───────────────────────── */

/** [critério, só portais, site próprio + portais] */
const COMPARISON: [string, string | boolean, string | boolean][] = [
  ["Alcance de quem ainda não conhece você", true, true],
  ["Página só com os seus imóveis", "Dentro do portal", true],
  ["Endereço e marca seus", false, true],
  ["Imóveis de concorrentes ao lado", "Sim", "Não no seu site"],
  ["Contatos de várias origens num funil só", false, true],
  ["Cadastro reaproveitado", "Um por portal", "Um só, com envio por feed em breve"],
  ["Custo", "Plano de cada portal", "ImobGrowth, mais os portais que você contratar"],
];

function Cell({ value }: { value: string | boolean }) {
  if (value === true) return <Check aria-label="Sim" className="mx-auto h-5 w-5 text-[#4ADE80]" />;
  if (value === false) return <Minus aria-label="Não" className="mx-auto h-5 w-5 text-white/30" />;
  return <span>{value}</span>;
}

export function ImobPortalsComparison() {
  return (
    <PageShell>
      <PageHero
        eyebrow="Comparativo"
        soon
        title="Site próprio ou só portais?"
        text="Não precisa escolher um. O portal traz alcance; o site próprio guarda a sua marca e os seus contatos. O envio para os portais chega em breve."
      />
      <section className="mx-auto max-w-4xl overflow-x-auto px-5">
        <table className="w-full min-w-[560px] border-collapse text-sm">
          <thead>
            <tr className="border-b border-white/15 text-left">
              <th scope="col" className="py-4 pr-4 font-semibold text-white/50">Critério</th>
              <th scope="col" className="px-4 py-4 text-center font-semibold">Só portais</th>
              <th scope="col" className="px-4 py-4 text-center font-semibold text-[#38BDF8]">ImobGrowth + portais</th>
            </tr>
          </thead>
          <tbody>
            {COMPARISON.map(([label, portals, own]) => (
              <tr key={label} className="border-b border-white/10">
                <th scope="row" className="py-4 pr-4 text-left font-medium text-white/80">{label}</th>
                <td className="px-4 py-4 text-center text-white/60"><Cell value={portals} /></td>
                <td className="bg-[#0EA5E9]/[0.06] px-4 py-4 text-center text-white/85"><Cell value={own} /></td>
              </tr>
            ))}
          </tbody>
        </table>
        <p className="mt-6 text-sm text-white/45">
          O feed vai atender ZAP, VivaReal e OLX. O contrato com cada portal é feito à parte, e as regras de publicação
          são as do portal.
        </p>
      </section>
    </PageShell>
  );
}

/* ───────────────────────── Sobre nós ───────────────────────── */

const ABOUT: [title: string, text: string][] = [
  [
    "Por que existimos",
    "Quem vende e aluga imóvel costuma ter as fotos num lugar, os contatos em outro e os retornos na memória. O ImobGrowth junta tudo isso.",
  ],
  [
    "Como trabalhamos",
    "O imóvel é cadastrado uma vez e aparece no seu site. Os contatos entram no funil, e você acompanha pelo app.",
  ],
  [
    "Nascido em Itapipoca",
    "Somos de Itapipoca, no Ceará, onde fazemos a ativação presencial: configuramos a conta e cadastramos os primeiros imóveis junto com você.",
  ],
  ["Quem desenvolve", "O ImobGrowth é um produto da FGA Group."],
];

export function ImobAbout() {
  return (
    <PageShell>
      <PageHero
        eyebrow="Sobre nós"
        title="Tecnologia para quem vende e aluga imóveis."
        text="Uma plataforma para corretores e imobiliárias terem site com a própria marca e não perderem contatos."
      />
      <section className="mx-auto grid max-w-5xl gap-5 px-5 md:grid-cols-2">
        {ABOUT.map(([title, text], i) => (
          <Reveal key={title} delay={(i % 2) * 0.07}>
            <div className="h-full rounded-3xl border border-white/10 bg-[#0B1124] p-7">
              <h2 className="text-lg font-bold">{title}</h2>
              <p className="mt-3 leading-relaxed text-white/65">{text}</p>
            </div>
          </Reveal>
        ))}
      </section>
    </PageShell>
  );
}

/* ───────────────────────── Contato ───────────────────────── */

const CONTACTS = [
  {
    title: "Conhecer o ImobGrowth",
    text: "Tire dúvidas com um especialista ou peça uma demonstração com imóveis de verdade.",
    links: [
      { href: whatsappLink(), label: "Falar no WhatsApp" },
      { href: DEMO_HREF, label: "Ver uma demonstração" },
    ],
  },
  {
    title: "Já sou cliente",
    text: "Entre na sua conta. O suporte fica dentro do app, onde você abre o chamado e acompanha a resposta.",
    links: [{ href: IMOB_APP_URL, label: "Entrar na minha conta" }],
  },
  {
    title: "Atendimento presencial",
    text: "Estamos em Itapipoca (CE). Combine um encontro com a gente pelo WhatsApp.",
    links: [{ href: whatsappLink("Olá! Quero agendar um encontro presencial em Itapipoca."), label: "Agendar encontro" }],
  },
];

export function ImobContact() {
  return (
    <PageShell>
      <PageHero eyebrow="Contato" title="Fale com o ImobGrowth." text="Escolha o caminho que combina com o que você precisa." />
      <section className="mx-auto grid max-w-5xl gap-5 px-5 md:grid-cols-3">
        {CONTACTS.map((c, i) => (
          <Reveal key={c.title} delay={i * 0.07}>
            <div className="flex h-full flex-col rounded-3xl border border-white/10 bg-[#0B1124] p-7">
              <h2 className="text-lg font-bold">{c.title}</h2>
              <p className="mb-6 mt-3 leading-relaxed text-white/65">{c.text}</p>
              <div className="mt-auto flex flex-col gap-2">
                {c.links.map((link, j) => (
                  <CtaButton key={link.label} href={link.href} variant={j === 0 ? "primary" : "ghost"}>
                    {link.label}
                  </CtaButton>
                ))}
              </div>
            </div>
          </Reveal>
        ))}
      </section>
    </PageShell>
  );
}

/* ───────────────────────── Comparativo com outros sistemas ───────────────────────── */

/**
 * O que cada empresa publicava no site oficial em CHECKED_AT. Ao revisar, atualize a data.
 * Colunas: ImobGrowth, Jetimob, Kenlo, Tecimob, Loft.
 */
const CHECKED_AT = "24/12/2026";
const PAID = "Pago à parte";
const SOON = "Em breve";
const UNKNOWN = "Não informado";
const VENDORS = ["ImobGrowth", "Jetimob", "Kenlo", "Tecimob", "Loft"];

const CRM_ROWS: [string, ...(string | boolean)[]][] = [
  ["Site para a imobiliária", true, true, true, true, true],
  ["CRM com funil", true, true, true, true, true],
  ["Distribuição de leads", true, "Do plano Growth em diante", PAID, true, true],
  ["Portais", SOON, "Mais de 100", "62", true, "Mais de 100"],
  ["App no celular", "Android; iPhone pelo navegador", "Android e iOS", true, "Android e iPhone", "Android e iOS"],
  ["Gestão de locação", true, PAID, PAID, UNKNOWN, PAID],
  ["Financeiro", true, PAID, PAID, "Básico", UNKNOWN],
  ["IA no WhatsApp", SOON, PAID, PAID, UNKNOWN, true],
  ["Claude e ChatGPT", true, "Planos superiores", UNKNOWN, UNKNOWN, UNKNOWN],
];

const COMPETITOR_PRICES = [
  "R$ 269/mês, 2 usuários, no anual",
  "R$ 247/mês, 2 usuários, no anual",
  "R$ 129,90/mês",
  "R$ 129,90 por mês, 1 usuário",
];

const SOURCES = [
  { label: "Jetimob", href: "https://www.jetimob.com/planos" },
  { label: "Kenlo (planos)", href: "https://www.kenlo.com.br/planos" },
  { label: "Kenlo (portais)", href: "https://www.kenlo.com.br/portais" },
  { label: "Tecimob", href: "https://tecimob.com.br/planos/" },
  { label: "Loft", href: "https://loft.com.br/para-imobiliarias/crm-para-imobiliarias/" },
];

export function ImobComparison({ fromPrice }: { fromPrice?: number }) {
  const price = fromPrice === undefined ? "Sob consulta" : `A partir de ${brl(fromPrice)}/mês`;
  const rows: typeof CRM_ROWS = [...CRM_ROWS, ["Preço inicial", price, ...COMPETITOR_PRICES]];
  return (
    <PageShell>
      <PageHero
        eyebrow="Comparação"
        title="ImobGrowth e outros sistemas imobiliários."
        text="Recursos e preços lado a lado, para você escolher o que faz sentido para o tamanho da sua operação."
      />
      <section className="mx-auto max-w-6xl px-5">
        <div className="overflow-x-auto">
          <table className="w-full min-w-[820px] border-collapse text-sm">
            <thead>
              <tr className="border-b border-white/15 text-left">
                <th scope="col" className="py-4 pr-4 font-semibold text-white/50">Recurso</th>
                {VENDORS.map((v, i) => (
                  <th key={v} scope="col" className={`px-3 py-4 text-center font-semibold ${i === 0 ? "text-[#38BDF8]" : ""}`}>
                    {v}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody>
              {rows.map(([label, ...values]) => (
                <tr key={label} className="border-b border-white/10">
                  <th scope="row" className="py-4 pr-4 text-left font-medium text-white/80">{label}</th>
                  {values.map((value, i) => (
                    <td
                      key={VENDORS[i]}
                      className={`px-3 py-4 text-center ${i === 0 ? "bg-[#0EA5E9]/[0.06] text-white/85" : "text-white/60"}`}
                    >
                      <Cell value={value} />
                    </td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        <p className="mt-6 text-sm text-white/45">
          Informações publicadas nos sites oficiais e consultadas em {CHECKED_AT}. Recursos, planos e preços mudam, então
          confirme com cada fornecedor. “Não informado” quer dizer que não encontramos a informação nas páginas
          consultadas. As marcas pertencem aos respectivos donos.
        </p>
        <p className="mt-3 text-sm text-white/45">
          Fontes:{" "}
          {SOURCES.map((s, i) => (
            <span key={s.href}>
              {i > 0 && ", "}
              <a href={s.href} target="_blank" rel="noopener noreferrer nofollow" className="underline hover:text-white">
                {s.label}
              </a>
            </span>
          ))}
          .
        </p>
        <p className="mt-8 text-center">
          <a href="/comparativo/portais" className="text-sm font-semibold text-[#38BDF8] hover:underline">
            Site próprio ou só portais?
          </a>
        </p>
      </section>
    </PageShell>
  );
}

/* ───────────────────────── Blog ───────────────────────── */

export function ImobBlog() {
  return (
    <PageShell>
      <section className="pt-32 md:pt-44">
        <SectionTitle eyebrow="Blog" title="Para vender e alugar melhor." text="Textos curtos para o dia a dia do corretor." />
      </section>
      <section className="mx-auto mt-14 grid max-w-6xl gap-5 px-5 md:grid-cols-3">
        {POSTS.map((p) => (
          <a key={p.slug} href={`/blog/${p.slug}`} className="flex h-full flex-col rounded-3xl border border-white/10 bg-[#0B1124] p-7 transition-colors hover:border-[#0EA5E9]/50">
            <span className="text-xs text-white/40">{formatPostDate(p.date)}</span>
            <span className="mt-3 text-xl font-bold">{p.title}</span>
            <span className="mt-3 text-sm leading-relaxed text-white/60">{p.description}</span>
          </a>
        ))}
      </section>
    </PageShell>
  );
}

export function ImobBlogPost({ post }: { post: Post }) {
  return (
    <PageShell>
      <article className="mx-auto max-w-2xl px-5 pt-32 md:pt-44">
        <a href="/blog" className="text-sm font-semibold text-[#38BDF8] hover:underline">Voltar ao blog</a>
        <h1 className="mt-6 text-3xl font-extrabold leading-tight tracking-tight md:text-5xl">{post.title}</h1>
        <p className="mt-4 text-sm text-white/40">{formatPostDate(post.date)}</p>
        {post.sections.map((s, i) => (
          <section key={s.heading ?? i} className="mt-10 space-y-4">
            {s.heading && <h2 className="text-2xl font-bold">{s.heading}</h2>}
            {s.paragraphs.map((text) => (
              <p key={text} className="text-lg leading-relaxed text-white/70">{text}</p>
            ))}
          </section>
        ))}
      </article>
    </PageShell>
  );
}
