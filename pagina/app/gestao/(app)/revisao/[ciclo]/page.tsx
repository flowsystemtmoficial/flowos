import { notFound } from "next/navigation";
import { ReviewScreen } from "@/components/gestao/review/ReviewScreen";
import type { Ciclo } from "@/lib/gestao/ciclos";

export const metadata = { title: "Revisão de Ciclos" };

const CICLOS: string[] = ["ano", "trimestre", "mes", "semana"];

export default async function Page({ params }: { params: Promise<{ ciclo: string }> }) {
  const { ciclo } = await params;
  if (!CICLOS.includes(ciclo)) notFound();
  return <ReviewScreen key={ciclo} ciclo={ciclo as Ciclo} />;
}
