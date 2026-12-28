"use client";

// Arsenal: estratégias prontas e as salvas pelo usuário.
import Link from "next/link";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { STRATEGIES, type Funnel } from "@/lib/gestao/funnel";
import { Btn, Card } from "@/components/imobgrowth/app/ui";
import { Kicker } from "../market/parts";

export function Arsenal({ models, onCreate }: { models: Funnel[]; onCreate: (strategy: string) => void }) {
  const { busy, run } = useAction();
  return (
    <section className="space-y-3 pt-2">
      <div>
        <Kicker className="text-primary">Arsenal</Kicker>
        <h2 className="text-xl font-black tracking-tight">Estratégias prontas para usar</h2>
      </div>
      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
        {Object.entries(STRATEGIES).map(([key, s]) => (
          <button key={key} type="button" onClick={() => onCreate(key)}
            className="cursor-pointer space-y-1 rounded-2xl border border-border bg-card p-4 text-left transition hover:-translate-y-0.5 hover:border-primary"
            style={{ borderLeftColor: s.cor, borderLeftWidth: 3 }}>
            <span className="block font-bold">{s.nome}</span>
            <span className="block text-xs text-muted-foreground">{s.descricao}</span>
            <span className="block text-[11px] font-bold" style={{ color: s.cor }}>{s.etapas().length} etapas · usar →</span>
          </button>
        ))}
      </div>
      {models.length > 0 && (
        <Card className="space-y-2">
          <h3 className="font-bold">Minhas estratégias</h3>
          {models.map((m) => (
            <div key={m.id} className="flex flex-wrap items-center justify-between gap-2 border-t border-border pt-2">
              <div>
                <div className="text-sm font-semibold">{m.nome}</div>
                <div className="text-xs text-muted-foreground">{m.etapas.map((e) => e.nome).join(" → ")}</div>
              </div>
              <div className="flex gap-2">
                <Btn onClick={() => onCreate(m.id)}>Usar</Btn>
                <Link href={`/gestao/funil-de-vendas/${m.id}`}><Btn variant="ghost">Editar</Btn></Link>
                <Btn variant="danger" disabled={busy}
                  onClick={() => window.confirm(`Excluir a estratégia "${m.nome}"?\n\nOs funis criados com ela continuam.`)
                    && void run(() => mutate("alinhamento:deleteFunil", { id: m.id }), "Estratégia excluída.")}>
                  Excluir
                </Btn>
              </div>
            </div>
          ))}
        </Card>
      )}
    </section>
  );
}
