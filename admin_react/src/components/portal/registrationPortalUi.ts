/** Estilos compartilhados com diária/mensalidade no autoatendimento. */
export function portalRegistrationInputClass(extra?: string): string {
  return [
    "h-12 bg-background/30 border-white/10 rounded-xl font-medium",
    "focus-visible:ring-2 focus-visible:ring-offset-0 focus-visible:ring-offset-background",
    extra,
  ]
    .filter(Boolean)
    .join(" ");
}

export function portalRegistrationPrimaryButtonStyle(primaryColor: string) {
  return {
    backgroundColor: primaryColor,
    boxShadow: `0 12px 40px ${primaryColor}40`,
  } as const;
}

export function portalRegistrationSelectedTileStyle(primaryColor: string, isSelected: boolean) {
  if (!isSelected) return undefined;
  return {
    borderColor: primaryColor,
    backgroundColor: `${primaryColor}18`,
    boxShadow: `0 8px 24px ${primaryColor}22`,
  } as const;
}

export function portalRegistrationIconStyle(primaryColor: string) {
  return { color: primaryColor, opacity: 0.55 } as const;
}

/** Converte #rrggbb em rgba para fundos suaves */
export function portalRegistrationTint(primaryColor: string, alpha: number): string {
  const hex = primaryColor.replace("#", "");
  if (hex.length !== 6) return `color-mix(in srgb, ${primaryColor} ${alpha * 100}%, transparent)`;
  const r = parseInt(hex.slice(0, 2), 16);
  const g = parseInt(hex.slice(2, 4), 16);
  const b = parseInt(hex.slice(4, 6), 16);
  return `rgba(${r}, ${g}, ${b}, ${alpha})`;
}
