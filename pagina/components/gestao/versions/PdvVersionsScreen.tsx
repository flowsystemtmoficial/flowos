"use client";

// Versões & Distribuição do PDV Windows: o que está publicado para cada restaurante, os caixas e os builds.
// Gerar versão dispara a GitHub Action; subir arquivos à mão continua só no Triforce.
import { Download, Rocket } from "lucide-react";
import { useState } from "react";
import { Btn, Card, Empty, Field, Modal, Pill, QueryState, Select, inputClass } from "@/components/imobgrowth/app/ui";
import { API_URL } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { useRestaurants, type Restaurant } from "../restaurants/data";
import { AMBER, DEVICE_STATES, GRAY, GREEN, RED, compareVersions, deviceState, duration, isOutdated, when } from "../restaurants/pdv";
import { BUILD_STATES, isBuilding, isVersion, nextVersion, startBuild, usePdvReleases, type Feed, type PdvBuild } from "./pdv-releases";
import { VersionsShell, matches } from "./shared";

const size = (bytes?: number) => (bytes ? `${(bytes / 1_048_576).toLocaleString("pt-BR", { maximumFractionDigits: 1 })} MB` : null);

export function PdvVersionsScreen() {
  const { feeds, builds, overview } = usePdvReleases();
  const restaurantsQuery = useRestaurants();
  const [tab, setTab] = useState("restaurants");
  const [search, setSearch] = useState("");
  /** Restaurante do build a gerar ("" = escolher no modal); null = modal fechado. */
  const [buildOrg, setBuildOrg] = useState<string | null>(null);

  const restaurants = restaurantsQuery.data ?? [];
  const feedOf = new Map((feeds.data ?? []).map((f) => [f.slug, f]));
  const runs = builds.data?.runs ?? [];
  const devices = overview.data?.devices.list ?? [];
  const nameOf = (slug: string) => restaurants.find((r) => r.slug === slug)?.nome ?? slug;

  const latest = (feeds.data ?? []).flatMap((f) => (f.version ? [f.version] : [])).sort(compareVersions).at(-1);
  const published = restaurants.filter((r) => feedOf.get(r.slug)?.version).length;
  const tracked = devices.filter((d) => feedOf.get(d.orgSlug)?.version);
  const updated = tracked.filter((d) => d.appVersion && !isOutdated(d, feedOf.get(d.orgSlug)!.version!)).length;
  const failed = runs.filter((b) => b.state === "falhou").length;
  const broken = restaurants.filter((r) => feedOf.get(r.slug)?.broken).length;

  const shownRestaurants = restaurants.filter((r) => matches(search, r.nome, r.slug, feedOf.get(r.slug)?.version));
  const shownDevices = devices.filter((d) => matches(search, nameOf(d.orgSlug), d.orgSlug, d.machineName, d.appVersion, d.os));
  const shownRuns = runs.filter((b) => matches(search, nameOf(b.slug), b.slug, b.version));

  const blocked = builds.data && !builds.data.configured
    ? "Gerar versão pelo painel está desligado: falta o GITHUB_ACTIONS_TOKEN no .env da VPS."
    : undefined;
  const canBuild = !!builds.data?.configured;
  const refresh = () => {
    void feeds.refetch();
    void builds.refetch();
    void overview.refetch();
    void restaurantsQuery.refetch();
  };

  return (
    <VersionsShell
      title="PDV · Versões & Distribuição"
      subtitle="O que cada restaurante recebe no caixa Windows, quem já atualizou e os builds na nuvem."
      syncedAt={feeds.dataUpdatedAt}
      refreshing={feeds.isFetching || builds.isFetching || overview.isFetching}
      onRefresh={refresh}
      onPublish={() => setBuildOrg("")}
      publishBlocked={blocked}
      help={
        <>
          <p>1. Toque em <b>Publicar versão</b>, escolha o restaurante e confira o número (x.y.z, maior que o publicado).</p>
          <p>2. Sem &quot;publicar ao terminar&quot;, o GitHub só gera o Setup e os arquivos, para você testar antes.</p>
          <p>3. Com &quot;publicar ao terminar&quot;, os PCs baixam em segundo plano e passam a usar a versão na próxima abertura do app.</p>
          <p>4. Para instalar num PC novo, use <b>Baixar instalador</b>. Quem já tem o PDV atualiza sozinho.</p>
          <p>Subir à mão os arquivos da pasta <code>releases\&lt;cliente&gt;</code> continua no Triforce.</p>
        </>
      }
      kpis={[
        { label: "Versão atual", value: latest ? `v${latest}` : "—", hint: "Maior publicada entre os restaurantes" },
        { label: "Com versão publicada", value: feeds.data && restaurantsQuery.data ? `${published}/${restaurants.length}` : "—", hint: "Restaurantes que atualizam sozinhos" },
        {
          label: "Caixas atualizados", value: feeds.data && overview.data && tracked.length ? `${updated}/${tracked.length}` : "—",
          hint: "Na versão do próprio restaurante", color: tracked.length ? (updated === tracked.length ? GREEN : AMBER) : undefined,
        },
        {
          label: "Builds com falha", value: builds.data ? failed : "—",
          hint: `${broken} ${broken === 1 ? "feed quebrado" : "feeds quebrados"}`, color: failed || broken ? RED : undefined,
        },
      ]}
      tabs={{ restaurants: `Restaurantes ${restaurants.length}`, devices: `Caixas ${devices.length}`, builds: `Builds ${runs.length}` }}
      tab={tab}
      onTab={setTab}
      search={search}
      onSearch={setSearch}
    >
      {tab === "restaurants" && (
        <div className="space-y-3">
          {!restaurantsQuery.data && <QueryState q={restaurantsQuery} />}
          {!feeds.data && <QueryState q={feeds} />}
          {restaurantsQuery.data && feeds.data && (
            <>
              {shownRestaurants.length === 0 && <Empty>Nenhum restaurante encontrado.</Empty>}
              <div className="grid gap-3 md:grid-cols-2 xl:grid-cols-3">
                {shownRestaurants.map((r) => (
                  <FeedCard key={r.slug} restaurant={r} feed={feedOf.get(r.slug)} canBuild={canBuild}
                    building={runs.some((b) => b.slug === r.slug && isBuilding(b))} onBuild={() => setBuildOrg(r.slug)} />
                ))}
              </div>
            </>
          )}
        </div>
      )}

      {tab === "devices" && (
        <div className="space-y-2">
          {!overview.data && <QueryState q={overview} />}
          {overview.data && shownDevices.length === 0 && <Empty>Nenhum caixa encontrado.</Empty>}
          {shownDevices.map((d) => {
            const state = DEVICE_STATES[deviceState(d)];
            const version = feedOf.get(d.orgSlug)?.version ?? null;
            return (
              <Card key={`${d.orgSlug}-${d.deviceId}`} className="flex flex-wrap items-center gap-3">
                <div className="min-w-0 flex-1">
                  <div className="truncate font-bold">{nameOf(d.orgSlug)}</div>
                  <div className="truncate text-xs text-muted-foreground">{d.machineName ?? "Computador sem nome"} · {d.os ?? "sistema desconhecido"}</div>
                </div>
                <Pill color={state.color}>{state.label}</Pill>
                <Pill>v{d.appVersion ?? "?"}</Pill>
                {isOutdated(d, version) && <Pill color={AMBER}>desatualizado</Pill>}
                <span className="text-xs text-muted-foreground">Visto há {duration(d.lastSeen)}</span>
              </Card>
            );
          })}
        </div>
      )}

      {tab === "builds" && (
        <div className="space-y-2">
          {!builds.data && <QueryState q={builds} />}
          {builds.data && shownRuns.length === 0 && <Empty>Nenhum build disparado pelo painel.</Empty>}
          {shownRuns.map((b) => (
            <Card key={b.id} className="flex flex-wrap items-center gap-3">
              <Pill color={BUILD_STATES[b.state]?.color}>{BUILD_STATES[b.state]?.label ?? b.state}</Pill>
              <div className="min-w-0 flex-1">
                <div className="truncate font-bold">{nameOf(b.slug)} · v{b.version}</div>
                <div className="text-xs text-muted-foreground">{b.publish ? "Publica ao terminar" : "Só gera os arquivos"} · {when(b.createdAt)}</div>
              </div>
              {b.url && <a href={b.url} target="_blank" rel="noreferrer" className="text-sm text-primary">Logs ↗</a>}
            </Card>
          ))}
        </div>
      )}

      {buildOrg !== null && (
        <PdvBuildModal restaurants={restaurants} feeds={feedOf} runs={runs} initialOrg={buildOrg}
          onStarted={() => {
            setTab("builds");
            // O GitHub leva alguns segundos para listar a execução nova.
            setTimeout(() => void builds.refetch(), 4_000);
          }}
          onClose={() => setBuildOrg(null)} />
      )}
    </VersionsShell>
  );
}

