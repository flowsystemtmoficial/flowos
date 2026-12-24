import type { Metadata, Viewport } from "next";
import { notFound } from "next/navigation";
import { ImobBlogPost } from "@/components/imobgrowth/landing/ImobPages";
import { IMOB_SITE_URL } from "@/components/imobgrowth/landing/config";
import { findPost, POSTS } from "@/components/imobgrowth/landing/posts";

type Params = { params: Promise<{ slug: string }> };

export function generateStaticParams() {
  return POSTS.map((p) => ({ slug: p.slug }));
}

export async function generateMetadata({ params }: Params): Promise<Metadata> {
  const post = findPost((await params).slug);
  if (!post) return {};
  const url = `/blog/${post.slug}`;
  return {
    metadataBase: new URL(IMOB_SITE_URL),
    title: `${post.title} · ImobGrowth`,
    description: post.description,
    alternates: { canonical: url },
    openGraph: { type: "article", locale: "pt_BR", siteName: "ImobGrowth", title: post.title, description: post.description, url },
  };
}

export const viewport: Viewport = { themeColor: "#070A14" };

export default async function Page({ params }: Params) {
  const post = findPost((await params).slug);
  if (!post) notFound();
  return <ImobBlogPost post={post} />;
}
