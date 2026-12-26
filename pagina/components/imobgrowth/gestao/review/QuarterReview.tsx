"use client";

// Placar do Trimestre: cada alvo do mapa recebe um status; o que ficou para trás pode ir para o trimestre seguinte.
import { ArrowRight, Rocket, Target, TrendingUp } from "lucide-react";
import { MONTHS, monthsOfQuarter, scoreOf, statusOf, TARGET_KINDS, targetsIn } from "@/lib/imob-gestao/ciclos";
import { str, texts } from "@/lib/imob-gestao/mapping";
import { YEARS } from "@/lib/imob-gestao/prompts/odisseia";
import { Btn } from "../../app/ui";
import { useSave } from "../mapping-parts";
import { saveOdisseia, useOdisseia } from "../OdisseiaScreen";
import { MentorButton } from "./MentorButton";
import { DefineLink, Notes, Pick, Ring, SaveBar, statusOptions, useReview, type ScreenProps } from "./parts";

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
  const { numero: q, ano, produto, temas } = props;
  const review = useReview(props, "trimestre", q);
  const targets = targetsIn(temas, q);
  const score = scoreOf(targets, review.draft.itens);

  // Destino das pendências: o trimestre seguinte; depois do 4º, o 1º do ano que vem.
  const next = q < 4 ? { ano, q: q + 1 } : ano < YEARS[YEARS.length - 1] ? { ano: ano + 1, q: 1 } : null;
  const destination = useOdisseia(produto, next?.ano ?? ano);
  const { busy: carrying, save } = useSave();
  const pending = targets.filter((t) => ["parcial", "nao"].includes(statusOf(review.draft.itens, t.tipo, t.texto) ?? ""));

  const carry = () => {
    if (!next || !destination.q.data) return;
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
      () => (added ? saveOdisseia(produto, next.ano, "salvarEstrategiaTrimestre", payload) : Promise.resolve()),
      added ? `${added} levados para o ${next.q}º tri de ${next.ano}.${full}` : left ? `Nada levado.${full}` : "As pendências já estão no destino.",
    );
  };

  return (
    <div className="space-y-4">
      <div className="flex flex-col items-center gap-5 rounded-3xl border border-violet-500/30 bg-gradient-to-br from-violet-600/20 via-card to-card p-6 md:flex-row">
        <Ring pct={score.pct} size={128} />
        <div className="min-w-0 flex-1 text-center md:text-left">
          <p className="text-[11px] font-bold uppercase tracking-[0.2em] text-violet-500">{q}º trimestre de {ano}</p>
          <h2 className="break-words text-3xl font-black tracking-tight">{str(temas[String(q)]) || "Sem tema"}</h2>
          <p className="text-sm text-muted-foreground">{str(temas[`papel_${q}`]) || str(temas[`foco_${q}`])}</p>
          <p className="mt-1 text-sm font-semibold">{score.reviewed} de {score.total} alvos revisados</p>
          <div className="mt-3">
            <MentorButton ciclo="trimestre" numero={q} produto={produto} ano={ano} unsaved={review.changed} />
          </div>
        </div>
        <div className="space-y-2">
          <p className="text-center text-xs text-muted-foreground">Decisão para este rumo</p>
          <Pick options={VERDICTS} value={review.draft.veredito} onPick={review.verdict} />
        </div>
      </div>

      <div className="grid gap-3 lg:grid-cols-3">
        {TARGET_KINDS.map((kind) => {
          const { label, icon: Icon, color } = KINDS[kind];
          const list = targets.filter((t) => t.tipo === kind);
          return (
            <section key={kind} className="space-y-3 rounded-2xl border border-border bg-card p-4">
              <p className={`flex items-center gap-1.5 text-[11px] font-bold uppercase tracking-wider ${color}`}>
                <Icon className="size-3.5" aria-hidden />{label}
              </p>
              {list.map((t, i) => (
                <div key={`${t.texto}-${i}`} className="space-y-2 rounded-xl bg-muted/50 p-3">
                  <p className="break-words text-sm">{t.texto}</p>
                  <Pick options={statusOptions(["Feito", "Parcial", "Não"])} value={statusOf(review.draft.itens, t.tipo, t.texto)}
                    onPick={(s) => review.mark(t.tipo, t.texto, s as "feito")} />
                </div>
              ))}
              {!list.length && <p className="text-sm text-muted-foreground">Nada definido. <DefineLink /></p>}
            </section>
          );
        })}
      </div>

      <div className="grid gap-3 md:grid-cols-3">
        {monthsOfQuarter(q).map((m) => (
          <button key={m} type="button" onClick={() => props.open("mes", m)}
            className="cursor-pointer rounded-2xl border border-border bg-card p-3 text-left transition hover:border-violet-500/60">
            <span className="text-xs text-muted-foreground">{MONTHS[m - 1]}</span>
            <span className="block break-words font-semibold">{str(temas[`mes_${m}_marco`]) || str(temas[`mes_${m}_tema`]) || "Sem marco"}</span>
          </button>
        ))}
      </div>

      <Notes draft={review.draft} onChange={review.note}
        fields={[["aprendizado", "Aprendizado do trimestre", "O que este placar ensina? O que você faria diferente?"]]} />

      {pending.length > 0 && next && (
        <div className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-dashed border-amber-500/50 p-4">
          <p className="text-sm">
            <strong>{pending.length} {pending.length === 1 ? "pendência" : "pendências"}.</strong> Leve para o {next.q}º tri de {next.ano} ou deixe morrer de propósito.
          </p>
          <Btn variant="ghost" loading={carrying} disabled={!destination.q.data} onClick={carry}>
            Levar pendências <ArrowRight className="size-4" />
          </Btn>
        </div>
      )}

      <SaveBar changed={review.changed} busy={review.busy} savedAt={review.savedAt} onSave={() => void review.submit(targets)} />
    </div>
  );
}
