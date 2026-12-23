import { InstitutionalShell, institutionalData, institutionalMetadata } from "@/components/imobgrowth/ImobInstitutional";

export const dynamic = "force-dynamic";

type Params = { params: Promise<{ slug: string }> };

export async function generateMetadata({ params }: Params) {
  return institutionalMetadata((await params).slug, "areas", "Áreas atendidas");
}

export default async function ImobAreasPage({ params }: Params) {
  const data = await institutionalData((await params).slug);
  // Bairros agrupados por cidade, a partir dos imóveis publicados e disponíveis.
  const cities = new Map<string, Map<string, number>>();
  for (const p of data.properties) {
    if (p.status !== "available" || !p.neighborhood) continue;
    const city = p.city || data.tenant.city || "Região";
    const list = cities.get(city) ?? new Map<string, number>();
    list.set(p.neighborhood, (list.get(p.neighborhood) ?? 0) + 1);
    cities.set(city, list);
  }
  const root = data.base || "/";
  return (
    <InstitutionalShell data={data} heading="Áreas atendidas">
      {cities.size === 0 && (
        <p className="text-slate-400">Atendemos {data.tenant.city || "a região"}. Fale com a gente pelo WhatsApp.</p>
      )}
      {[...cities].map(([city, list]) => (
        <section key={city} className="space-y-3">
          <h2 className="text-xl font-extrabold">{city}</h2>
          <ul className="grid gap-3 sm:grid-cols-2">
            {[...list]
              .sort((a, b) => b[1] - a[1])
              .map(([name, n]) => (
                <li key={name}>
                  <a
                    href={`${root}?busca=${encodeURIComponent(name)}#imoveis`}
                    className="flex justify-between rounded-2xl border border-white/10 bg-[#0f1626] p-4 hover:border-white/40"
                  >
                    <span className="font-semibold">{name}</span>
                    <span className="text-sm text-slate-400">
                      {n} {n === 1 ? "imóvel" : "imóveis"}
                    </span>
                  </a>
                </li>
              ))}
          </ul>
        </section>
      ))}
    </InstitutionalShell>
  );
}
