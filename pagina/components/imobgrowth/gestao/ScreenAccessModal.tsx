"use client";

// Editor de telas do app do corretor (padrão do cliente ou ajuste de um usuário). O backend decide a camada pelo cargo.
import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { rest } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { Btn, Modal, QueryState } from "../app/ui";

/** Espelho de kScreenCatalog['imobgrowth'] (frontend/lib/core/screens/screen_catalog.dart). */
const CATALOG: Record<string, [string, string][]> = {
  Geral: [["indicadores", "Indicadores"], ["notificacoes", "Notificações"]],
  Atendimentos: [["atendimentos", "Atendimentos"], ["agenda", "Agenda"], ["clientes", "Clientes"], ["transferir", "Transferir leads"], ["whatsapp", "WhatsApp"]],
  "Imóveis": [["imoveis", "Imóveis"], ["comunidade", "Comunidade"]],
  "Gestão": [
    ["gestao.painel", "Painel"], ["gestao.contratos", "Contratos"], ["gestao.cobrancas", "Cobranças"], ["gestao.repasses", "Repasses"],
    ["gestao.financeiro", "Financeiro"], ["gestao.regua", "Régua de cobrança"], ["gestao.reajustes", "Reajustes"], ["gestao.dre", "DRE"],
    ["gestao.conciliacao", "Conciliação"], ["gestao.fiscal", "Fiscal"], ["gestao.checklists", "Checklists"],
  ],
  Mais: [["site", "Meu site"], ["blog", "Blog e medição"], ["suporte", "Suporte"], ["equipe", "Equipe"], ["plano", "Meu plano"], ["configuracoes", "Configurações"]],
};

export type ScreenTarget = { title: string; orgSlug: string; userEmail: string };
type Config = { hidden: string[]; other: string[]; layer: string; custom: boolean };

export function ScreenAccessModal({ target, onClose }: { target: ScreenTarget; onClose: () => void }) {
  const { orgSlug, userEmail } = target;
  const q = useQuery({
    queryKey: ["screens", orgSlug, userEmail],
    queryFn: () => rest<Config>("GET", `/api/screens/config?${new URLSearchParams({ app: "imobgrowth", orgSlug, userEmail })}`),
  });
  return (
    <Modal open onClose={onClose} title={target.title}>
      <QueryState q={q} />
      {q.data && <Editor config={q.data} target={target} onClose={onClose} />}
    </Modal>
  );
}

function Editor({ config, target, onClose }: { config: Config; target: ScreenTarget; onClose: () => void }) {
  const [hidden, setHidden] = useState(() => new Set(config.hidden));
  const { busy, run } = useAction();
  const manager = config.layer === "manager";
  const forUser = !!target.userEmail;

  /** `inherit` apaga o ajuste e volta ao padrão. */
  const save = async (inherit = false) => {
    const ok = await run(async () => {
      await rest("PUT", "/api/screens/config", {
        app: "imobgrowth", orgSlug: target.orgSlug, userEmail: target.userEmail, hidden: inherit ? null : [...hidden],
      });
      return true;
    }, "Telas salvas. Vale no próximo acesso do usuário.");
    if (ok) onClose();
  };

  return (
    <div className="space-y-3">
      <p className="text-sm text-muted-foreground">
        {!forUser ? "Padrão de todos os usuários deste cliente." : config.custom ? "Este usuário tem um ajuste próprio." : "Este usuário segue o padrão do cliente."}
      </p>
      {Object.entries(CATALOG).map(([group, screens]) => (
        <div key={group}>
          <div className="text-xs font-bold uppercase text-muted-foreground">{group}</div>
          {screens.map(([key, label]) => {
            const other = config.other.includes(key);
            // O gestor não religa o que o suporte desligou.
            const locked = manager && other;
            return (
              <label key={key} className="flex items-center justify-between gap-2 py-1 text-sm">
                <span>
                  {label}
                  {other && <span className="ml-2 text-xs text-muted-foreground">Desligada pelo {manager ? "suporte" : "gestor"}</span>}
                </span>
                <input type="checkbox" className="size-4 accent-[var(--primary)]" disabled={locked} checked={!locked && !hidden.has(key)}
                  onChange={(e) => {
                    const next = new Set(hidden);
                    if (e.target.checked) next.delete(key);
                    else next.add(key);
                    setHidden(next);
                  }} />
              </label>
            );
          })}
        </div>
      ))}
      <div className="flex justify-between gap-2">
        {forUser && config.custom ? <Btn variant="ghost" disabled={busy} onClick={() => void save(true)}>Usar o padrão</Btn> : <span />}
        <Btn loading={busy} onClick={() => void save()}>Salvar</Btn>
      </div>
    </div>
  );
}
