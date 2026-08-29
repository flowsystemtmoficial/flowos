export function getModalityCoverUrl(modalities?: string[] | null): string | null {
  if (!modalities?.length) return null;

  for (const mod of modalities) {
    const normalized = mod.toLowerCase().trim();
    if (normalized.includes("jiu-jitsu") || normalized.includes("jiujitsu")) {
      return "/images/fitflow/modalities/jiujitsu.jpeg";
    }
    if (normalized.includes("muay thai") || normalized.includes("muaythai")) {
      return "/images/fitflow/modalities/muaythai.jpeg";
    }
    if (normalized.includes("boxe") || normalized.includes("boxing")) {
      return "/images/fitflow/modalities/boxe.jpeg";
    }
    if (normalized.includes("mma")) {
      return "/images/fitflow/modalities/mma.jpeg";
    }
    if (normalized.includes("kickboxing") || normalized.includes("kick boxing")) {
      return "/images/fitflow/modalities/kickboxing.jpeg";
    }
  }

  return null;
}
