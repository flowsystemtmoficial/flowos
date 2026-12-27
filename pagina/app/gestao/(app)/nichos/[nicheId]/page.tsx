import { NicheScreen } from "@/components/gestao/NichesScreens";

export const metadata = { title: "Nicho" };

export default async function Page({ params }: { params: Promise<{ nicheId: string }> }) {
  const { nicheId } = await params;
  return <NicheScreen id={nicheId} />;
}
