import { ClientsScreen } from "@/components/gestao/ClientsScreen";
import { RestaurantsScreen } from "@/components/gestao/restaurants/RestaurantsScreen";
import { AcademiesScreen } from "@/components/gestao/academies/AcademiesScreen";
import { serverProduct } from "@/lib/gestao/server-product";

export const metadata = { title: "Clientes" };

export default async function Page() {
  const { id } = await serverProduct();
  if (id === "fightgrowth") return <AcademiesScreen />;
  return id === "chefgrowth" ? <RestaurantsScreen /> : <ClientsScreen />;
}
