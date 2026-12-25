// Fica sob /gestao para passar pelo mesmo encaminhamento do painel no domínio imobgrowthos.com.br.
const ICON = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><rect width="512" height="512" rx="112" fill="#0EA5E9"/><path d="M96 352l112-112 72 72 136-136M304 176h112v112" fill="none" stroke="#fff" stroke-width="44" stroke-linecap="round" stroke-linejoin="round"/></svg>`;

export function GET() {
  return new Response(ICON, { headers: { "Content-Type": "image/svg+xml", "Cache-Control": "public, max-age=86400" } });
}
