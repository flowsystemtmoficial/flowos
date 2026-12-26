import type { Brand } from "./brand";

/** Texto legível sobre a cor da marca. */
function onColor(hex: string) {
  const [r, g, b] = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b > 0.55 ? "#0B0F17" : "#FFFFFF";
}

/** Fundo do app; também pinta a barra de título do app instalado. */
export const THEME_BACKGROUND = { dark: "#0b0d12", light: "#f6f7f9" };

const DARK = `--background:${THEME_BACKGROUND.dark};--foreground:#eef1f6;--card:#14171f;--card-foreground:#eef1f6;--popover:#14171f;--popover-foreground:#eef1f6;--muted:#1d212b;--muted-foreground:#9aa3b2;--accent:#232834;--accent-foreground:#eef1f6;--secondary:#1d212b;--secondary-foreground:#eef1f6;--border:#272c38;--input:#272c38;color-scheme:dark;`;
const LIGHT = `--background:${THEME_BACKGROUND.light};--foreground:#111827;--card:#ffffff;--card-foreground:#111827;--popover:#ffffff;--popover-foreground:#111827;--muted:#eef0f4;--muted-foreground:#5b6473;--accent:#e9ecf2;--accent-foreground:#111827;--secondary:#eef0f4;--secondary-foreground:#111827;--border:#e1e4ea;--input:#e1e4ea;color-scheme:light;`;

/** Variáveis no :root para valerem também nos diálogos (renderizados fora da árvore). Cores já validadas em brand.ts. */
export function themeCss(b: Brand) {
  return [
    `:root{--primary:${b.primary};--primary-foreground:${onColor(b.primary)};--ring:${b.primary};--destructive:#ef4444;--destructive-foreground:#fff;${b.themeMode === "light" ? LIGHT : DARK}}`,
    `:root[data-imob-theme="dark"]{${DARK}}`,
    `:root[data-imob-theme="light"]{${LIGHT}}`,
    "body{background:var(--background);color:var(--foreground)}",
  ].join("");
}
