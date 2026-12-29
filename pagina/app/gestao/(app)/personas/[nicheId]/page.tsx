import { PersonaScreen } from "@/components/gestao/personas/PersonaRoom";

export const metadata = { title: "Personas do nicho" };

export default async function Page({ params }: { params: Promise<{ nicheId: string }> }) {
  const { nicheId } = await params;
  return <PersonaScreen nicheId={nicheId} />;
}
