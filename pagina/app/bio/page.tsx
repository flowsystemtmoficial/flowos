import Link from "next/link";
import { ArrowLeft, ArrowRight, Sparkles } from "lucide-react";

const API_URL =
  process.env.FLOWOS_API_URL ||
  process.env.NEXT_PUBLIC_FLOWOS_API_URL ||
  "https://api.fgaos.com.br";

export const dynamic = "force-dynamic";

interface PublicSiteSummary {
  id: string;
  slug: string;
  title: string;
  subtitle?: string | null;
  bio?: string | null;
  avatar_url?: string | null;
  template?: string;
  accent?: string;
}

export default async function BioSitesDirectoryPage() {
  let sites: PublicSiteSummary[] = [];
  try {
    const res = await fetch(`${API_URL}/api/bioflow/public/sites`, { cache: "no-store" });
    if (res.ok) {
      const json = await res.json();
      sites = Array.isArray(json.sites) ? json.sites : [];
    }
  } catch {
    sites = [];
  }

  return (
    <div className="min-h-screen bg-[#06070a] text-white font-sans antialiased relative overflow-hidden py-16 px-6 md:px-12 lg:px-24">
      <div className="absolute top-[-10%] left-[-10%] w-[45%] h-[45%] rounded-full bg-violet-900/15 blur-[120px] pointer-events-none" />
      <div className="absolute bottom-[-10%] right-[-10%] w-[45%] h-[45%] rounded-full bg-amber-900/10 blur-[120px] pointer-events-none" />

      <div className="max-w-6xl mx-auto relative z-10">
        <div className="mb-8">
          <Link
            href="/"
            className="inline-flex items-center gap-2 rounded-full border border-white/10 bg-white/5 px-4 py-2 text-xs font-semibold text-zinc-300 hover:bg-white/10 transition"
          >
            <ArrowLeft className="w-3.5 h-3.5" />
            <span>Voltar para Demonstrações</span>
          </Link>
        </div>

        <header className="text-center max-w-2xl mx-auto mb-14 space-y-3">
          <div className="inline-flex items-center gap-2 px-3 py-1.5 rounded-full bg-white/5 border border-white/10">
            <Sparkles className="w-4 h-4 text-amber-400" />
            <span className="text-[10px] font-black uppercase tracking-wider text-slate-300">
              BioFlow · BioSites Ativos
            </span>
          </div>
          <h1 className="text-3xl md:text-5xl font-black tracking-tight bg-gradient-to-b from-white to-slate-400 bg-clip-text text-transparent">
            BioSites Publicados
          </h1>
          <p className="text-sm md:text-base text-slate-400">
            Acesse diretamente qualquer BioSite ativo criado no BioFlow.
          </p>
        </header>

        {sites.length === 0 ? (
          <div className="rounded-3xl border border-white/10 bg-white/[0.02] p-12 text-center text-slate-400">
            Nenhum BioSite ativo encontrado no momento.
          </div>
        ) : (
          <main className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
            {sites.map((site) => {
              const accent = site.accent || "#8B5CF6";
              const initials = site.title
                .split(/\s+/)
                .slice(0, 2)
                .map((p) => p[0]?.toUpperCase() || "")
                .join("");
              return (
                <Link
                  key={site.id}
                  href={`/bio/${site.slug}`}
                  className="group flex flex-col justify-between p-6 rounded-3xl bg-white/[0.02] border border-white/10 hover:bg-white/[0.05] hover:border-white/20 transition-all duration-300 hover:-translate-y-1"
                >
                  <div className="space-y-4">
                    <div className="flex items-center gap-4">
                      {site.avatar_url ? (
                        // eslint-disable-next-line @next/next/no-img-element
                        <img
                          src={site.avatar_url}
                          alt={site.title}
                          className="h-14 w-14 rounded-2xl object-cover border"
                          style={{ borderColor: `${accent}88` }}
                        />
                      ) : (
                        <div
                          className="h-14 w-14 rounded-2xl flex items-center justify-center text-lg font-black border"
                          style={{
                            borderColor: `${accent}88`,
                            backgroundColor: `${accent}22`,
                          }}
                        >
                          {initials || "BF"}
                        </div>
                      )}
                      <div className="min-w-0">
                        <h2 className="text-lg font-extrabold text-white truncate">{site.title}</h2>
                        {site.subtitle && (
                          <p className="text-xs text-amber-300/90 truncate">{site.subtitle}</p>
                        )}
                      </div>
                    </div>
                    {site.bio && (
                      <p className="text-sm text-slate-400 line-clamp-2 leading-relaxed">{site.bio}</p>
                    )}
                  </div>
                  <div className="mt-6 pt-4 border-t border-white/10 flex items-center justify-between text-xs font-bold uppercase tracking-wider text-slate-300 group-hover:text-white">
                    <span>/bio/{site.slug}</span>
                    <ArrowRight className="w-4 h-4 transition-transform group-hover:translate-x-1" />
                  </div>
                </Link>
              );
            })}
          </main>
        )}
      </div>
    </div>
  );
}
