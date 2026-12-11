import { NextRequest, NextResponse } from "next/server";
import { fitflowQuery, fitflowMutation } from "@/lib/fitflow-api";

export const dynamic = "force-dynamic";

export async function GET(req: NextRequest) {
  try {
    const matId = req.nextUrl.searchParams.get("matId") || "1";
    const eventId = req.nextUrl.searchParams.get("eventId") || "default";
    const data = await fitflowQuery("events:getPublicScoreboard", { eventId, matId });
    return NextResponse.json({ success: true, data });
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "Erro interno";
    return NextResponse.json({ success: false, error: message }, { status: 500 });
  }
}

export async function POST(req: NextRequest) {
  try {
    const body = await req.json();
    const matId = String(body?.matId || "1");
    const eventId = String(body?.eventId || "default");
    const state = body?.state || {};
    const data = await fitflowMutation("events:setPublicScoreboard", {
      eventId,
      matId,
      state,
    });
    return NextResponse.json({ success: true, data });
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "Erro interno";
    return NextResponse.json({ success: false, error: message }, { status: 500 });
  }
}

