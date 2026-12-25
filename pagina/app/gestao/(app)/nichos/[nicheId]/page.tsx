import { NicheScreen } from "@/components/imobgrowth/gestao/NichesScreens";

export const metadata = { title: "Nicho · ImobGrowth" };

export default async function Page({ params }: { params: Promise<{ nicheId: string }> }) {
  const { nicheId } = await params;
  return <NicheScreen id={nicheId} />;
}
