import type { Metadata } from "next";
import { headers } from "next/headers";
import Link from "next/link";
import { notFound } from "next/navigation";
import type { CSSProperties } from "react";
import { LaunchLeadForm } from "@/components/imobgrowth/ImobExtras";
import { JsonLd, PostBody } from "@/components/imobgrowth/ImobSeo";
import { accentColor, catalogBase, fetchImobPost, fetchImobSite, requestOrigin } from "@/lib/imobgrowth";

export const dynamic = "force-dynamic";

type Params = { params: Promise<{ slug: string; post: string }> };

export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const { slug, post } = await params;
  const [site, data] = await Promise.all([fetchImobSite(slug), fetchImobPost(slug, post)]);
  if (!site || !data) return { title: "Artigo", robots: { index: false } };
  const title = `${data.title} · ${site.tenant.name}`;
  const description = data.excerpt || data.body.replace(/\s+/g, " ").slice(0, 160);
  const h = await headers();
  const url = `${requestOrigin(h)}${catalogBase(slug, h.get("x-imob-base"))}/blog/${data.slug}`;
  return {
    title,
    description,
    alternates: { canonical: url },
    openGraph: { type: "article", locale: "pt_BR", title, description, url, images: data.coverUrl ? [data.coverUrl] : undefined },
  };
}

export default async function ImobPostPage({ params }: Params) {
  const { slug, post } = await params;
  const [site, data] = await Promise.all([fetchImobSite(slug), fetchImobPost(slug, post)]);
  if (!site || !data) notFound();
  const h = await headers();
  const base = catalogBase(slug, h.get("x-imob-base"));
  return (
    <main style={{ "--imob-accent": accentColor(site.tenant) } as CSSProperties} className="min-h-screen bg-[#070b14] px-5 py-12 text-slate-200">
      <JsonLd
        data={{
          "@context": "https://schema.org",
          "@type": "BlogPosting",
          headline: data.title,
          url: `${requestOrigin(h)}${base}/blog/${data.slug}`,
          image: data.coverUrl || undefined,
          datePublished: data.publishedAt || undefined,
          dateModified: data.updatedAt || undefined,
          author: { "@type": "Organization", name: site.tenant.name },
        }}
      />
      <article className="mx-auto max-w-2xl space-y-6">
        <Link href={`${base}/blog`} className="text-sm text-slate-400 underline">
          ‹ Blog e lançamentos
        </Link>
        <h1 className="text-3xl font-extrabold text-white">{data.title}</h1>
        {data.coverUrl && (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={data.coverUrl} alt="" className="w-full rounded-2xl object-cover" />
        )}
        <PostBody body={data.body} />
        {data.kind === "launch" && <LaunchLeadForm tenant={site.tenant} title={data.title} base={base} />}
      </article>
    </main>
  );
}