function FeedCard({ restaurant, feed, canBuild, building, onBuild }: {
  restaurant: Restaurant; feed?: Feed; canBuild: boolean; building: boolean; onBuild: () => void;
}) {
  const installer = feed?.installer;
  const [label, color] = !feed?.version ? ["Sem versão", GRAY] : feed.broken ? ["Feed incompleto", RED] : [`v${feed.version}`, GREEN];
  const older = feed?.history?.slice(1).map((h) => h.version).join(", ");
  return (
    <Card className="flex flex-col gap-3">
      <div className="flex items-start justify-between gap-2">
        <div className="min-w-0">
          <div className="truncate font-bold">{restaurant.nome}</div>
          <div className="truncate text-xs text-muted-foreground">@{restaurant.slug}</div>
        </div>
        <Pill color={color}>{label}</Pill>
      </div>
      <p className="text-xs text-muted-foreground">
        {feed?.version
          ? [`Publicada em ${when(feed.publishedAt)}`, size(feed.bytes), older ? `anteriores: ${older}` : null].filter(Boolean).join(" · ")
          : "Nada publicado: este restaurante ainda não recebe atualização automática."}
      </p>
      {feed?.broken && (
        <p className="text-xs text-amber-500">
          O manifesto aponta para um pacote que não está no servidor (upload interrompido). Publique a versão de novo.
        </p>
      )}
      <div className="mt-auto flex flex-wrap gap-2">
        <Btn className="flex-1" disabled={!canBuild || building} loading={building} onClick={onBuild}>
          {!building && <Rocket className="size-4" />}
          {building ? "Compilando" : "Gerar versão"}
        </Btn>
        {installer && (
          <a href={`${API_URL}${installer.url}`} download
            title={[installer.name, size(installer.bytes), when(installer.publishedAt)].filter(Boolean).join(" · ")}
            className="inline-flex flex-1 items-center justify-center gap-2 rounded-lg border border-border px-3.5 py-2 text-sm font-semibold hover:bg-muted">
            <Download className="size-4" /> Instalador v{installer.version}
          </a>
        )}
      </div>
    </Card>
  );
}

