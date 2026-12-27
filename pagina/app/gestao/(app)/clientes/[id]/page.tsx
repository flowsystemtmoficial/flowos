import { ClientDetailScreen } from "@/components/gestao/ClientDetailScreen";
import { RestaurantScreen } from "@/components/gestao/restaurants/RestaurantScreen";
import { serverProduct } from "@/lib/gestao/server-product";

export default async function Page({ params }: { params: Promise<{ id: string }> }) {
  const [{ id }, product] = await Promise.all([params, serverProduct()]);
  return product.id === "chefgrowth" ? <RestaurantScreen slug={id} /> : <ClientDetailScreen id={id} />;
}
