import { NextResponse } from "next/server";
import { fitflowQuery } from "@/lib/fitflow-api";
import type { OpemPublicBracketsData } from "@/lib/opem-event";

export async function GET() {
  try {
    const data = await fitflowQuery<OpemPublicBracketsData>("events:getOpemPublicBrackets", {});
    return NextResponse.json({ success: true, data });
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "Erro interno";
    console.error("[API brackets]", message);
    return NextResponse.json({ success: false, error: message }, { status: 500 });
  }
}
