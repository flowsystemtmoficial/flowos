import type { Metadata } from "next";
import { headers } from "next/headers";
import Link from "next/link";
import { notFound } from "next/navigation";
import { catalogBase, fetchImobSite } from "@/lib/imobgrowth";

export const dynamic = "force-dynamic";

export const metadata: Metadata = { title: "Política de privacidade", robots: { index: false } };

type Params = { params: Promise<{ slug: string }> };

export default async function ImobPrivacyPage({ params }: Params) {
  const { slug } = await params;
  const data = await fetchImobSite(slug);
  if (!data) notFound();
  const { tenant } = data;
  const base = catalogBase(slug, (await headers()).get("x-imob-base"));
  const sections: [string, string][] = [
    [
      "Quem trata seus dados",
      `${tenant.name} é responsável pelos dados enviados neste site. A plataforma ImobGrowth armazena e processa esses dados em nome de ${tenant.name}.`,
    ],
    [
      "O que coletamos",
      "Nome, telefone, e-mail e a mensagem que você enviar, o imóvel de interesse e a origem da visita (por exemplo, a campanha que trouxe você). Para evitar abusos, guardamos um código derivado do seu endereço IP, e não o endereço em si. Para entender o uso do site, sem cookie e sem identificar você, contamos as páginas vistas, o tempo de navegação, o tipo de aparelho, a cidade aproximada, o site ou a campanha que trouxe a visita, os filtros de busca usados e o avanço no formulário de contato. O endereço IP não é guardado: ele vira um código que muda a cada dia.",
    ],
    ["Para que usamos", "Para responder ao seu contato, apresentar imóveis e acompanhar o atendimento. Não vendemos seus dados."],
    [
      "Cookies",
      "Se o site usar Google Analytics ou o Pixel da Meta, eles só são carregados depois que você aceitar o aviso de cookies, e esses serviços recebem dados de navegação. O mapa da região só carrega o Google Maps quando você pede.",
    ],
    [
      "Atendimento automatizado",
      "O atendimento pelo WhatsApp pode começar por um assistente virtual, que usa inteligência artificial do Google para processar as mensagens. Você pode pedir uma pessoa a qualquer momento.",
    ],
    [
      "Seus direitos",
      `Pela LGPD você pode pedir acesso, correção ou exclusão dos seus dados e retirar o consentimento. Basta falar com ${tenant.name} pelos contatos deste site.`,
    ],
  ];
  return (
    <main className="min-h-screen bg-[#070b14] px-5 py-12 text-slate-300">
      <article className="mx-auto max-w-2xl space-y-6">
        <h1 className="text-2xl font-extrabold text-white">Política de privacidade</h1>
        {sections.map(([title, text]) => (
          <section key={title} className="space-y-2">
            <h2 className="font-bold text-white">{title}</h2>
            <p className="text-sm leading-relaxed">{text}</p>
          </section>
        ))}
        <Link href={base || "/"} className="inline-block text-sm font-semibold text-white underline">
          Voltar aos imóveis
        </Link>
      </article>
    </main>
  );
}
