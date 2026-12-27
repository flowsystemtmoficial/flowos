"use client";

// Sinais de campo: versões em uso, erros abertos e histórico de builds.
import { Card, Pill } from "@/components/imobgrowth/app/ui";
import { Progress } from "../parts";
import { ErrorList, when, type ErrorLog } from "../product";
import { buildLabel, countBy, running, versionOf, type useVersions } from "../Versions";
import { DEFAULT_SLUG } from "./Fleet";

export function Signals({ data, errors }: { data: ReturnType<typeof useVersions>; errors?: ErrorLog[] }) {
  const releases = data.releases.data ?? [];
  const builds = data.builds.data ?? [];
  const devices = data.installs.data ?? [];
  const latest = versionOf(releases.find((r) => r.slug === DEFAULT_SLUG) ?? releases[0]);
  const versions = countBy(devices.filter((d) => d.appVersion), (d) => d.appVersion!).slice(0, 6);
  const empty = data.installs.error
    ? "Medição indisponível: a API ainda não respondeu com os aparelhos."
    : data.installs.data ? "Nenhum aparelho reportou ainda. Aparece quando alguém abrir a versão nova." : "Carregando…";

  return (
    <div className="grid items-start gap-3 lg:grid-cols-2">
      <Card className="space-y-3">
        <h3 className="font-bold">Versões em uso (APK)</h3>
        {versions.length === 0 && <p className="text-sm text-muted-foreground">{empty}</p>}
        {versions.map(([v, n]) => (
          <div key={v} className="space-y-1">
            <div className="flex justify-between text-sm">
              <span>v{v}{v === latest ? " · atual" : ""}</span>
              <span>{n}</span>
            </div>
            <Progress done={n} total={versions[0][1]} color={v === latest ? "#10B981" : "#F59E0B"} />
          </div>
        ))}
      </Card>
      {errors ? <ErrorList errors={errors} empty="Nenhum erro aberto no app. 🎉" /> : <Card><p className="text-sm text-muted-foreground">Carregando erros…</p></Card>}
      <Card className="space-y-2">
        <h3 className="font-bold">Builds na nuvem</h3>
        {data.builds.error && <p className="text-sm text-red-500">{data.builds.error.message}</p>}
        {data.builds.data && builds.length === 0 && <p className="text-sm text-muted-foreground">Nenhum build ainda.</p>}
        <div className="max-h-72 space-y-2 overflow-y-auto">
          {builds.map((b) => {
            const [label, color] = buildLabel(b);
            return (
              <div key={b.runNumber} className="flex flex-wrap items-center gap-2 border-t border-border pt-2 text-sm">
                <Pill color={color}>{label}</Pill>
                <span>#{b.runNumber ?? "?"} · {when(b.createdAt)}</span>
                {running(b) && <span className="text-xs text-muted-foreground">Etapa {b.completedSteps ?? 0}/{b.totalSteps ?? 0}: {b.currentStep ?? "Executando..."}</span>}
                {b.htmlUrl && <a href={b.htmlUrl} target="_blank" rel="noreferrer" className="ml-auto text-primary">Logs ↗</a>}
              </div>
            );
          })}
        </div>
      </Card>
    </div>
  );
}
