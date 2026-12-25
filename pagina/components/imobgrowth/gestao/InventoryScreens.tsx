"use client";

// Investimentos & Compras e Estoque de Insumos (mesma consulta `platform_inventory:overview`).
import { useQuery } from "@tanstack/react-query";
import { useState } from "react";
import { mutate, query } from "@/lib/imob-app/api";
import { useAction } from "@/lib/imob-app/queries";
import { toField, toNumber } from "@/lib/imob-gestao/business";
import { INFRA_KEY } from "@/lib/imob-gestao/queries";
import { money } from "@/lib/imob-gestao/tenants";
import { Btn, Card, Empty, Field, Modal, Page, Pill, QueryState, inputClass } from "../app/ui";
import { Kpi } from "./parts";

type Item = {
  _id?: string; id?: string; nome?: string; unidade?: string; quantidade_atual?: number; estoque_minimo?: number;
  custo_unitario?: number; kit_por_produto?: number; fornecedor?: string; link_recompra?: string; essencial?: boolean;
};
type Investment = {
  _id?: string; id?: string; nome?: string; tipo?: string; quantidade?: number; custo_unitario?: number; valor_total?: number;
  fornecedor?: string; item_nome?: string; data_compra?: string; observacoes?: string; link_produto?: string;
};
type Overview = {
  items?: Item[]; investments?: Investment[];
  summary?: { totalInvestido?: number; valorEmEstoque?: number; custoUnitarioKit?: number; kitsDisponiveis?: number; itensCriticos?: number };
};

const useInventory = () =>
  useQuery({
    queryKey: ["platform_inventory", INFRA_KEY],
    queryFn: () => query<Overview>("platform_inventory:overview", { platform: INFRA_KEY }),
    refetchInterval: 15_000,
  });

