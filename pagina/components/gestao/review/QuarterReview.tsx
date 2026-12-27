"use client";

// Placar do Trimestre: cada alvo das quatro Odisseias recebe um status; o que ficou para trás pode ir para o trimestre seguinte.
import { ArrowRight, Rocket, Target, TrendingUp } from "lucide-react";
import { MONTHS, monthsOfQuarter, scoreOf, statusOf, TARGET_KINDS, targetsIn } from "@/lib/gestao/ciclos";
import { str, texts } from "@/lib/gestao/mapping";
import { YEARS } from "@/lib/gestao/prompts/odisseia";
import { Btn } from "@/components/imobgrowth/app/ui";
import { useSave } from "../mapping-parts";
import { saveOdisseia, useOdisseia } from "../OdisseiaScreen";
import { MentorButton } from "./MentorButton";
import { DefineLink, Notes, Pick, Ring, SaveBar, ScopeName, statusOptions, useReviews, type Scope, type ScreenProps } from "./parts";

const KINDS = {
  objetivos: { label: "Objetivos", icon: Target, color: "text-violet-500" },
  metas: { label: "Metas", icon: TrendingUp, color: "text-amber-500" },
  projetos: { label: "Projetos Alvo", icon: Rocket, color: "text-emerald-500" },
};
const VERDICTS: [string, string, string][] = [
  ["manter", "Manter a rota", "border-emerald-500 bg-emerald-500/15 text-emerald-500"],
  ["ajustar", "Ajustar", "border-amber-500 bg-amber-500/15 text-amber-500"],
  ["cortar", "Cortar", "border-rose-500 bg-rose-500/15 text-rose-500"],
];

export function QuarterReview(props: ScreenProps & { numero: number }) {
  const { numero: q, ano, scopes } = props;
  const review = useReviews(props, "trimestre", q);
  const targets = scopes.map((s) => targetsIn(s.temas, q));
  const scores = targets.map((list, i) => scoreOf(list, review.drafts[i].itens));
  const total = scores.reduce((sum, x) => sum + x.total, 0);
  const reviewed = scores.reduce((sum, x) => sum + x.reviewed, 0);
  const pct = total ? Math.round((scores.reduce((sum, x) => sum + x.points, 0) / total) * 100) : null;

  return (
    <div className="space-y-4">
      <div className="flex flex-col items-center gap-5 rounded-3xl border border-violet-500/30 bg-gradient-to-br from-violet-600/20 via-card to-card p-6 md:flex-row">
        <Ring pct={pct} size={128} />
        <div className="min-w-0 flex-1 text-center md:text-left">
          <p className="text-[11px] font-bold uppercase tracking-[0.2em] text-violet-500">{q}º trimestre de {ano}</p>
          <h2 className="break-words text-3xl font-black tracking-tight">{str(scopes[0].temas[String(q)]) || "Sem tema"}</h2>
          <p className="mt-1 text-sm font-semibold">{reviewed} de {total} alvos revisados em todas as Odisseias</p>
        </div>
        <MentorButton ciclo="trimestre" numero={q} ano={ano} unsaved={review.changed} />
      </div>

      {scopes.map((scope, i) => (
        <section key={scope.produto} className="space-y-3 rounded-2xl border border-border bg-card p-4">
          <div className="flex flex-wrap items-center gap-4">
            <Ring pct={scores[i].pct} size={72} />
            <div className="min-w-0 flex-1">
              <ScopeName index={i} label={scope.label} />
              <h3 className="break-words text-xl font-black">{str(scope.temas[String(q)]) || "Sem tema"}</h3>
              <p className="text-sm text-muted-foreground">{str(scope.temas[`papel_${q}`]) || str(scope.temas[`foco_${q}`])}</p>
            </div>
            <Pick options={VERDICTS} value={review.drafts[i].veredito} onPick={(v) => review.verdict(i, v)} />
          </div>
          <div className="grid gap-3 lg:grid-cols-3">
            {TARGET_KINDS.map((kind) => {
              const { label, icon: Icon, color } = KINDS[kind];
              const list = targets[i].filter((t) => t.tipo === kind);
              return (
                <div key={kind} className="space-y-2">
                  <p className={`flex items-center gap-1.5 text-[11px] font-bold uppercase tracking-wider ${color}`}>
                    <Icon className="size-3.5" aria-hidden />{label}
                  </p>
                  {list.map((t, n) => (
                    <div key={`${t.texto}-${n}`} className="space-y-2 rounded-xl bg-muted/50 p-3">
                      <p className="break-words text-sm">{t.texto}</p>
                      <Pick options={statusOptions(["Feito", "Parcial", "Não"])} value={statusOf(review.drafts[i].itens, t.tipo, t.texto)}
                        onPick={(s) => review.mark(i, t.tipo, t.texto, s as "feito")} />
                    </div>
                  ))}
                  {!list.length && <p className="text-sm text-muted-foreground">Nada definido. <DefineLink /></p>}
                </div>
              );
            })}
          </div>
          <Carry scope={scope} ano={ano} q={q} pending={targets[i].filter((t) => ["parcial", "nao"].includes(statusOf(review.drafts[i].itens, t.tipo, t.texto) ?? ""))} />
        </section>
      ))}

      <div className="grid gap-3 md:grid-cols-3">
        {monthsOfQuarter(q).map((m) => (
          <button key={m} type="button" onClick={() => props.open("mes", m)}
            className="cursor-pointer space-y-2 rounded-2xl border border-border bg-card p-3 text-left transition hover:border-violet-500/60">
            <span className="text-xs text-muted-foreground">{MONTHS[m - 1]}</span>
            {scopes.map((s, i) => (
              <span key={s.produto} className="block">
                <ScopeName index={i} label={s.label} />
                <span className="block break-words text-sm font-semibold">{str(s.temas[`mes_${m}_marco`]) || str(s.temas[`mes_${m}_tema`]) || "Sem marco"}</span>
              </span>
            ))}
          </button>
        ))}
      </div>

      <Notes draft={review.drafts[0]} onChange={review.note}
        fields={[["aprendizado", "Aprendizado do trimestre", "O que este placar ensina? O que você faria diferente?"]]} />

      <SaveBar changed={review.changed} busy={review.busy} savedAt={review.savedAt} onSave={() => void review.submit((i) => targets[i])} />
    </div>
  );
}

