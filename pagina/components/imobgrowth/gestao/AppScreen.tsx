"use client";

import { Card } from "../app/ui";
import { AppProfileCard } from "./AppProfileCard";
import { Kpi, Progress } from "./parts";
import { Checklist, ErrorList, Hero, Section, errorsLast24h, useChecklist, useOpenErrors, type CheckGroup } from "./product";
import { Versions, buildLabel, installsByVersion, useVersions, versionOf } from "./Versions";

const CHECKLIST: CheckGroup[] = [
  ["Produto", [
    ["onboarding", "Onboarding do corretor", "Primeiro acesso guiado até a primeira captação."],
    ["push", "Notificações push", "Aviso de lead novo, follow-up e resposta de cliente."],
    ["deeplinks", "Deep links", "Abrir lead/conversa direto do WhatsApp e do e-mail."],
  ]],
  ["Marca e lojas", [
    ["icone", "Ícone e splash", "Identidade final do app em todas as densidades."],
    ["play", "Google Play", "Ficha da loja, screenshots e faixa de teste interno."],
    ["appstore", "App Store", "Conta, build iOS e revisão (ou manter só PWA)."],
  ]],
  ["Confiança e dados", [
    ["dominio", "Domínio do PWA", "imobgrowthos.com.br com HTTPS e instalação testada."],
    ["termos", "Termos e privacidade (LGPD)", "Links publicados no app e nas lojas."],
    ["analytics", "Analytics de uso", "Eventos de ativação e retenção do app."],
  ]],
];

export function AppScreen() {
  const data = useVersions();
  const errors = useOpenErrors(["imobgrowth", "imobgrowth_site"]).data ?? [];
  const list = useChecklist("imob_app_checklist_v1", CHECKLIST);

  const latest = versionOf(data.releases.data?.[0]);
  const last = data.builds.data?.[0];
  const clients = data.installs.data ?? [];
  const versions = installsByVersion(clients);
  const top = versions.slice(0, 8);
  const max = top[0]?.[1] ?? 1;
  const errors24h = errorsLast24h(errors);
  const failed = last?.conclusion === "failure" || last?.conclusion === "timed_out";
  const health =
    failed || errors24h >= 10 ? { label: "Precisa de atenção", color: "#EF4444" }
    : errors.length ? { label: "Estável, com erros recentes", color: "#F59E0B" }
    : { label: "Saudável", color: "#10B981" };
  const worst: Record<string, number> = {};
  for (const e of errors) if (e.appVersion) worst[e.appVersion] = (worst[e.appVersion] ?? 0) + (e.occurrenceCount ?? 1);
  const worstVersion = Object.entries(worst).sort((a, b) => b[1] - a[1])[0];

  return (
    <Hero title="ImobGrowth App" subtitle="Central estratégica do aplicativo: versão, adoção, saúde e lançamento" health={health}>
      <div className="grid grid-cols-2 gap-3 md:grid-cols-6">
        <Kpi label="Versão atual" value={latest ? `v${latest}` : "—"} />
        <Kpi label="Instalações" value={clients.length} />
        <Kpi label="Último build" value={last ? buildLabel(last)[0] : "—"} color={last ? buildLabel(last)[1] : undefined} />
        <Kpi label="Update obrigatório" value={data.releases.data?.some((r) => r.force) ? "Sim" : "Não"} />
        <Kpi label="Erros 24h" value={errors24h} color={errors24h ? "#EF4444" : undefined} />
        <Kpi label="Lançamento" value={`${list.done}/${list.total}`} />
      </div>
      <AppProfileCard app="app" />

      <Section n="01" title="Versões & Distribuição">
        <Versions data={data} />
      </Section>

      <Section n="02" title="Adoção & Saúde">
        <Card className="space-y-2">
          <h3 className="font-bold">Instalações por versão</h3>
          <p className="text-xs text-muted-foreground">Versões antigas indicam usuários sem a última atualização.</p>
          {top.length === 0 && (
            <p className="text-sm text-muted-foreground">Os aparelhos ainda não reportam a versão instalada. Quando reportarem, a distribuição aparece aqui.</p>
          )}
          {top.map(([v, n]) => (
            <div key={v} className="space-y-1">
              <div className="flex justify-between text-sm">
                <span>v{v}{v === latest ? " · atual" : ""}</span>
                <span>{n}</span>
              </div>
              <Progress done={n} total={max} color={v === latest ? "#10B981" : "#F59E0B"} />
            </div>
          ))}
        </Card>
        {worstVersion && <p className="text-sm text-muted-foreground">Versão com mais ocorrências: v{worstVersion[0]} ({worstVersion[1]})</p>}
        <ErrorList errors={errors} empty="Nenhum erro aberto no app ou no site. 🎉" />
      </Section>

      <Section n="03" title="Roadmap & Checklist de lançamento" subtitle="O que falta para o app ser um produto de loja">
        <Progress done={list.done} total={list.total} />
        <Checklist list={list} />
      </Section>
    </Hero>
  );
}
