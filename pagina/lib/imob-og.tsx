import { ImageResponse } from "next/og";
import { accentColor, fetchImobProperty, fetchImobSite, priceLabel, PURPOSE_LABEL, TYPE_LABEL } from "@/lib/imobgrowth";

// satori (next/og) não lê WebP/AVIF/SVG: nesses casos cai no fallback sem imagem.
export const okImage = (url?: string | null) => !!url && !/\.(webp|avif|svg)(\?|$)/i.test(url);

/** Ícone da aba / tela inicial: logo do corretor (ou inicial sobre a cor de destaque). */
export async function imobIcon(slug: string, size: number) {
  const data = await fetchImobSite(slug);
  const tenant = data?.tenant;
  const accent = tenant ? accentColor(tenant) : "#0EA5E9";
  const logo = okImage(tenant?.logoUrl) ? tenant!.logoUrl! : null;
  return new ImageResponse(
    (
      <div
        style={{
          width: "100%",
          height: "100%",
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
          background: logo ? "#0b1020" : accent,
          color: "#fff",
          fontSize: size * 0.6,
          fontWeight: 800,
          borderRadius: size * 0.22,
          overflow: "hidden",
        }}
      >
        {logo ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={logo} width={size} height={size} style={{ objectFit: "cover" }} alt="" />
        ) : (
          (tenant?.name || "I").charAt(0).toUpperCase()
        )}
      </div>
    ),
    { width: size, height: size },
  );
}

/** Cartão 1200x630 para WhatsApp/Instagram/Facebook: foto, nome, preço e selo do corretor. */
export async function imobOgCard(slug: string, propertySlug?: string) {
  const site = propertySlug ? null : await fetchImobSite(slug);
  const prop = propertySlug ? await fetchImobProperty(slug, propertySlug) : null;
  const tenant = prop?.tenant || site?.tenant;
  const accent = tenant ? accentColor(tenant) : "#0EA5E9";
  const property = prop?.property;
  const pool = property ? property.photoUrls : (site?.properties || []).filter((p) => p.featured).flatMap((p) => p.photoUrls);
  const photo = [...pool, ...(site?.properties.flatMap((p) => p.photoUrls) || [])].find(okImage) || null;
  const logo = okImage(tenant?.logoUrl) ? tenant!.logoUrl! : null;

  const kicker = property
    ? `${PURPOSE_LABEL[property.purpose] || ""} · ${TYPE_LABEL[property.propertyType] || property.propertyType}`
    : "Catálogo de imóveis";
  const title = property ? property.title : tenant?.name || "Imóveis";
  const sub = property
    ? [property.neighborhood, property.city].filter(Boolean).join(", ")
    : [tenant?.city, site ? `${site.properties.length} imóveis` : ""].filter(Boolean).join(" · ");
  const price = property ? priceLabel(property) : "";

  return new ImageResponse(
    (
      <div style={{ width: "100%", height: "100%", display: "flex", position: "relative", background: "#070b14", color: "#fff" }}>
        {photo && (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={photo} width={1200} height={630} style={{ position: "absolute", inset: 0, objectFit: "cover", opacity: 0.55 }} alt="" />
        )}
        <div style={{ position: "absolute", inset: 0, display: "flex", background: "rgba(7,11,20,0.45)" }} />
        <div
          style={{
            position: "absolute",
            left: 0,
            right: 0,
            bottom: 0,
            height: 460,
            display: "flex",
            background: "linear-gradient(to bottom, rgba(7,11,20,0), rgba(7,11,20,0.96))",
          }}
        />
        <div style={{ position: "relative", display: "flex", flexDirection: "column", justifyContent: "space-between", padding: 64, width: "100%" }}>
          <div style={{ display: "flex", alignItems: "center", gap: 18 }}>
            {logo && (
              // eslint-disable-next-line @next/next/no-img-element
              <img src={logo} width={72} height={72} style={{ borderRadius: 36, objectFit: "cover" }} alt="" />
            )}
            <div style={{ display: "flex", flexDirection: "column" }}>
              <span style={{ fontSize: 30, fontWeight: 700 }}>{tenant?.name}</span>
              {tenant?.creci && (
                <span style={{ fontSize: 20, opacity: 0.7 }}>
                  CRECI {tenant.creci}
                  {tenant.creciState ? `/${tenant.creciState}` : ""}
                </span>
              )}
            </div>
          </div>
          <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
            <span style={{ fontSize: 26, fontWeight: 700, color: accent, textTransform: "uppercase", letterSpacing: 4 }}>{kicker}</span>
            <span style={{ fontSize: property ? 62 : 84, fontWeight: 800, lineHeight: 1.05, maxWidth: 1000 }}>
              {title.length > 70 ? `${title.slice(0, 67)}…` : title}
            </span>
            <div style={{ display: "flex", alignItems: "center", gap: 28, marginTop: 6 }}>
              {price && (
                <span style={{ fontSize: 52, fontWeight: 800, background: accent, color: "#0b1020", padding: "6px 26px", borderRadius: 18 }}>
                  {price}
                </span>
              )}
              {sub && <span style={{ fontSize: 30, opacity: 0.85 }}>{sub}</span>}
            </div>
          </div>
        </div>
      </div>
    ),
    { width: 1200, height: 630 },
  );
}
