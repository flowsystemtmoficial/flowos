"use client";

// Versões & Distribuição do App Garçom: releases OTA, o que cada restaurante recebe e os aparelhos.
import { useState } from "react";
import { Btn, Card, Empty, Pill, QueryState } from "@/components/imobgrowth/app/ui";
import { P } from "@/lib/gestao/product";
import { isActive, isCanceled, isDemo, useTenants } from "@/lib/gestao/tenants";
import { DEFAULT_SLUG, Fleet } from "../app/Fleet";
import { AMBER, GREEN, compareVersions, duration, when } from "../restaurants/pdv";
import { BuildModal, buildLabel, codeOf, running, useVersions, versionOf, type Build, type Release } from "../Versions";
import { VersionsShell, matches } from "./shared";

const RECENT_BUILDS = 5;
const CHANNELS: Record<string, string> = { apk: "APK", pwa: "PWA", web: "Navegador" };

export function AppVersionsScreen() {
  const data = useVersions();
  const tenants = useTenants().data ?? [];
  const [tab, setTab] = useState("releases");
  const [search, setSearch] = useState("");
  /** Cliente do build a gerar ("" = app padrão); null = modal fechado. */
  const [buildOrg, setBuildOrg] = useState<string | null>(null);

  const releases = data.releases.data ?? [];
  const devices = data.installs.data ?? [];
  const apks = devices.filter((d) => d.channel === "apk");
  const own = releases.filter((r) => r.slug?.startsWith(`${DEFAULT_SLUG}-`));
  const forced = releases.filter((r) => r.force).length;
  const nameOf = (slug: string) => tenants.find((t) => t.slug === slug)?.name ?? slug;

  const clients = tenants.filter((t) => !isDemo(t) && isActive(t) && !isCanceled(t));
  const base = releases.find((r) => r.slug === DEFAULT_SLUG);
  const rows = clients.map((t) => {
    const mine = own.find((r) => r.slug === `${DEFAULT_SLUG}-${t.slug}`);
    const release = mine ?? base;
    const version = versionOf(release);
    const installed = apks.filter((d) => d.tenantSlug === t.slug);
    const old = version ? installed.filter((d) => d.appVersion && compareVersions(d.appVersion, version) < 0).length : 0;
    return { slug: t.slug, name: t.name, own: !!mine, version, installed: installed.length, old };
  });

  const shownRows = rows.filter((r) => matches(search, r.name, r.slug, r.version));
  const shownDevices = [...devices]
    .filter((d) => matches(search, d.tenantName, d.tenantSlug, d.appVersion, CHANNELS[d.channel] ?? d.channel, d.deviceId))
    .sort((a, b) => Number(new Date(b.lastSeenAt ?? 0)) - Number(new Date(a.lastSeenAt ?? 0)));
  const showRelease = (r: Release) => {
    const org = r.slug?.startsWith(`${DEFAULT_SLUG}-`) ? r.slug.slice(DEFAULT_SLUG.length + 1) : "";
    return matches(search, r.slug, org ? nameOf(org) : "App padrão", versionOf(r), String(codeOf(r)));
  };

  const count = (loaded: boolean, n: number) => (loaded ? n : "—");

  return (
    <VersionsShell
      title="App Garçom · Versões & Distribuição"
      subtitle={`Releases OTA do Android, versão por restaurante e aparelhos conectados ao ${P.name}.`}
      syncedAt={data.releases.dataUpdatedAt}
      refreshing={data.releases.isFetching || data.builds.isFetching || data.installs.isFetching}
      onRefresh={() => {
        void data.releases.refetch();
        void data.builds.refetch();
        void data.installs.refetch();
      }}
      onPublish={() => setBuildOrg("")}
      help={
        <>
          <p>1. Toque em <b>Publicar versão</b> e escolha o app padrão ou um restaurante com marca própria.</p>
          <p>2. Confira o número da versão (o código precisa subir a cada envio), escreva as notas e dispare o build.</p>
          <p>3. O GitHub Actions compila e publica o APK. Acompanhe em <b>Builds recentes</b>.</p>
          <p>4. Os celulares instalados recebem a atualização. Com &quot;obrigatória&quot;, o app só abre depois de atualizar.</p>
        </>
      }
      kpis={[
        { label: "Releases OTA", value: count(!!data.releases.data, releases.length), hint: `${forced} ${forced === 1 ? "obrigatório" : "obrigatórios"}` },
        { label: "Instalações APK", value: count(!!data.installs.data, apks.length), hint: "Android nativo" },
        { label: "PWA + Web", value: count(!!data.installs.data, devices.length - apks.length), hint: "iPhone e navegador" },
        { label: "Com APK próprio", value: count(!!data.releases.data, own.length), hint: "Restaurantes com a própria marca" },
      ]}
      tabs={{
        releases: `Releases OTA ${releases.length}`,
        restaurants: `Por restaurante ${rows.length}`,
        devices: `Dispositivos ${devices.length}`,
      }}
      tab={tab}
      onTab={setTab}
      search={search}
      onSearch={setSearch}
    >
      {tab === "releases" && (
        <div className="space-y-3">
          <Builds builds={data.builds.data} error={data.builds.error?.message} />
          {!data.releases.data && <QueryState q={data.releases} />}
          <Fleet releases={releases} devices={data.installs.data} loaded={!!data.releases.data}
            error={data.releases.data ? data.releases.error?.message : undefined} onGenerate={setBuildOrg} show={showRelease} />
        </div>
      )}

      {tab === "restaurants" && (
        <div className="space-y-2">
          {!data.releases.data && <QueryState q={data.releases} />}
          {data.releases.data && shownRows.length === 0 && <Empty>Nenhum restaurante encontrado.</Empty>}
          {data.releases.data && shownRows.map((r) => (
            <Card key={r.slug} className="flex flex-wrap items-center gap-3">
              <div className="min-w-0 flex-1">
                <div className="truncate font-bold">{r.name}</div>
                <div className="truncate text-xs text-muted-foreground">
                  {r.own ? "APK próprio" : "App padrão"} · {r.installed} {r.installed === 1 ? "aparelho" : "aparelhos"}
                </div>
              </div>
              <Pill color={r.version ? GREEN : undefined}>{r.version ? `v${r.version}` : "Sem versão"}</Pill>
              {r.old > 0 && <Pill color={AMBER}>{r.old} desatualizado{r.old === 1 ? "" : "s"}</Pill>}
              <Btn variant="ghost" onClick={() => setBuildOrg(r.slug)}>Nova versão</Btn>
            </Card>
          ))}
        </div>
      )}

      {tab === "devices" && (
        <div className="space-y-2">
          {!data.installs.data && <QueryState q={data.installs} />}
          {data.installs.data && shownDevices.length === 0 && <Empty>Nenhum aparelho encontrado.</Empty>}
          {shownDevices.map((d) => (
            <Card key={`${d.tenantSlug}-${d.deviceId}-${d.channel}`} className="flex flex-wrap items-center gap-3">
              <div className="min-w-0 flex-1">
                <div className="truncate font-bold">{d.tenantName}</div>
                <div className="truncate text-xs text-muted-foreground">{d.deviceId}</div>
              </div>
              <Pill>{CHANNELS[d.channel] ?? d.channel}</Pill>
              <Pill>v{d.appVersion ?? "?"}</Pill>
              <span className="text-xs text-muted-foreground">
                {d.lastSeenAt ? `Visto há ${duration(new Date(d.lastSeenAt).toISOString())}` : "Nunca visto"}
              </span>
            </Card>
          ))}
        </div>
      )}

      {buildOrg !== null && <BuildModal releases={releases} initialOrg={buildOrg} onClose={() => setBuildOrg(null)} />}
    </VersionsShell>
  );
}

function Builds({ builds, error }: { builds?: Build[]; error?: string }) {
  if (!error && !builds?.length) return null;
  return (
    <Card className="space-y-2">
      <h2 className="font-bold">Builds recentes</h2>
      {error && <p className="text-sm text-red-500">{error}</p>}
      {builds?.slice(0, RECENT_BUILDS).map((b) => {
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
    </Card>
  );
}
