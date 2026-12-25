"use client";

// Releases OTA, builds (GitHub Actions) e instalações do app Android (mesmas rotas /admin/downloads do app Flutter).
import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { toast } from "sonner";
import { API_URL, query, rest } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { APP_URL, useTenants } from "@/lib/imob-gestao/tenants";
import { Btn, Card, Field, Modal, Pill, Select, copy, inputClass } from "../app/ui";
import { when } from "./product";

export type Release = {
  slug?: string; versionName?: string; version_name?: string; versionCode?: number; version_code?: number;
  force?: boolean; apkUrl?: string; apk_url?: string; releaseNotes?: string;
};
export type Build = {
  status?: string; conclusion?: string | null; runNumber?: number; currentStep?: string | null;
  completedSteps?: number; totalSteps?: number; htmlUrl?: string; createdAt?: string;
};
type Client = { appFlavor?: string; app_flavor?: string; appVersion?: string; app_version?: string; version?: string; platform?: string };

export const versionOf = (r?: Release) => r?.versionName ?? r?.version_name;
const codeOf = (r?: Release) => Number(r?.versionCode ?? r?.version_code ?? 0) || 0;
export const running = (b: Build) => b.status === "queued" || b.status === "in_progress";

export function buildLabel(b: Build): [string, string] {
  if (b.status === "queued") return ["Na fila", "#F59E0B"];
  if (b.status === "in_progress") return ["Compilando", "#38BDF8"];
  if (b.conclusion === "success") return ["Sucesso", "#10B981"];
  return b.conclusion === "cancelled" ? ["Cancelado", "#94A3B8"] : ["Falhou", "#EF4444"];
}

export function useVersions() {
  const releases = useQuery({
    queryKey: ["ota:releases"],
    queryFn: async () =>
      ((await rest<{ apps?: Release[] }>("GET", "/admin/downloads/android")).apps ?? []).filter((r) => r.slug?.toLowerCase().includes("imob")),
  });
  const builds = useQuery({
    queryKey: ["ota:builds"],
    queryFn: async () => (await rest<{ runs?: Build[] }>("GET", "/admin/downloads/android/builds?workflow=imobgrowth")).runs ?? [],
    refetchInterval: (q) => (q.state.data?.some(running) ? 5_000 : false),
  });
  const installs = useQuery({
    queryKey: ["app_clients:imob"],
    queryFn: async () =>
      ((await query<Client[]>("app_clients:list", { limit: 300 })) ?? []).filter((c) =>
        String(c.appFlavor ?? c.app_flavor ?? "").toLowerCase().includes("imob")),
  });
  return { releases, builds, installs };
}

const countBy = <T,>(items: T[], key: (item: T) => string) => {
  const out: Record<string, number> = {};
  for (const item of items) out[key(item)] = (out[key(item)] ?? 0) + 1;
  return Object.entries(out).sort((a, b) => b[1] - a[1]);
};

export const installsByVersion = (clients: Client[]) =>
  countBy(clients, (c) => String(c.appVersion ?? c.app_version ?? c.version ?? "")).filter(([v]) => v);

