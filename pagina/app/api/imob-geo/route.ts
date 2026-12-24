/** Cidade e UF do visitante, pelos cabeçalhos da Vercel. Nada é gravado aqui; fora da Vercel vem vazio. */
export function GET(request: Request) {
  const read = (name: string) => {
    const value = request.headers.get(name) || "";
    try {
      return decodeURIComponent(value);
    } catch {
      return value;
    }
  };
  return Response.json(
    { city: read("x-vercel-ip-city"), region: read("x-vercel-ip-country-region") },
    { headers: { "Cache-Control": "no-store" } },
  );
}
