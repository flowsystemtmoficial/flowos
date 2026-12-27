"use client";

import { useState } from "react";
import { Page } from "@/components/imobgrowth/app/ui";
import { AppProfileCard } from "./AppProfileCard";
import { Fleet } from "./app/Fleet";
import { CHECKLIST, CHECKLIST_KEY, LaunchRoadmap } from "./app/LaunchRoadmap";
import { LaunchTower } from "./app/LaunchTower";
import { Signals } from "./app/Signals";
import { Section, useChecklist, useOpenErrors } from "./product";
import { BuildModal, useVersions } from "./Versions";
import { P } from "@/lib/gestao/product";

export function AppScreen() {
  const all = useVersions();
  // Só o APK: navegador e PWA ficam na tela Web.
  const data = { ...all, installs: { ...all.installs, data: all.installs.data?.filter((d) => d.channel === "apk") } } as typeof all;
  const errors = useOpenErrors(P.app.sources).data;
  const list = useChecklist(CHECKLIST_KEY, CHECKLIST);
  /** Cliente do build a gerar ("" = app padrão); null = modal fechado. */
  const [buildOrg, setBuildOrg] = useState<string | null>(null);
  const releases = data.releases.data ?? [];

  return (
    <Page>
      <LaunchTower data={data} errors={errors} list={list} onGenerate={setBuildOrg} />

      <Section n="01" title="Frota" subtitle="O que está publicado para cada cliente">
        <Fleet releases={releases} devices={data.installs.data} loaded={!!data.releases.data} error={data.releases.error?.message} onGenerate={setBuildOrg} />
      </Section>

      <Section n="02" title="Sinais de campo" subtitle="Versões, erros e builds">
        <Signals data={data} errors={errors} />
      </Section>

      <Section n="03" title="Rota de lançamento" subtitle="O que falta para o app ser um produto de loja">
        <LaunchRoadmap list={list} />
      </Section>

      <AppProfileCard app="app" />
      {buildOrg !== null && <BuildModal releases={releases} initialOrg={buildOrg} onClose={() => setBuildOrg(null)} />}
    </Page>
  );
}
