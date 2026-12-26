"use client";

// Cartão "Sobre o app" (`alinhamento:getAppPerfil` / `saveAppPerfil`).
import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { useAln } from "@/lib/imob-gestao/queries";
import { appPerfilPrompt, mergeAppPerfil, parseAppPerfil } from "@/lib/imob-gestao/prompts/app-perfil";
import { money, useTenants, isPaying, fee } from "@/lib/imob-gestao/tenants";
import { AiButton } from "./AiTools";
import { cn } from "@/lib/utils";
import { Btn, Card, Field, Modal, Pill, QueryState, inputClass } from "../app/ui";

const ORIGINS: Record<string, string> = { proprio: "Sistema próprio", revenda: "Revendo de terceiros", configuro: "Configuro de terceiros" };
const STATUS: Record<string, [string, string]> = {
  ideia: ["Ideia", "#94A3B8"], construcao: ["Em construção", "#F59E0B"], piloto: ["Em teste (piloto)", "#38BDF8"],
  venda: ["À venda, sem pagantes", "#A78BFA"], operacao: ["Com clientes pagantes", "#10B981"], pausado: ["Pausado", "#EF4444"],
};
const PRICE: Record<string, string> = { cobro: "Já cobro", pretendo: "Penso em cobrar" };
const AUDIENCES = ["Corretor autônomo", "Imobiliária pequena", "Imobiliária média", "Imobiliária grande ou rede"];

type Perfil = {
  descricao?: string; origem?: string; fornecedor?: string; status?: string; proximoPasso?: string; precoSituacao?: string;
  precoImplantacao?: number | null; precoMensal?: number | null; publicos?: string[]; publicoDetalhe?: string;
  concorrentes?: string[]; diferencial?: string;
};

const value = (v?: number | null) => (typeof v === "number" ? String(v).replace(".", ",") : "");
/** Vazio = não respondido (null); "0" é uma resposta. */
const price = (v: string) => {
  const t = v.trim().replace(/\./g, "").replace(",", ".");
  return t && !Number.isNaN(Number(t)) ? Number(t) : null;
};

const APP_NAMES = { app: "App", web: "Web", sites: "Sites" };

export function AppProfileCard({ app }: { app: keyof typeof APP_NAMES }) {
  const q = useAln<Perfil>("getAppPerfil", { key: "imobgrowth", app });
  const [editing, setEditing] = useState(false);
  const paying = useTenants().data?.filter(isPaying);
  const d = q.data;
  const name = `ImobGrowth ${APP_NAMES[app]}`;
  const system = paying ? `Clientes pagantes do ImobGrowth: ${paying.length}. MRR: ${money(paying.reduce((s, t) => s + fee(t), 0))}.` : "";
  const status = STATUS[d?.status ?? ""];
  const origin = ORIGINS[d?.origem ?? ""] ?? "";
  const prices = [value(d?.precoImplantacao), value(d?.precoMensal)];
  const priceText = prices.some(Boolean)
    ? [`Implantação: ${prices[0] ? `R$ ${prices[0]}` : "não definida"}`, `Mensalidade: ${prices[1] ? `R$ ${prices[1]}` : "não definida"}`, PRICE[d?.precoSituacao ?? ""]].filter(Boolean).join(" · ")
    : "";
  const items: [string, string][] = [
    ["O que é o app?", d?.descricao ?? ""],
    ["É um sistema próprio ou de terceiros?", [origin, d?.fornecedor].filter(Boolean).join(" · ")],
    ["O que falta ou qual o próximo passo?", d?.proximoPasso ?? ""],
    ["Preço", priceText],
    ["Cliente-alvo", [(d?.publicos ?? []).join(", "), d?.publicoDetalhe].filter(Boolean).join(" · ")],
    ["Concorrentes", (d?.concorrentes ?? []).join("\n")],
    ["Por que escolher o seu?", d?.diferencial ?? ""],
  ];

  return (
    <Card>
      <details>
        <summary className="flex cursor-pointer items-center justify-between gap-2 font-bold">
          Sobre o app
          {d && <Pill color={status?.[1]}>{status?.[0] ?? "Status não definido"}</Pill>}
        </summary>
        <QueryState q={q} />
        {d && (
          <div className="mt-3 space-y-3">
            {items.map(([question, answer]) => (
              <div key={question}>
                <div className="text-xs text-muted-foreground">{question}</div>
                <div className="whitespace-pre-wrap text-sm font-semibold">{answer || "Não respondido"}</div>
              </div>
            ))}
            <div className="flex flex-wrap gap-2">
              <Btn onClick={() => setEditing(true)}>Editar</Btn>
              <AiButton title={`Prompt IA · ${name}`} allowReplace prompt={() => appPerfilPrompt(name, d as Record<string, unknown>, system)}
                onImport={async (text, replace) => {
                  await mutate("alinhamento:saveAppPerfil", { key: "imobgrowth", app, ...mergeAppPerfil(d as Record<string, unknown>, parseAppPerfil(text), replace) });
                  return "Ficha do app atualizada.";
                }} />
            </div>
          </div>
        )}
      </details>
      {editing && d && <Editor app={app} data={d} onClose={() => setEditing(false)} />}
    </Card>
  );
}

