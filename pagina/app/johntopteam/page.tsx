import type { Metadata } from "next";
import JohntopteamClientPage, { type GradeRow, type Turma } from "./JohntopteamClientPage";
import { fitflowQuery } from "@/lib/fitflow-api";

const CT_SLUG = "ctjhowntopteam";
const DIAS_SEMANA = 6; // Seg..Sáb (índice 0..5), domingo fica de fora da grade

type CtCategory = {
  active?: boolean;
  days?: number[];
  startTime?: string;
  modalities?: string[];
  name?: string;
};

function modalityCode(category: CtCategory): Turma {
  const label = (category.modalities?.[0] ?? category.name ?? "").toLowerCase();
  if (label.includes("jiu")) return "JJ";
  if (label.includes("muay")) return "MT";
  return null;
}

async function getGrade(): Promise<GradeRow[] | undefined> {
  try {
    const ct = await fitflowQuery<{ id?: string; _id?: string } | null>(
      "unidades:getCtBySlug",
      { slug: CT_SLUG },
    );
    const ctId = ct?.id ?? ct?._id;
    if (!ctId) return undefined;

    const categories = await fitflowQuery<CtCategory[]>("categories:listActivePublic", {
      ctId,
    });

    const rows = new Map<string, Turma[]>();
    for (const cat of categories) {
      const code = modalityCode(cat);
      if (!code || !cat.active || !cat.startTime || !Array.isArray(cat.days)) continue;
      const hora = `${cat.startTime.slice(0, 2)}h`;
      const turmas = rows.get(hora) ?? new Array(DIAS_SEMANA).fill(null);
      for (const day of cat.days) {
        if (day >= 1 && day <= DIAS_SEMANA) turmas[day - 1] = code;
      }
      rows.set(hora, turmas);
    }

    if (rows.size === 0) return undefined;
    return [...rows.entries()]
      .sort(([a], [b]) => Number(a.replace("h", "")) - Number(b.replace("h", "")))
      .map(([hora, turmas]) => ({ hora, turmas }));
  } catch {
    return undefined;
  }
}

const title = "CT John Top Team — Jiu-Jitsu, Muay Thai e Boxe em Itapipoca";
const description =
  "Aulas de Jiu-Jitsu, Muay Thai e Boxe para todas as idades no CT John Top Team, em Itapipoca. Marque sua aula experimental pelo WhatsApp.";
const ogImage = "/images/johntopteam/og-image.jpg";

export const metadata: Metadata = {
  title,
  description,
  openGraph: {
    title,
    description,
    type: "website",
    images: [{ url: ogImage }],
  },
  twitter: {
    card: "summary_large_image",
    title,
    description,
    images: [ogImage],
  },
};

export default async function JohntopteamPage() {
  const grade = await getGrade();
  return <JohntopteamClientPage grade={grade} />;
}
