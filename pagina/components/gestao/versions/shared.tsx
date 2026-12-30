"use client";

// Moldura das telas "Versões & Distribuição": cabeçalho, quatro cartões, abas com filtro e "Como publicar".
import { CloudUpload, HelpCircle, RefreshCw } from "lucide-react";
import { useState, type ReactNode } from "react";
import { Btn, Modal, Page, inputClass } from "@/components/imobgrowth/app/ui";
import { cn } from "@/lib/utils";
import { Chips, Kpi } from "../parts";

export type VersionKpi = { label: string; value: string | number; hint?: string; color?: string };

/** O texto tem o termo buscado, sem diferenciar acento nem maiúscula. */
export function matches(term: string, ...fields: (string | null | undefined)[]) {
  const plain = (v: string) => v.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
  return !term.trim() || plain(fields.filter(Boolean).join(" ")).includes(plain(term.trim()));
}

export function VersionsShell({
  title, subtitle, syncedAt, refreshing, onRefresh, onPublish, publishBlocked, help, kpis, tabs, tab, onTab, search, onSearch, children,
}: {
  title: string;
  subtitle: string;
  /** `dataUpdatedAt` da consulta principal; 0 enquanto não chegou nada. */
  syncedAt: number;
  refreshing: boolean;
  onRefresh: () => void;
  onPublish: () => void;
  /** Por que não dá para publicar; vazio libera o botão. */
  publishBlocked?: string;
  /** Passo a passo do "Como publicar". */
  help: ReactNode;
  kpis: VersionKpi[];
  tabs: Record<string, string>;
  tab: string;
  onTab: (key: string) => void;
  search: string;
  onSearch: (value: string) => void;
  children: ReactNode;
}) {
  const [helpOpen, setHelpOpen] = useState(false);
  return (
    <Page
      title={title}
      subtitle={subtitle}
      actions={
        <>
          {syncedAt > 0 && (
            <span className="inline-flex items-center gap-1.5 self-center rounded-full border border-emerald-500/40 px-2.5 py-1 text-xs font-semibold text-emerald-500 tabular-nums">
              <span className="size-1.5 rounded-full bg-emerald-500" /> Auto-sync · {new Date(syncedAt).toLocaleTimeString("pt-BR")}
            </span>
          )}
          <Btn disabled={!!publishBlocked} title={publishBlocked} onClick={onPublish}>
            <CloudUpload className="size-4" /> Publicar versão
          </Btn>
          <Btn variant="ghost" onClick={() => setHelpOpen(true)}>
            <HelpCircle className="size-4" /> Como publicar
          </Btn>
          <Btn variant="ghost" aria-label="Atualizar" title="Atualizar" onClick={onRefresh}>
            <RefreshCw className={cn("size-4", refreshing && "animate-spin motion-reduce:animate-none")} />
          </Btn>
        </>
      }
    >
      {publishBlocked && <p className="text-sm text-amber-500">{publishBlocked}</p>}
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        {kpis.map((k) => <Kpi key={k.label} {...k} />)}
      </div>
      <div className="flex flex-wrap items-center justify-between gap-3">
        <Chips options={tabs} value={tab} onChange={onTab} />
        <input className={cn(inputClass, "sm:max-w-xs")} type="search" aria-label="Filtrar" placeholder="Filtrar por restaurante, versão ou aparelho"
          value={search} onChange={(e) => onSearch(e.target.value)} />
      </div>
      {children}
      <Modal open={helpOpen} onClose={() => setHelpOpen(false)} title="Como publicar" wide>
        <div className="space-y-2 text-sm text-muted-foreground">{help}</div>
      </Modal>
    </Page>
  );
}