/** Leva o que ficou parcial ou não feito para o trimestre seguinte da mesma Odisseia. */
function Carry({ scope, ano, q, pending }: { scope: Scope; ano: number; q: number; pending: { tipo: string; texto: string }[] }) {
  // Depois do 4º, o destino é o 1º do ano que vem.
  const next = q < 4 ? { ano, q: q + 1 } : ano < YEARS[YEARS.length - 1] ? { ano: ano + 1, q: 1 } : null;
  const destination = useOdisseia(scope.produto, next?.ano ?? ano);
  const { busy, save } = useSave();
  if (!pending.length || !next) return null;

  const carry = () => {
    if (!destination.q.data) return;
    const payload: Record<string, unknown> = { trimestre: next.q };
    let added = 0, left = 0;
    for (const kind of TARGET_KINDS) {
      const current = texts(destination.temas[`${kind}_q${next.q}`]);
      const fresh = pending.filter((t) => t.tipo === kind && !current.includes(t.texto)).map((t) => t.texto);
      const fits = fresh.slice(0, Math.max(0, 6 - current.length));
      left += fresh.length - fits.length;
      added += fits.length;
      if (fits.length) payload[kind] = [...current, ...fits];
    }
    const full = left ? ` ${left} não couberam (máximo de 6 por lista).` : "";
    void save(
      () => (added ? saveOdisseia(scope.produto, next.ano, "salvarEstrategiaTrimestre", payload) : Promise.resolve()),
      added ? `${added} levados para o ${next.q}º tri de ${next.ano}.${full}` : left ? `Nada levado.${full}` : "As pendências já estão no destino.",
    );
  };

  return (
    <div className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-dashed border-amber-500/50 p-3">
      <p className="text-sm">
        <strong>{pending.length} {pending.length === 1 ? "pendência" : "pendências"}.</strong> Leve para o {next.q}º tri de {next.ano} ou deixe morrer de propósito.
      </p>
      <Btn variant="ghost" loading={busy} disabled={!destination.q.data} onClick={carry}>
        Levar pendências <ArrowRight className="size-4" />
      </Btn>
    </div>
  );
}
