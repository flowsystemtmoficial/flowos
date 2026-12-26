import { ImageResponse } from "next/og";
import { okImage } from "@/lib/imob-og";
import { THEME_BACKGROUND } from "./theme";

const SIZES = [192, 512];

/** Ícone PNG do app instalado: logo na área segura do "maskable", ou a inicial sobre a cor da marca. */
export function pwaIcon(sizeParam: string, { logo, name, primary }: { logo?: string | null; name: string; primary: string }) {
  const size = Number(sizeParam);
  if (!SIZES.includes(size)) return new Response("Not found", { status: 404 });
  const src = okImage(logo) ? logo! : null;
  return new ImageResponse(
    (
      <div
        style={{
          width: "100%",
          height: "100%",
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
          background: src ? THEME_BACKGROUND.dark : primary,
          color: "#fff",
          fontSize: size * 0.5,
          fontWeight: 800,
        }}
      >
        {src ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={src} width={size * 0.8} height={size * 0.8} style={{ objectFit: "contain" }} alt="" />
        ) : (
          name.charAt(0).toUpperCase()
        )}
      </div>
    ),
    // O padrão do ImageResponse guarda por 1 ano; a logo pode mudar na tela Marca.
    { width: size, height: size, headers: { "cache-control": "public, max-age=300" } },
  );
}

/** Entradas `icons` do manifest para as rotas acima. */
export const pwaManifestIcons = (base: string, logo?: string | null) => {
  // Logo nova muda o endereço, e o navegador atualiza o ícone instalado.
  const version = logo ? `?v=${encodeURIComponent(logo.split("/").pop()!)}` : "";
  return SIZES.flatMap((size) =>
    ["any", "maskable"].map((purpose) => ({ src: `${base}/pwa-icon/${size}${version}`, sizes: `${size}x${size}`, type: "image/png", purpose })),
  );
};
