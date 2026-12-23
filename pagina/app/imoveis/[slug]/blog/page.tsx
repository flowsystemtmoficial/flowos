import type { Metadata } from "next";
import { headers } from "next/headers";
import Link from "next/link";
import { notFound } from "next/navigation";
import { catalogBase, fetchImobPosts, fetchImobSite, requestOrigin } from "@/lib/imobgrowth";

export const dynamic = "force-dynamic";

type Params = { params: Promise<{ slug: string }> };

export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const { slug } = await params;
  const data = await fetchImobSite(slug);
  if (!data) return { title: "Blog", robots: { index: false } };
  const h = await headers();
  const url = `${requestOrigin(h)}${catalogBase(slug, h.get("x-imob-base"))}/blog`;
  const title = `Blog e lançamentos · ${data.tenant.name}`;
  const description = `Artigos e lançamentos de imóveis de ${data.tenant.name}${data.tenant.city ? ` em ${data.tenant.city}` : ""}.`;
  return {
    title,
    description,
    alternates: { canonical: url },
    openGraph: { type: "website", locale: "pt_BR", siteName: data.tenant.name, title, description, url },
  };
}

export default async function ImobBlogPage({ params }: Params) {
  const { slug } = await params;
  const data = await fetchImobSite(slug);
  if (!data) notFound();
  const posts = await fetchImobPosts(slug);
  const base = catalogBase(slug, (await headers()).get("x-imob-base"));
  return (
    <main className="min-h-screen bg-[#070b14] px-5 py-12 text-slate-200">
      <div className="mx-auto max-w-3xl space-y-5">
        <Link href={base || "/"} className="text-sm text-slate-400 underline">
          ‹ {data.tenant.name}
        </Link>
        <h1 className="text-3xl font-extrabold text-white">Blog e lançamentos</h1>
        {posts.length === 0 && <p className="text-sm text-slate-400">Nada publicado ainda.</p>}
        {posts.map((p) => (
          <Link key={p.slug} href={`${base}/blog/${p.slug}`} className="block overflow-hidden rounded-2xl border border-white/10 bg-[#0f1626]">
            {p.coverUrl && (
              // eslint-disable-next-line @next/next/no-img-element
              <img src={p.coverUrl} alt="" loading="lazy" className="h-48 w-full object-cover" />
            )}
            <div className="p-5">
              {p.kind === "launch" && <span className="text-xs font-bold uppercase text-emerald-400">Lançamento</span>}
              <h2 className="text-lg font-extrabold text-white">{p.title}</h2>
              {p.excerpt && <p className="mt-1 text-sm text-slate-400">{p.excerpt}</p>}
            </div>
          </Link>
        ))}
      </div>
    </main>
  );
}
