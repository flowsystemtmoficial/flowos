import { NextResponse } from "next/server";
import { fitflowQuery } from "@/lib/fitflow-api";
import type { OpemPublicData } from "@/lib/opem-event";

export async function GET() {
  try {
    const data = await fitflowQuery<OpemPublicData>("events:getOpemPublicData", {});
    return NextResponse.json({ success: true, data });
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "Erro interno";
    console.error("[API event-info]", message);
    return NextResponse.json({ success: false, error: message }, { status: 500 });
  }
}
