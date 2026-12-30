import { notFound } from "next/navigation";
import { FeaturesScreen } from "@/components/gestao/FeaturesScreen";
import { serverProduct } from "@/lib/gestao/server-product";

export const metadata = { title: "Funcionalidades do Painel" };

export default async function Page() {
  if ((await serverProduct()).id !== "chefgrowth") notFound();
  return <FeaturesScreen surface="Painel" />;
}
