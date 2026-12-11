export function getTimeGreeting(date = new Date()): string {
  const hour = date.getHours();
  if (hour < 12) return "Bom dia";
  if (hour < 18) return "Boa tarde";
  return "Boa noite";
}

/** Exibição amigável de nomes de CT sem espaços (slug, camelCase, etc.). */
export function formatCtDisplayName(name: string): string {
  const trimmed = name.trim();
  if (!trimmed) return trimmed;
  if (trimmed.includes(" ")) return trimmed;

  const fromSeparators = trimmed
    .replace(/[-_]+/g, " ")
    .split(/\s+/)
    .filter(Boolean)
    .map((w) => w.charAt(0).toUpperCase() + w.slice(1).toLowerCase())
    .join(" ");
  if (fromSeparators !== trimmed) return fromSeparators;

  const fromCamel = trimmed
    .replace(/([a-z])([A-Z])/g, "$1 $2")
    .replace(/([A-Z]+)([A-Z][a-z])/g, "$1 $2");
  if (fromCamel.includes(" ")) {
    return fromCamel
      .split(/\s+/)
      .map((w) => w.charAt(0).toUpperCase() + w.slice(1).toLowerCase())
      .join(" ");
  }

  return trimmed.charAt(0).toUpperCase() + trimmed.slice(1);
}

export function formatAgencyCtSubtitle(agencyName: string): string {
  return formatCtDisplayName(agencyName);
}
