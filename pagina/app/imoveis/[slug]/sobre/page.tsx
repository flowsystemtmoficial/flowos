import { InstitutionalShell, institutionalData, institutionalMetadata } from "@/components/imobgrowth/ImobInstitutional";

export const dynamic = "force-dynamic";

type Params = { params: Promise<{ slug: string }> };

export async function generateMetadata({ params }: Params) {
  return institutionalMetadata((await params).slug, "sobre", "Sobre");
}

export default async function ImobAboutPage({ params }: Params) {
  const data = await institutionalData((await params).slug);
  const t = data.tenant;
  return (
    <InstitutionalShell data={data} heading={`Sobre ${t.name}`}>
      <p className="whitespace-pre-line leading-relaxed text-slate-200">
        {t.about || `${t.name} atende quem quer comprar, alugar ou anunciar imóveis${t.city ? ` em ${t.city}` : ""}.`}
      </p>
      <ul className="space-y-1 text-sm text-slate-400">
        {t.ownerName && <li>Responsável: {t.ownerName}</li>}
        {t.creci && (
          <li>
            CRECI {t.creci}
            {t.creciState ? `/${t.creciState}` : ""}
          </li>
        )}
        {t.city && <li>Cidade: {t.city}</li>}
      </ul>
    </InstitutionalShell>
  );
}
