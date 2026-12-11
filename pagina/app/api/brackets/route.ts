import { NextResponse } from "next/server";
import { fitflowQuery } from "@/lib/fitflow-api";
import type { OpemPublicBracketsData, BracketCompetitor } from "@/lib/opem-event";

function isCompetitorCancelled(comp: BracketCompetitor | null | undefined): boolean {
  if (!comp) return false;
  const raw = comp as unknown as Record<string, unknown>;
  const status = String(raw.status ?? "").toLowerCase().trim();
  const payStatus = String(raw.paymentStatus ?? raw.payment_status ?? "").toLowerCase().trim();
  if (["cancelled", "canceled", "cancelado", "cancelada", "waitlist"].includes(status)) return true;
  if (["cancelled", "canceled", "cancelado", "cancelada"].includes(payStatus) && raw.isPaid !== true) return true;
  return false;
}

export async function GET() {
  try {
    const data = await fitflowQuery<OpemPublicBracketsData>("events:getOpemPublicBrackets", {});
    if (data?.brackets) {
      data.brackets = data.brackets.map((b) => ({
        ...b,
        bracket: {
          ...b.bracket,
          rounds: (b.bracket?.rounds || []).map((r) => ({
            ...r,
            matches: (r.matches || []).map((m) => {
              const compA = isCompetitorCancelled(m.competitorA) ? null : m.competitorA;
              const compB = isCompetitorCancelled(m.competitorB) ? null : m.competitorB;
              const winnerId =
                m.winnerId && (m.winnerId === compA?.id || m.winnerId === compB?.id)
                  ? m.winnerId
                  : null;
              return {
                ...m,
                competitorA: compA,
                competitorB: compB,
                winnerId,
              };
            }),
          })),
        },
      }));
    }
    return NextResponse.json({ success: true, data });
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "Erro interno";
    console.error("[API brackets]", message);
    return NextResponse.json({ success: false, error: message }, { status: 500 });
  }
}
