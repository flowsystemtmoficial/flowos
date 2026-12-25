export function GET() {
  return Response.json(
    {
      name: "ImobGrowth Gestão",
      short_name: "ImobGrowth",
      start_url: "/gestao",
      scope: "/gestao",
      display: "standalone",
      background_color: "#0b0d12",
      theme_color: "#0EA5E9",
      icons: [{ src: "/gestao/icon.svg", sizes: "any", type: "image/svg+xml", purpose: "any" }],
    },
    { headers: { "Content-Type": "application/manifest+json" } },
  );
}
