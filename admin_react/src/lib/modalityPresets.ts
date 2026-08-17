import mmaImg from "@/assets/landing/mma.jpg";
import bjjImg from "@/assets/landing/bjj.jpg";
import muayImg from "@/assets/landing/muaythai.jpg";
import boxeImg from "@/assets/landing/boxe.jpg";

export interface ModalityPreset {
  id: string;
  displayName: string;
  description: string;
  image: string;
  aliases: string[];
}

export const MODALITY_PRESETS: ModalityPreset[] = [
  {
    id: "mma",
    displayName: "MMA",
    description:
      "Mistura completa de striking e grappling. Treinos profissionais para amadores e atletas.",
    image: mmaImg,
    aliases: ["mma", "mixed martial arts", "artes marciais mistas"],
  },
  {
    id: "jiu-jitsu",
    displayName: "Jiu-Jitsu",
    description: "Arte suave brasileira. Faixa branca à preta, com mestres certificados pela CBJJ.",
    image: bjjImg,
    aliases: ["jiu-jitsu", "jiu jitsu", "jiujitsu", "bjj", "brazilian jiu-jitsu", "jiu-jítsu"],
  },
  {
    id: "muay-thai",
    displayName: "Muay Thai",
    description: "Arte das oito armas. Técnica tailandesa autêntica, condicionamento e clinch.",
    image: muayImg,
    aliases: ["muay thai", "muaythai", "thai boxing", "boxe tailandes"],
  },
  {
    id: "boxe",
    displayName: "Boxe",
    description: "A nobre arte. Footwork, defesa e potência sob orientação de ex-competidores.",
    image: boxeImg,
    aliases: ["boxe", "boxing", "box"],
  },
  {
    id: "karate",
    displayName: "Karate",
    description:
      "Disciplina de striking com katas e kumite. Desenvolvimento de foco, postura e explosão.",
    image: "",
    aliases: ["karate", "karatê", "karate-do"],
  },
  {
    id: "wrestling",
    displayName: "Wrestling",
    description: "Luta olímpica e grappling de alto nível. Quedas, controle e domínio no chão.",
    image: "",
    aliases: ["wrestling", "luta olímpica", "luta livre", "grappling"],
  },
  {
    id: "kickboxing",
    displayName: "Kickboxing",
    description:
      "Combinação de socos e chutes com ritmo intenso. Excelente para condicionamento e defesa pessoal.",
    image: mmaImg,
    aliases: ["kickboxing", "kick boxing", "kick-boxing"],
  },
];

function normalizeModalityKey(name: string): string {
  return name
    .trim()
    .toLowerCase()
    .normalize("NFD")
    .replace(/\p{M}/gu, "")
    .replace(/[^a-z0-9]+/g, " ")
    .trim();
}

export function findModalityPreset(name: string): ModalityPreset | null {
  const key = normalizeModalityKey(name);
  if (!key) return null;

  for (const preset of MODALITY_PRESETS) {
    if (normalizeModalityKey(preset.displayName) === key) return preset;
    if (preset.aliases.some((alias) => normalizeModalityKey(alias) === key)) {
      return preset;
    }
  }

  return null;
}

export function resolveModalityDisplay(
  name: string,
  description?: string,
  image?: string,
): { description: string; image: string; preset: ModalityPreset | null } {
  const preset = findModalityPreset(name);
  const desc = description?.trim();
  const img = image?.trim();

  return {
    description: desc || preset?.description || "",
    image: img || preset?.image || "",
    preset: preset ?? null,
  };
}

export function isUsingDefaultDescription(name: string, description: string): boolean {
  const preset = findModalityPreset(name);
  if (!preset) return false;
  return description.trim() === preset.description.trim();
}

export function isUsingDefaultImage(name: string, image?: string): boolean {
  const preset = findModalityPreset(name);
  if (!preset || !preset.image) return false;
  return (image || "").trim() === preset.image;
}

export function getDefaultDescription(name: string): string | null {
  return findModalityPreset(name)?.description ?? null;
}

export function getDefaultImage(name: string): string | null {
  const preset = findModalityPreset(name);
  if (!preset?.image) return null;
  return preset.image;
}

/** URLs servidas pelo app (Vite) ou http(s) — não são storageId do Convex */
export function isBundledOrPublicImageSrc(src?: string): boolean {
  if (!src?.trim()) return false;
  return src.startsWith("http") || src.startsWith("data:") || src.startsWith("/");
}
