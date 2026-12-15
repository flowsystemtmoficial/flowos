import { SiteErrorListener } from "@/components/imobgrowth/SiteErrorListener";

export default function Layout({ children }: { children: React.ReactNode }) {
  return (
    <>
      <SiteErrorListener />
      {children}
    </>
  );
}
