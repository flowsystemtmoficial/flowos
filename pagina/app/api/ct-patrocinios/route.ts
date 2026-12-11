import { NextRequest, NextResponse } from "next/server";
import { DEFAULT_CT_PATROCINIOS_SLUG, fetchCtPatrocinios } from "@/lib/ct-patrocinios";

export const dynamic = "force-dynamic";

export async function GET(request: NextRequest) {
  try {
    const slug = request.nextUrl.searchParams.get("slug")?.trim() || DEFAULT_CT_PATROCINIOS_SLUG;
    const data = await fetchCtPatrocinios(slug);
    return NextResponse.json({ success: true, data });
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "Erro interno";
    console.error("[API ct-patrocinios]", message);
    return NextResponse.json({ success: false, error: message }, { status: 500 });
  }
}