function Editor({ app, data, onClose }: { app: string; data: Perfil; onClose: () => void }) {
  const [f, setF] = useState({
    descricao: data.descricao ?? "", origem: data.origem ?? "", fornecedor: data.fornecedor ?? "", status: data.status ?? "",
    proximoPasso: data.proximoPasso ?? "", precoSituacao: data.precoSituacao ?? "", implantacao: value(data.precoImplantacao),
    mensal: value(data.precoMensal), publicos: data.publicos ?? [], publicoDetalhe: data.publicoDetalhe ?? "",
    concorrentes: (data.concorrentes ?? []).join("\n"), diferencial: data.diferencial ?? "",
  });
  const { busy, run } = useAction();
  const set = (patch: Partial<typeof f>) => setF((old) => ({ ...old, ...patch }));

  const save = async () => {
    const ok = await run(async () => {
      const { implantacao, mensal, concorrentes, ...rest } = f;
      await mutate("alinhamento:saveAppPerfil", {
        key: "imobgrowth", app, ...rest,
        precoImplantacao: price(implantacao), precoMensal: price(mensal),
        concorrentes: concorrentes.split("\n").map((l) => l.trim()).filter(Boolean).slice(0, 10),
      });
      return true;
    }, "Salvo.");
    if (ok) onClose();
  };

  const chips = (label: string, options: [string, string][], selected: (k: string) => boolean, pick: (k: string) => void) => (
    <div>
      <div className="mb-1 text-xs font-medium text-muted-foreground">{label}</div>
      <div className="flex flex-wrap gap-2">
        {options.map(([k, text]) => (
          <button key={k} type="button" aria-pressed={selected(k)} onClick={() => pick(k)}
            className={cn("cursor-pointer rounded-full border px-3 py-1 text-xs", selected(k) ? "border-primary bg-primary/15 font-semibold" : "border-border")}>
            {text}
          </button>
        ))}
      </div>
    </div>
  );
  const text = (label: string, k: "descricao" | "proximoPasso" | "publicoDetalhe" | "concorrentes" | "diferencial", rows: number, max?: number) => (
    <Field label={label}>
      <textarea className={inputClass} rows={rows} maxLength={max} value={f[k]} onChange={(e) => set({ [k]: e.target.value })} />
    </Field>
  );
  const input = (label: string, k: "fornecedor" | "implantacao" | "mensal") => (
    <Field label={label}>
      <input className={inputClass} maxLength={120} value={f[k]} onChange={(e) => set({ [k]: e.target.value })} />
    </Field>
  );

  return (
    <Modal open onClose={onClose} title="Sobre o app" wide>
      <div className="space-y-4">
        {text("O que é o app?", "descricao", 4, 1000)}
        {chips("Em que pé está?", Object.entries(STATUS).map(([k, v]) => [k, v[0]]), (k) => f.status === k, (k) => set({ status: k }))}
        {text("O que falta ou qual o próximo passo?", "proximoPasso", 2, 300)}
        {chips("É um sistema próprio ou de terceiros?", Object.entries(ORIGINS), (k) => f.origem === k, (k) => set({ origem: k }))}
        {(f.origem === "revenda" || f.origem === "configuro") && input("Qual sistema ou fornecedor?", "fornecedor")}
        {chips("Preço: quanto você cobra, ou pensa cobrar?", Object.entries(PRICE), (k) => f.precoSituacao === k, (k) => set({ precoSituacao: k }))}
        <div className="grid gap-3 sm:grid-cols-2">
          {input("Implantação (R$)", "implantacao")}
          {input("Mensalidade (R$)", "mensal")}
        </div>
        {chips("Cliente-alvo: qual é o foco?", [...new Set([...AUDIENCES, ...f.publicos])].map((p) => [p, p]), (k) => f.publicos.includes(k),
          (k) => set({ publicos: f.publicos.includes(k) ? f.publicos.filter((p) => p !== k) : [...f.publicos, k] }))}
        {text("Detalhe (porte, região, perfil)", "publicoDetalhe", 2, 500)}
        {text("Concorrentes · um por linha: nome, preço, ponto fraco (até 10)", "concorrentes", 4)}
        {text("Por que o cliente escolheria o seu?", "diferencial", 2, 500)}
        <Btn loading={busy} onClick={() => void save()}>Salvar</Btn>
      </div>
    </Modal>
  );
}
