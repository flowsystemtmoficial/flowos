import { ClientsScreen } from "@/components/gestao/ClientsScreen";
import { RestaurantsScreen } from "@/components/gestao/restaurants/RestaurantsScreen";
import { serverProduct } from "@/lib/gestao/server-product";

export const metadata = { title: "Clientes" };

export default async function Page() {
  return (await serverProduct()).id === "chefgrowth" ? <RestaurantsScreen /> : <ClientsScreen />;
}
