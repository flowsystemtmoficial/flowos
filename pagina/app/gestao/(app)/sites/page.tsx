import { RestaurantSitesScreen } from "@/components/gestao/restaurants/RestaurantSitesScreen";
import { SitesScreen } from "@/components/gestao/SitesScreen";
import { AcademySitesScreen } from "@/components/gestao/academies/AcademySitesScreen";
import { serverProduct } from "@/lib/gestao/server-product";

export const metadata = { title: "Sites" };

export default async function Page() {
  const { id } = await serverProduct();
  if (id === "fightgrowth") return <AcademySitesScreen />;
  return id === "chefgrowth" ? <RestaurantSitesScreen /> : <SitesScreen />;
}
