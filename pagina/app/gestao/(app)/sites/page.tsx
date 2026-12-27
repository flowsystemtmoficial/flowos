import { RestaurantSitesScreen } from "@/components/gestao/restaurants/RestaurantSitesScreen";
import { SitesScreen } from "@/components/gestao/SitesScreen";
import { serverProduct } from "@/lib/gestao/server-product";

export const metadata = { title: "Sites" };

export default async function Page() {
  return (await serverProduct()).id === "chefgrowth" ? <RestaurantSitesScreen /> : <SitesScreen />;
}