/** Publicar manda a versão para os PCs do cliente sem teste do Setup, por isso vem desligado. */
function PdvBuildModal({ restaurants, feeds, runs, initialOrg, onStarted, onClose }: {
  restaurants: Restaurant[]; feeds: Map<string, Feed>; runs: PdvBuild[]; initialOrg: string; onStarted: () => void; onClose: () => void;
}) {
  const suggest = (slug: string) => nextVersion([feeds.get(slug)?.version, ...runs.filter((b) => b.slug === slug).map((b) => b.version)]);
  const [org, setOrg] = useState(initialOrg);
  const [version, setVersion] = useState(() => (initialOrg ? suggest(initialOrg) : ""));
  const [publish, setPublish] = useState(false);
  const { busy, run } = useAction();

  const current = feeds.get(org)?.version;
  const typed = version.trim();
  const problem = !org ? "Escolha o restaurante."
    : !isVersion(typed) ? `Use o formato x.y.z (ex.: ${suggest(org)}).`
    : publish && current && compareVersions(typed, current) <= 0 ? `Para publicar, a versão precisa ser maior que a publicada (${current}).`
    : runs.some((b) => b.slug === org && isBuilding(b)) ? "Já há um build em andamento para este restaurante."
    : null;

  const send = async () => {
    const ok = await run(async () => {
      await startBuild(org, typed, publish);
      return true;
    }, `Build da v${typed} iniciado${publish ? " (publica sozinho ao terminar)" : ""}.`);
    if (ok) {
      onStarted();
      onClose();
    }
  };

  return (
    <Modal open onClose={onClose} title="Gerar nova versão do PDV">
      <div className="space-y-3">
        <Field label="Restaurante">
          <Select placeholder="Escolha" value={org}
            options={Object.fromEntries(restaurants.map((r) => [r.slug, `${r.nome} (${r.slug})`]))}
            onChange={(e) => {
              setOrg(e.target.value);
              setVersion(e.target.value ? suggest(e.target.value) : "");
            }} />
        </Field>
        <Field label={`Versão · publicada hoje: ${current ?? "nenhuma"}`}>
          <input className={inputClass} value={version} onChange={(e) => setVersion(e.target.value)} />
        </Field>
        <label className="flex cursor-pointer items-center gap-2 text-sm font-semibold">
          <input type="checkbox" className="size-4" checked={publish} onChange={(e) => setPublish(e.target.checked)} />
          Publicar para os PCs do cliente ao terminar
        </label>
        <p className={publish ? "text-xs text-amber-500" : "text-xs text-muted-foreground"}>
          {publish
            ? "Os PCs com o PDV instalado baixam a versão em segundo plano e passam a usá-la na próxima abertura do app. Não há teste do Setup antes."
            : "Só compila e deixa o Setup e os arquivos de atualização no GitHub (Actions), para você testar antes de publicar."}
        </p>
        {org && problem && <p className="text-xs text-red-500">{problem}</p>}
        <Btn loading={busy} disabled={!!problem} onClick={() => void send()}>{publish ? "Gerar e publicar" : "Gerar"}</Btn>
      </div>
    </Modal>
  );
}
