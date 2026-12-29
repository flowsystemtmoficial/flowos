import { PainScreen } from "@/components/gestao/PainsPersonasScreens";

export const metadata = { title: "Dores do nicho" };

export default async function Page({ params }: { params: Promise<{ nicheId: string }> }) {
  const { nicheId } = await params;
  return <PainScreen id={nicheId} />;
}
