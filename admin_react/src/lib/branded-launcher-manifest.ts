/** Gerado por scripts/generate-branded-launcher-assets.mjs — não editar manualmente. */
export type BrandedLauncherCtEntry = {
  alias: string;
  label: string;
};

export const BRANDED_LAUNCHER_MANIFEST = {
  defaultAlias: "LauncherDefault",
  unidades: {
    ctjhowntopteam: { alias: "LauncherCt_ctjhowntopteam", label: "JOHNTOPTEAM" },
  } as Record<string, BrandedLauncherCtEntry>,
};
