import { notFound } from "next/navigation";
import { PdvScreen } from "@/components/gestao/restaurants/PdvScreen";
import { serverProduct } from "@/lib/gestao/server-product";

export const metadata = { title: "PDV" };

export default async function Page() {
  if ((await serverProduct()).id !== "chefgrowth") notFound();
  return <PdvScreen />;
}
