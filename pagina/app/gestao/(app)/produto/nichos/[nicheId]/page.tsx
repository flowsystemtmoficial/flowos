import { ProductNicheScreen } from "@/components/gestao/ProductMapScreens";

export const metadata = { title: "Nicho do produto" };

export default async function Page({ params }: { params: Promise<{ nicheId: string }> }) {
  const { nicheId } = await params;
  return <ProductNicheScreen id={nicheId} />;
}
