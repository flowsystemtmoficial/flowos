import { notFound } from "next/navigation";
import type { Metadata } from "next";
import { restaurantesMock, categoriasMock } from "./data";
import MenuClient from "./MenuClient";

// ─── Metadata dinâmica ────────────────────────────────────────────────────────

export async function generateMetadata({
  params,
}: {
  params: Promise<{ slug: string }>;
}): Promise<Metadata> {
  const { slug } = await params;
  const restaurante = restaurantesMock[slug];

  if (!restaurante) {
    return {
      title: "Cardápio não encontrado",
    };
  }

  return {
    title: `${restaurante.nome} — Cardápio Digital`,
    description: `Confira o cardápio de ${restaurante.nome}. ${restaurante.descricao}.`,
    viewport: "width=device-width, initial-scale=1, viewport-fit=cover",
    themeColor: "#0B0C10",
    appleWebApp: {
      capable: true,
      statusBarStyle: "black-translucent",
      title: restaurante.nome,
    },
    openGraph: {
      title: `${restaurante.nome} — Cardápio Digital`,
      description: restaurante.descricao,
      type: "website",
    },
  };
}

// ─── Page (Server Component) ──────────────────────────────────────────────────

export default async function MenuPage({
  params,
  searchParams,
}: {
  params: Promise<{ slug: string }>;
  searchParams: Promise<{ mesa?: string }>;
}) {
  const { slug } = await params;
  const { mesa } = await searchParams;

  // Busca dados do restaurante (mock — aqui virá a query Convex futuramente)
  const restauranteBase = restaurantesMock[slug];

  if (!restauranteBase) {
    notFound();
  }

  // Sobrescreve mesa via query param (ex: /menu/brasa-viva?mesa=12)
  const restaurante = {
    ...restauranteBase,
    mesa: mesa ? parseInt(mesa, 10) : restauranteBase.mesa,
  };

  return (
    <MenuClient
      restaurante={restaurante}
      categorias={categoriasMock}
    />
  );
}

// Permite slugs estáticos conhecidos no build
export function generateStaticParams() {
  return Object.keys(restaurantesMock).map((slug) => ({ slug }));
}
