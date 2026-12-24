"use client";

import type { ReactNode } from "react";
import { Check, Minus } from "lucide-react";
import { Reveal } from "@/components/ui/reveal";
import { DEMO_HREF } from "./config";
import { SectionTitle } from "./HomeSections";
import { formatPostDate, POSTS, type Post } from "./posts";
import { CtaButton, Eyebrow, Footer, Header } from "./shared";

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

function PageHero({ eyebrow, title, text }: { eyebrow: string; title: string; text: string }) {
  return (
    <section className="mx-auto max-w-4xl px-5 pb-16 pt-32 text-center md:pt-44">
      <Eyebrow>{eyebrow}</Eyebrow>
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
      ["Mensagem chega durante a visita", "O assistente de IA, contratado como adicional, faz o primeiro atendimento."],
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

/* ───────────────────────── Comparativo ───────────────────────── */

/** [critério, só portais, site próprio + portais] */
const COMPARISON: [string, string | boolean, string | boolean][] = [
  ["Alcance de quem ainda não conhece você", true, true],
  ["Página só com os seus imóveis", "Dentro do portal", true],
  ["Endereço e marca seus", false, true],
  ["Imóveis de concorrentes ao lado", "Sim", "Não no seu site"],
  ["Contatos de várias origens num funil só", false, true],
  ["Cadastro reaproveitado", "Um por portal", "Um só, enviado por feed"],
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
        title="Site próprio ou só portais?"
        text="Não precisa escolher um. O portal traz alcance; o site próprio guarda a sua marca e os seus contatos."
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
          O feed atende ZAP, VivaReal e OLX. O contrato com cada portal é feito à parte, e as regras de publicação são
          as do portal.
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