const idOf = (c: { _id?: string; id?: string }) => String(c._id ?? c.id ?? "");
const qty = (v: unknown) => toNumber(v).toLocaleString("pt-BR", { maximumFractionDigits: 2 });
const open = (url: string) => window.open(/^https?:\/\//.test(url) ? url : `https://${url}`, "_blank", "noopener");

export function InvestmentsScreen() {
  const q = useInventory();
  const { busy, run } = useAction();
  const s = q.data?.summary ?? {};
  const list = q.data?.investments ?? [];
  return (
    <Page title="ImobGrowth · Investimentos & Compras">
      <QueryState q={q} />
      {q.data && (
        <>
          <div className="grid gap-3 md:grid-cols-3">
            <Kpi label="Total Investido" value={money(toNumber(s.totalInvestido))} hint="Compras de materiais e lotes físicos" />
            <Kpi label="Custo Unitário do Kit" value={money(toNumber(s.custoUnitarioKit))} hint="Soma dos insumos essenciais por unidade" />
            <Kpi label="Valor em Estoque" value={money(toNumber(s.valorEmEstoque))} hint={`${s.kitsDisponiveis ?? 0} kit(s) completo(s) disponível(is)`} />
          </div>
          <Card className="space-y-2">
            <h2 className="font-bold">Compras, Investimentos & Baixas ({list.length})</h2>
            {list.length === 0 && <Empty>Nenhuma compra ou investimento físico lançado para ImobGrowth ainda. Peça ao Tri para cadastrar.</Empty>}
            {list.map((inv) => {
              const tipo = inv.tipo || "compra";
              const out = tipo === "baixa";
              return (
                <div key={idOf(inv)} className="flex flex-wrap items-center gap-3 border-t border-border pt-2">
                  <Pill color={out ? "#F59E0B" : tipo === "investimento" ? "#38BDF8" : "#10B981"}>{tipo.toUpperCase()}</Pill>
                  <div className="min-w-0 flex-1">
                    <div className="text-sm font-semibold">{inv.nome || "-"}</div>
                    <div className="text-xs text-muted-foreground">
                      {[
                        inv.data_compra?.split("T")[0],
                        `${qty(inv.quantidade)} un (${money(toNumber(inv.custo_unitario))}/un)`,
                        inv.fornecedor,
                        inv.item_nome && `Estoque: ${inv.item_nome}`,
                        inv.observacoes,
                      ].filter(Boolean).join(" · ")}
                    </div>
                  </div>
                  <b className="text-sm">{out ? "-" : ""}{money(toNumber(inv.valor_total))}</b>
                  {inv.link_produto && <Btn variant="ghost" onClick={() => open(inv.link_produto!)}>Abrir link</Btn>}
                  <Btn variant="danger" disabled={busy}
                    onClick={() => window.confirm(`Excluir lançamento?\n\nRemover "${inv.nome}"? Se for uma compra ou baixa vinculada a insumo, o saldo do estoque será revertido.`)
                      && void run(() => mutate("platform_inventory:deleteInvestment", { investmentId: idOf(inv), revertStock: true }), "Lançamento excluído.")}>
                    Excluir
                  </Btn>
                </div>
              );
            })}
          </Card>
        </>
      )}
    </Page>
  );
}

export function StockScreen() {
  const q = useInventory();
  const [editing, setEditing] = useState<Item | null>(null);
  const { busy, run } = useAction();
  const s = q.data?.summary ?? {};
  const items = q.data?.items ?? [];
  const critical = s.itensCriticos ?? 0;
  return (
    <Page title="ImobGrowth · Estoque de Insumos">
      <QueryState q={q} />
      {q.data && (
        <>
          <div className="grid gap-3 md:grid-cols-3">
            <Kpi label="Kits Montáveis Prontos" value={`${s.kitsDisponiveis ?? 0} un`} hint="Limitado pelo insumo essencial de menor saldo" color={s.kitsDisponiveis ? "#10B981" : "#EF4444"} />
            <Kpi label="Custo por Kit Montado" value={money(toNumber(s.custoUnitarioKit))} hint="Soma do custo unitário dos itens essenciais" />
            <Kpi label="Alertas de Reposição" value={critical} hint={critical ? "Insumos abaixo do estoque mínimo!" : "Todos os insumos com estoque saudável"} color={critical ? "#EF4444" : "#10B981"} />
          </div>
          <Card className="space-y-2">
            <h2 className="font-bold">Insumos & Materiais Essenciais ({items.length})</h2>
            {items.length === 0 && <Empty>Nenhum insumo cadastrado ainda. Peça ao Tri para cadastrar um insumo ou registrar uma compra.</Empty>}
            {items.map((it) => {
              const low = toNumber(it.quantidade_atual) <= toNumber(it.estoque_minimo);
              const un = it.unidade || "un";
              return (
                <div key={idOf(it)} className="flex flex-wrap items-center gap-3 border-t border-border pt-2">
                  <div className="min-w-0 flex-1">
                    <div className="flex flex-wrap items-center gap-2 text-sm font-semibold">
                      {it.nome || "-"}
                      {low && <Pill color="#EF4444">REPOR ESTOQUE</Pill>}
                      {it.essencial !== false && toNumber(it.kit_por_produto) > 0 && <Pill color="#38BDF8">{qty(it.kit_por_produto)} {un}/kit</Pill>}
                    </div>
                    <div className="text-xs text-muted-foreground">
                      {[`Mínimo: ${qty(it.estoque_minimo)} ${un}`, `Custo: ${money(toNumber(it.custo_unitario))}/${un}`, it.fornecedor].filter(Boolean).join(" · ")}
                    </div>
                  </div>
                  <b className={low ? "text-sm text-red-500" : "text-sm text-emerald-500"}>{qty(it.quantidade_atual)} {un}</b>
                  {it.link_recompra && <Btn variant="ghost" onClick={() => open(it.link_recompra!)}>Recomprar</Btn>}
                  <Btn variant="ghost" onClick={() => setEditing(it)}>Editar</Btn>
                  <Btn variant="danger" disabled={busy}
                    onClick={() => window.confirm(`Excluir insumo?\n\nRemover "${it.nome}" do controle de estoque?`)
                      && void run(() => mutate("platform_inventory:deleteItem", { itemId: idOf(it) }), "Insumo excluído.")}>
                    Excluir
                  </Btn>
                </div>
              );
            })}
          </Card>
        </>
      )}
      {editing && <ItemModal item={editing} onClose={() => setEditing(null)} />}
    </Page>
  );
}

function ItemModal({ item, onClose }: { item: Item; onClose: () => void }) {
  const [f, setF] = useState({
    nome: item.nome ?? "", unidade: item.unidade ?? "un", quantidadeAtual: toField(item.quantidade_atual),
    estoqueMinimo: toField(item.estoque_minimo), custoUnitario: toField(item.custo_unitario), kitPorProduto: toField(item.kit_por_produto),
    fornecedor: item.fornecedor ?? "Mercado Livre", linkRecompra: item.link_recompra ?? "",
  });
  const [essencial, setEssencial] = useState(item.essencial !== false);
  const { busy, run } = useAction();

  const save = async (e: React.FormEvent) => {
    e.preventDefault();
    const ok = await run(async () => {
      await mutate("platform_inventory:upsertItem", {
        itemId: idOf(item), platform: INFRA_KEY, nome: f.nome.trim(), unidade: f.unidade.trim() || "un",
        quantidadeAtual: toNumber(f.quantidadeAtual), estoqueMinimo: toNumber(f.estoqueMinimo),
        custoUnitario: toNumber(f.custoUnitario), kitPorProduto: toNumber(f.kitPorProduto),
        fornecedor: f.fornecedor.trim(), linkRecompra: f.linkRecompra.trim(), essencial,
      });
      return true;
    }, "Insumo salvo.");
    if (ok) onClose();
  };

  const input = (label: string, k: keyof typeof f, numeric = false) => (
    <Field label={label}>
      <input className={inputClass} required={k === "nome"} inputMode={numeric ? "decimal" : undefined} value={f[k]} onChange={(e) => setF({ ...f, [k]: e.target.value })} />
    </Field>
  );

  return (
    <Modal open onClose={onClose} title="Editar Insumo" wide>
      <form className="space-y-3" onSubmit={save}>
        {input("Nome do material / insumo *", "nome")}
        <div className="grid gap-3 sm:grid-cols-3">
          {input("Saldo atual", "quantidadeAtual", true)}
          {input("Estoque mínimo", "estoqueMinimo", true)}
          {input("Unidade", "unidade")}
        </div>
        <div className="grid gap-3 sm:grid-cols-2">
          {input("Custo unitário (R$)", "custoUnitario", true)}
          {input("Qtd usada por kit (0 se avulso)", "kitPorProduto", true)}
        </div>
        {input("Fornecedor padrão", "fornecedor")}
        {input("Link de recompra (Mercado Livre, etc.)", "linkRecompra")}
        <label className="flex cursor-pointer items-center gap-2 text-sm">
          <input type="checkbox" className="size-4" checked={essencial} onChange={(e) => setEssencial(e.target.checked)} /> Insumo essencial do kit montado
        </label>
        <Btn type="submit" loading={busy}>Salvar</Btn>
      </form>
    </Modal>
  );
}
