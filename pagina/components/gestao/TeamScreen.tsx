"use client";

// Equipe: mesmo documento do Triforce › Empresa › Equipe (`alinhamento:getEquipe` / `saveEquipe`).
// Aqui aparecem só as pessoas do ImobGrowth e as da empresa toda.
import { useQuery } from "@tanstack/react-query";
import { UserPlus } from "lucide-react";
import { MotionConfig } from "motion/react";
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { usePositioning } from "@/lib/gestao/positioning";
import { importTeam, teamPrompt } from "@/lib/gestao/prompts/team";
import { INFRA_KEY, useAln } from "@/lib/gestao/queries";
import type { BuMetrics } from "@/lib/gestao/types";
import { listAccounts } from "@/lib/gestao/users";
import { Btn, Page, QueryState } from "@/components/imobgrowth/app/ui";
import { AiButton } from "./AiTools";
import { totals } from "./costs/model";
import { useCosts, useUnit } from "./costs/useUnit";
import { useSave } from "./mapping-parts";
import { Command } from "./team/Command";
import { Formation } from "./team/Formation";
import { BudgetModal, MemberModal } from "./team/modals";
import { AREAS, costOf, frontsOf, nextMove, sumOf, type FrontKey, type Member, type Team } from "./team/model";
import { Openings, Roster } from "./team/Roster";
import { Vault } from "./team/Vault";
import { P } from "@/lib/gestao/product";

export function TeamScreen() {
  const q = useAln<Team>("getEquipe");
  return (
    <MotionConfig reducedMotion="user">
      <QueryState q={q} />
      {q.data && <Body team={q.data} />}
    </MotionConfig>
  );
}

function Body({ team }: { team: Team }) {
  const { busy, save } = useSave();
  const costs = useCosts();
  const { unit, missing, paying } = useUnit();
  // `index` é a posição na lista completa; `members.length` = pessoa nova, que parte de `preset`.
  const [editing, setEditing] = useState<{ index: number; preset?: Partial<Member> } | null>(null);
  const [budget, setBudget] = useState(false);

  const members = team.membros ?? [];
  const accountsQuery = useQuery({ queryKey: ["team_accounts"], queryFn: listAccounts });
  const accounts = accountsQuery.data ?? [];
  const metrics = useAln<BuMetrics>("getBuMetrics", { key: INFRA_KEY });
  const mrr = metrics.data?.kpis.mrr ?? null;
  const business = usePositioning();
  // `rows` é só para exibir (percentual já em reais); o que se salva parte sempre de `members`.
  const rows = members.map((m, i) => ({ m: { ...m, custoMensal: costOf(m, mrr ?? 0) }, i, user: accounts.find((u) => u.id === m.userId) }));
  const visible = rows.filter((r) => r.m.area in AREAS);
  const current = visible.filter((r) => r.m.situacao === "atual");
  const planned = visible.filter((r) => r.m.situacao === "planejado");
  const fronts = frontsOf(current, planned);
  const teamCost = sumOf(current, "custoMensal");
  // O teto de contratação é da empresa toda, então conta as vagas de todas as áreas.
  const hiring = sumOf(rows.filter((r) => r.m.situacao === "planejado"), "custoMensal");
  const ceiling = team.orcamentoContratacaoMensal || 0;
  // Para a meta de sustento: salários em reais são fixos; o percentual cresce junto com a receita.
  const paid = [...current, ...rows.filter((r) => r.m.situacao === "planejado")].map((r) => members[r.i]);
  const salaries = paid.reduce((total, m) => total + (m.percentualMrr ? 0 : m.custoMensal || 0), 0);
  const percent = paid.reduce((total, m) => total + (m.percentualMrr || 0), 0);
  const move = nextMove(current, planned, fronts, hiring, ceiling);

  // O servidor substitui o documento inteiro: sempre envia todos, inclusive os de outras áreas.
  const put = (patch: Partial<Team>) => save(() => mutate("alinhamento:saveEquipe", { ...team, ...patch }));
  const edit = (index: number) => setEditing({ index });
  const add = (preset?: Partial<Member>) => setEditing({ index: members.length, preset });
  const openVacancy = (front?: FrontKey) => add({ situacao: "planejado", vinculo: "pj", frentes: front ? [front] : [] });

  const play = () => {
    const action = move.action;
    if (action?.kind === "edit") edit(action.index);
    else if (action?.kind === "budget") setBudget(true);
    else if (action?.kind === "hire") {
      if (members.length) openVacancy(action.front);
      else add();
    }
  };

  const hire = (index: number) => {
    if (!window.confirm(`Mover "${members[index].funcao}" para o elenco?`)) return;
    put({ membros: members.map((m, i) => (i === index ? { ...m, situacao: "atual", quando: "" } : m)) });
  };

  const fixedCost = costs.data ? totals(costs.data).monthly : null;
  const prompt = () => teamPrompt({
    team, mrr, fixedCost,
    market: business.ws.data?.market,
    personas: (business.q.data?.personas ?? []).filter((p) => String(p.infrastructure_id) === business.infraId),
  });
  const importAi = async (text: string, replace: boolean) => {
    const result = importTeam(team, text, replace);
    await mutate("alinhamento:saveEquipe", result.team);
    return `Equipe importada: ${result.added} vaga(s) nova(s), ${result.updated} pessoa(s) atualizada(s).`;
  };

  return (
    <Page title={`${P.name} · QG do Time`} subtitle="Quem cobre cada frente, onde está o buraco e quanto custa fechá-lo."
      actions={
        <>
          {business.ready && <AiButton title="Prompt para montar a equipe" label="Prompt IA: montar equipe" allowReplace prompt={prompt} onImport={importAi} />}
          <Btn onClick={() => add()}><UserPlus className="size-4" /> Recrutar</Btn>
        </>
      }>
      <Command fronts={fronts} hours={sumOf(current, "horasSemana")} cost={teamCost} people={current.length} move={move} onMove={play} />
      <Formation fronts={fronts} onEdit={edit} onAdd={openVacancy} />
      <Roster rows={current} onEdit={edit} />
      <Openings rows={planned} unit={unit} busy={busy} onEdit={edit} onHire={hire} onNew={() => openVacancy()} />
      <Vault budget={ceiling} hiring={hiring} notes={team.observacoes} salaries={salaries} percent={percent}
        fixed={fixedCost} unit={unit} missing={missing} paying={paying}
        onEdit={() => setBudget(true)} />

      {editing && (
        <MemberModal
          member={members[editing.index]}
          preset={editing.preset}
          accounts={accounts}
          accountsError={accountsQuery.error?.message}
          mrr={mrr}
          busy={busy}
          onClose={() => setEditing(null)}
          onSave={async (m) => {
            const next = editing.index < members.length ? members.map((x, i) => (i === editing.index ? m : x)) : [...members, m];
            if (await put({ membros: next })) setEditing(null);
          }}
          onRemove={async () => {
            if (!window.confirm("Remover esta pessoa da equipe?")) return;
            if (await put({ membros: members.filter((_, i) => i !== editing.index) })) setEditing(null);
          }}
        />
      )}
      {budget && (
        <BudgetModal team={team} busy={busy} onClose={() => setBudget(false)} onSave={async (patch) => {
          if (await put(patch)) setBudget(false);
        }} />
      )}
    </Page>
  );
}
