"use client";

// Dados de releases OTA, builds (GitHub Actions) e aparelhos do app, e o modal que dispara um build.
import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { toast } from "sonner";
import { API_URL, query, rest } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { useTenants, type ApiDate } from "@/lib/gestao/tenants";
import { Btn, Field, Modal, Select, inputClass } from "@/components/imobgrowth/app/ui";
import { P } from "@/lib/gestao/product";

export type Release = {
  slug?: string; versionName?: string; version_name?: string; versionCode?: number; version_code?: number;
  force?: boolean; apkUrl?: string; apk_url?: string; releaseNotes?: string; sizeBytes?: number; updatedAt?: string;
};
export type Build = {
  status?: string; conclusion?: string | null; runNumber?: number; currentStep?: string | null;
  completedSteps?: number; totalSteps?: number; htmlUrl?: string; createdAt?: string;
};
export type Device = {
  deviceId: string; channel: string; appVersion?: string | null; lastSeenAt?: ApiDate; tenantSlug: string; tenantName: string;
};

export const versionOf = (r?: Release) => r?.versionName ?? r?.version_name;
export const codeOf = (r?: Release) => Number(r?.versionCode ?? r?.version_code ?? 0) || 0;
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
      ((await rest<{ apps?: Release[] }>("GET", "/admin/downloads/android")).apps ?? []).filter((r) => r.slug?.toLowerCase().includes(P.app.releaseFilter)),
  });
  const builds = useQuery({
    queryKey: ["ota:builds"],
    queryFn: async () => (await rest<{ runs?: Build[] }>("GET", `/admin/downloads/android/builds?workflow=${P.app.platform}`)).runs ?? [],
    refetchInterval: (q) => (q.state.data?.some(running) ? 5_000 : false),
  });
  const installs = useQuery({
    queryKey: [`${P.ns}:app_clients`],
    queryFn: async () => (await query<Device[]>(`${P.ns}:adminListAppClients`)) ?? [],
    refetchInterval: 60_000,
  });
  return { releases, builds, installs };
}

export const countBy = <T,>(items: T[], key: (item: T) => string) => {
  const out: Record<string, number> = {};
  for (const item of items) out[key(item)] = (out[key(item)] ?? 0) + 1;
  return Object.entries(out).sort((a, b) => b[1] - a[1]);
};

/** `initialOrg` vazio = app padrão do produto. */
export function BuildModal({ releases, initialOrg, onClose }: { releases: Release[]; initialOrg: string; onClose: () => void }) {
  const tenants = useTenants().data ?? [];
  const next = (slug: string) => {
    const r = releases.find((x) => x.slug === slug);
    return { versionName: versionOf(r) ?? "1.0.0", versionCode: String(codeOf(r) + 1) };
  };
  const [org, setOrg] = useState(initialOrg);
  const [version, setVersion] = useState(() => next(initialOrg ? `${P.app.platform}-${initialOrg}` : P.app.platform));
  const [notes, setNotes] = useState("");
  const [force, setForce] = useState(false);
  const { busy, run } = useAction();
  const target = org ? `${P.app.platform}-${org}` : P.app.platform;

  const send = async () => {
    const ok = await run(async () => {
      await rest("POST", "/admin/downloads/android/trigger-build", {
        platform: P.app.platform, slug: target, versionName: version.versionName.trim() || "1.0.0",
        versionCode: Number.parseInt(version.versionCode, 10) || 1, autoIncrement: true, force, releaseNotes: notes.trim(),
        ...(org ? { orgSlug: org } : {}),
      });
      return true;
    }, `Build na nuvem disparado para ${org || `${P.name}`} (v${version.versionName}).`);
    if (ok) onClose();
  };

  return (
    <Modal open onClose={onClose} title={`Gerar APK ${P.name} (OTA)`} wide>
      <div className="space-y-3">
        <p className="text-sm text-muted-foreground">Dispara o workflow GitHub Actions e publica em {API_URL}/downloads/android/{target}/app.apk.</p>
        <Field label="Cliente">
          <Select placeholder={`App padrão ${P.name}`} options={Object.fromEntries(tenants.map((t) => [t.slug, `${t.name} (${t.slug})`]))} value={org}
            onChange={(e) => {
              setOrg(e.target.value);
              setVersion(next(e.target.value ? `${P.app.platform}-${e.target.value}` : P.app.platform));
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
