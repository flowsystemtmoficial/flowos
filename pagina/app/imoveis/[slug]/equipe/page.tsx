import { notFound } from "next/navigation";
import { InstitutionalShell, institutionalData, institutionalMetadata } from "@/components/imobgrowth/ImobInstitutional";
import { fetchImobTeam } from "@/lib/imobgrowth";

export const dynamic = "force-dynamic";

type Params = { params: Promise<{ slug: string }> };

export async function generateMetadata({ params }: Params) {
  return institutionalMetadata((await params).slug, "equipe", "Equipe");
}

export default async function ImobTeamPage({ params }: Params) {
  const { slug } = await params;
  const data = await institutionalData(slug);
  if (!data.tenant.teamOnSite) notFound();
  const team = await fetchImobTeam(slug);
  const names = team.length ? team.map((m) => m.name) : [data.tenant.ownerName || data.tenant.name];
  return (
    <InstitutionalShell data={data} heading="Nossa equipe">
      <ul className="grid gap-3 sm:grid-cols-2">
        {names.map((name, i) => (
          <li key={`${name}-${i}`} className="flex items-center gap-3 rounded-2xl border border-white/10 bg-[#0f1626] p-4">
            <span
              className="flex h-11 w-11 items-center justify-center rounded-full font-bold text-white"
              style={{ background: "var(--imob-accent)" }}
            >
              {name.charAt(0).toUpperCase()}
            </span>
            <span className="font-semibold">{name}</span>
          </li>
        ))}
      </ul>
    </InstitutionalShell>
  );
}
