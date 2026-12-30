import { SupportTabs } from "@/components/gestao/SupportTabs";

export default function Layout({ children }: { children: React.ReactNode }) {
  return (
    <>
      <SupportTabs />
      {children}
    </>
  );
}