export function Versions({ data }: { data: ReturnType<typeof useVersions> }) {
  const releases = data.releases.data ?? [];
  const builds = data.builds.data ?? [];
  const platforms = countBy(data.installs.data ?? [], (c) => (c.platform ?? "unknown").toLowerCase());
  const [generating, setGenerating] = useState(false);
  const { busy, run } = useAction();
  const active = builds.filter(running).length;
  const apk = `${API_URL}/downloads/android/imobgrowth/app.apk`;

  return (
    <div className="space-y-3">
      <div className="flex flex-wrap gap-2">
        <Btn onClick={() => setGenerating(true)}>Gerar APK</Btn>
        <Btn variant="ghost" onClick={() => void copy(apk, (m) => toast.success(m))}>Copiar link do APK</Btn>
        <Btn variant="ghost" onClick={() => void copy(APP_URL, (m) => toast.success(m))}>Copiar link do PWA</Btn>
      </div>
      <Card className="space-y-2">
        <h3 className="font-bold">{active ? `Build em tempo real (${active} em andamento · atualiza a cada 5s)` : "Histórico de builds na nuvem (GitHub Actions)"}</h3>
        {data.builds.error && <p className="text-sm text-red-500">{data.builds.error.message}</p>}
        {data.builds.data && builds.length === 0 && <p className="text-sm text-muted-foreground">Nenhum build ainda.</p>}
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
      </Card>
      <Card className="space-y-2">
        <h3 className="font-bold">Releases OTA publicados ({releases.length})</h3>
        {data.releases.error && <p className="text-sm text-red-500">{data.releases.error.message}</p>}
        {data.releases.data && releases.length === 0 && <p className="text-sm text-muted-foreground">Nenhum release OTA encontrado para ImobGrowth.</p>}
        {releases.map((r) => (
          <div key={r.slug} className="space-y-1 border-t border-border pt-2 text-sm">
            <div className="flex flex-wrap items-center gap-2">
              <b>@{r.slug} · v{versionOf(r)} ({codeOf(r)})</b>
              {r.force && <Pill color="#F59E0B">OBRIGATÓRIA</Pill>}
              <span className="ml-auto flex gap-2">
                <Btn variant="ghost" disabled={busy} onClick={() => void run(() => rest("PATCH", `/admin/downloads/android/${r.slug}`, { force: !r.force }))}>
                  {r.force ? "Tornar opcional" : "Tornar obrigatória"}
                </Btn>
                <Btn variant="danger" disabled={busy}
                  onClick={() => window.confirm(`Remover OTA?\n\nApagar o APK e o feed OTA de "${r.slug}"?`) && void run(() => rest("DELETE", `/admin/downloads/android/${r.slug}`), "OTA removido.")}>
                  Remover
                </Btn>
              </span>
            </div>
            {(r.apkUrl ?? r.apk_url) && <div className="truncate text-xs text-muted-foreground">{r.apkUrl ?? r.apk_url}</div>}
            {r.releaseNotes && <div className="whitespace-pre-wrap text-xs">{r.releaseNotes}</div>}
          </div>
        ))}
      </Card>
      <Card>
        <h3 className="font-bold">Instalações por plataforma</h3>
        <p className="text-sm text-muted-foreground">
          {platforms.length ? platforms.map(([p, n]) => `${p}: ${n}`).join(" · ") : "Nenhuma instalação registrada para ImobGrowth."}
        </p>
      </Card>
      {generating && <BuildModal releases={releases} onClose={() => setGenerating(false)} />}
    </div>
  );
}

function BuildModal({ releases, onClose }: { releases: Release[]; onClose: () => void }) {
  const tenants = useTenants().data ?? [];
  const next = (slug: string) => {
    const r = releases.find((x) => x.slug === slug);
    return { versionName: versionOf(r) ?? "1.0.0", versionCode: String(codeOf(r) + 1) };
  };
  const [org, setOrg] = useState("");
  const [version, setVersion] = useState(() => next(releases[0]?.slug ?? "imobgrowth"));
  const [notes, setNotes] = useState("");
  const [force, setForce] = useState(false);
  const { busy, run } = useAction();
  const target = org ? `imobgrowth-${org}` : "imobgrowth";

  const send = async () => {
    const ok = await run(async () => {
      await rest("POST", "/admin/downloads/android/trigger-build", {
        platform: "imobgrowth", slug: target, versionName: version.versionName.trim() || "1.0.0",
        versionCode: Number.parseInt(version.versionCode, 10) || 1, autoIncrement: true, force, releaseNotes: notes.trim(),
        ...(org ? { orgSlug: org } : {}),
      });
      return true;
    }, `Build na nuvem disparado para ${org || "ImobGrowth"} (v${version.versionName}).`);
    if (ok) onClose();
  };

  return (
    <Modal open onClose={onClose} title="Gerar APK ImobGrowth (OTA)" wide>
      <div className="space-y-3">
        <p className="text-sm text-muted-foreground">Dispara o workflow GitHub Actions e publica em {API_URL}/downloads/android/{target}/app.apk.</p>
        <Field label="Cliente">
          <Select placeholder="App padrão ImobGrowth" options={Object.fromEntries(tenants.map((t) => [t.slug, `${t.name} (${t.slug})`]))} value={org}
            onChange={(e) => {
              setOrg(e.target.value);
              setVersion(next(e.target.value ? `imobgrowth-${e.target.value}` : "imobgrowth"));
            }} />
        </Field>
        <div className="grid grid-cols-2 gap-3">
          <Field label="Version Name (ex: 1.0.1)"><input className={inputClass} value={version.versionName} onChange={(e) => setVersion({ ...version, versionName: e.target.value })} /></Field>
          <Field label="Version Code"><input className={inputClass} type="number" value={version.versionCode} onChange={(e) => setVersion({ ...version, versionCode: e.target.value })} /></Field>
        </div>
        <Field label="Notas da versão / Changelog (opcional)"><textarea className={inputClass} rows={3} value={notes} onChange={(e) => setNotes(e.target.value)} /></Field>
        <label className="flex cursor-pointer items-center gap-2 text-sm">
          <input type="checkbox" className="size-4" checked={force} onChange={(e) => setForce(e.target.checked)} /> Atualização obrigatória (Force Update)
        </label>
        <Btn loading={busy} onClick={() => void send()}>Disparar Build na Nuvem</Btn>
      </div>
    </Modal>
  );
}
