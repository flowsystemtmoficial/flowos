import type { Metadata } from "next";
import { ImobChatWidget } from "@/components/imobgrowth/landing/ImobChatWidget";
import { DemoForm } from "@/components/imobgrowth/landing/DemoForm";
import { BrandProvider } from "@/components/imobgrowth/landing/shared";
import { SiteErrorListener } from "@/components/imobgrowth/SiteErrorListener";
import { fetchImobBrandLogo } from "@/lib/imobgrowth";

export async function generateMetadata(): Promise<Metadata> {
  const logo = await fetchImobBrandLogo();
  return logo ? { icons: { icon: logo, apple: logo } } : {};
}

export default async function Layout({ children }: { children: React.ReactNode }) {
  const logo = await fetchImobBrandLogo();
  return (
    <BrandProvider logoUrl={logo}>
      <SiteErrorListener />
      {children}
      <ImobChatWidget />
      <DemoForm />
    </BrandProvider>
  );
}
