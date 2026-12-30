import { notFound } from "next/navigation";
import { AppVersionsScreen } from "@/components/gestao/versions/AppVersionsScreen";
import { serverProduct } from "@/lib/gestao/server-product";

export const metadata = { title: "Versões do App" };

export default async function Page() {
  if ((await serverProduct()).id !== "chefgrowth") notFound();
  return <AppVersionsScreen />;
}
