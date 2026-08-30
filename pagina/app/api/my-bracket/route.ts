import { NextResponse } from "next/server";
import { cookies } from "next/headers";
import type { MyBracketData } from "@/lib/opem-event";

export const dynamic = "force-dynamic";

export async function GET() {
  try {
    const cookieStore = await cookies();
    const tokenCookie = cookieStore.get("fitflow_token");

    if (!tokenCookie?.value) {
      return NextResponse.json({ success: false, error: "Usuário não autenticado." }, { status: 401 });
    }

    const backendUrl = process.env.FITFLOW_API_URL || "https://api.fgaos.com.br";
    const response = await fetch(`${backendUrl}/api/query`, {
      method: "POST",
      cache: "no-store",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${tokenCookie.value}`,
      },
      body: JSON.stringify({
        path: "events:getMyBracket",
        args: {},
      }),
    });

    const data = await response.json();
    if (!response.ok || data.status === "error") {
      return NextResponse.json(
        { success: false, error: data.errorMessage || "Erro ao buscar chaveamento." },
        { status: response.status || 500 }
      );
    }

    return NextResponse.json({
      success: true,
      bracket: data.value as MyBracketData | null,
    });
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "Erro interno";
    console.error("[API my-bracket]", message);
    return NextResponse.json({ success: false, error: message }, { status: 500 });
  }
}
