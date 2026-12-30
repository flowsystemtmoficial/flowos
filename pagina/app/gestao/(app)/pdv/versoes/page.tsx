import { notFound } from "next/navigation";
import { PdvVersionsScreen } from "@/components/gestao/versions/PdvVersionsScreen";
import { serverProduct } from "@/lib/gestao/server-product";

export const metadata = { title: "Versões do PDV" };

export default async function Page() {
  if ((await serverProduct()).id !== "chefgrowth") notFound();
  return <PdvVersionsScreen />;
}
