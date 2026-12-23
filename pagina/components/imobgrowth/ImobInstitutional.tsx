// Moldura e metadados das páginas fixas do site do corretor (Sobre, Equipe, Áreas atendidas).
import type { Metadata } from "next";
import { headers } from "next/headers";
import { notFound } from "next/navigation";
import type { CSSProperties, ReactNode } from "react";
import { ImobHeader, WhatsappFab } from "@/components/imobgrowth/ImobCatalog";
import { accentColor, catalogBase, fetchImobSite, requestOrigin } from "@/lib/imobgrowth";

export async function institutionalData(slug: string) {
  const data = await fetchImobSite(slug);
  if (!data) notFound();
  const base = catalogBase(slug, (await headers()).get("x-imob-base"));
  return { ...data, base };
}

export async function institutionalMetadata(slug: string, path: string, heading: string): Promise<Metadata> {
  const data = await fetchImobSite(slug);
  if (!data) return { title: heading, robots: { index: false } };
  const h = await headers();
  const url = `${requestOrigin(h)}${catalogBase(slug, h.get("x-imob-base"))}/${path}`;
  const { name, city } = data.tenant;
  const title = `${heading} · ${name}`;
  const description = `${heading} de ${name}${city ? `, imobiliária em ${city}` : ""}.`;
  return {
    title,
    description,
    alternates: { canonical: url },
    openGraph: { type: "website", locale: "pt_BR", siteName: name, title, description, url },
  };
}

export function InstitutionalShell({
  data,
  heading,
  children,
}: {
  data: Awaited<ReturnType<typeof institutionalData>>;
  heading: string;
  children: ReactNode;
}) {
  return (
    <div
      style={{ "--imob-accent": accentColor(data.tenant) } as CSSProperties}
      className="min-h-screen bg-[#070b14] font-[family-name:var(--font-manrope)] text-slate-100"
    >
      <ImobHeader tenant={data.tenant} base={data.base} />
      <main className="mx-auto max-w-3xl space-y-6 px-5 py-12">
        <h1 className="text-3xl font-extrabold">{heading}</h1>
        {children}
      </main>
      <WhatsappFab tenant={data.tenant} message="Olá! Vi seu site e gostaria de mais informações." />
    </div>
  );
}
