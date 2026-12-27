"use client";

// "Dados do negócio": cópia dos dados do FitFlow como contexto da infraestrutura.
import { useQuery, useQueryClient } from "@tanstack/react-query";
import { useState } from "react";
import { mutate, query } from "@/lib/imob-app/api";
import { DATASETS, FIELDS } from "@/lib/gestao/data-labels";
import { list, obj, str, type FieldDef, type Obj } from "@/lib/gestao/mapping";
import { Btn, Modal, QueryState, Select } from "@/components/imobgrowth/app/ui";
import { FieldsModal, useSave } from "./mapping-parts";

const VALUES: Record<string, string> = { in: "Recebida", out: "Enviada", active: "Ativo", inactive: "Inativo", paid: "Pago", pending: "Pendente", late: "Atrasado", cancelled: "Cancelado" };
const CENTS = ["expected_amount", "paid_amount", "monthly_amount", "final_amount", "amount"];
const EVENTS: Record<string, string> = { imported: "Importado", changed: "Alteração observada", removed: "Removido na origem" };
const MEMORY: FieldDef[] = [["title", "Título"], ["content", "Regra ou conhecimento confirmado", "long"], ["evidence", "Origem e evidência", "long"]];

function show(key: string, v: unknown) {
  if (v === null || v === undefined) return "Não informado";
  if (typeof v === "boolean") return v ? "Sim" : "Não";
  if (Array.isArray(v)) return v.join(", ");
  if ((key.endsWith("_cents") || CENTS.includes(key)) && Number.isFinite(Number(v))) return (Number(v) / 100).toLocaleString("pt-BR", { style: "currency", currency: "BRL" });
  return VALUES[String(v)] ?? String(v);
}

export function BusinessDataModal({ infrastructureId, name, onClose }: { infrastructureId: string; name: string; onClose: () => void }) {
  const args = { infrastructure_id: infrastructureId };
  const client = useQueryClient();
  const { busy, save } = useSave();
  const [code, setCode] = useState("");
  const [dataset, setDataset] = useState("");
  const [after, setAfter] = useState("");
  const [memory, setMemory] = useState(false);
  const q = useQuery({ queryKey: ["infraData", infrastructureId], queryFn: () => query<Obj>("alinhamento:getInfrastructureData", args), refetchInterval: 15_000 });
  const connection = q.data?.connection ? obj(q.data.connection) : null;
  const authorized = !!connection && connection.authorized !== false;
  const records = useQuery({
    queryKey: ["infraRecords", infrastructureId, dataset, after],
    queryFn: () => query<Obj>("alinhamento:listInfrastructureRecords", { ...args, dataset, ...(after ? { after } : {}) }),
    enabled: authorized && !!dataset,
  });
  const datasets = list(q.data?.datasets);
  const label = (id: unknown) => DATASETS[str(id)] ?? str(id);
  const count = (d: Obj) => (d.available === false ? "fonte indisponível" : String(list(q.data?.counts).find((c) => c.dataset === d.id)?.count ?? 0));
  const call = (path: string, extra: Obj = {}) =>
    save(async () => {
      const result = await mutate<Obj>(`alinhamento:${path}`, { ...args, ...extra });
      if (result?.code) setCode(str(result.code));
      await client.invalidateQueries({ queryKey: ["infraData", infrastructureId] });
    }, "Feito.");

  return (
    <Modal open onClose={onClose} title={`Dados do negócio · ${name}`} wide>
      <div className="space-y-3 text-sm">
        <p className="text-muted-foreground">FitFlow → base de contexto da infraestrutura. Dados por CT, sem ativar IA ou alterar o financeiro.</p>
        <QueryState q={q} />
        {q.data && !connection && (
          <>
            <p>Gere o código e autorize no FitFlow: Operação → Configurações → Dados e infraestrutura. Ele vale por 15 minutos.</p>
            <Btn loading={busy} onClick={() => void call("requestInfrastructureConnection")}>Gerar código</Btn>
            {code && <p className="select-all font-mono text-lg">{code}</p>}
          </>
        )}
        {connection && (
          <>
            <p>CT: {str(connection.organizationName)}</p>
            <p>Último ciclo concluído: {str(connection.lastSyncAt) || "Primeira importação em andamento"}</p>
            {!!connection.syncing && <p>Importação em andamento, por lotes.</p>}
            {!!connection.lastError && <p className="text-red-500">{str(connection.lastError)}</p>}
            <div className="flex flex-wrap gap-2">
              <Btn variant="ghost" loading={busy} onClick={() => void call("syncInfrastructureData")}>Sincronizar agora</Btn>
              <Btn variant="danger" disabled={busy}
                onClick={() => window.confirm("Desconectar e excluir a cópia dos dados desta infraestrutura? Os registros originais continuam no FitFlow.") && void call("disconnectInfrastructureData")}>
                Desconectar
              </Btn>
            </div>
            <ul>{datasets.map((d) => <li key={str(d.id)}>{label(d.id)}: {count(d)}</li>)}</ul>
            <Select aria-label="Fonte" placeholder="Ver registros de…" options={Object.fromEntries(datasets.map((d) => [str(d.id), label(d.id)]))}
              value={dataset} onChange={(e) => { setDataset(e.target.value); setAfter(""); }} />
            {dataset && <QueryState q={records} />}
            {dataset && records.data && !list(records.data.records).length && <p>Nenhum registro disponível nesta fonte.</p>}
            {dataset && list(records.data?.records).map((row, i) => {
              const data = obj(row.data);
              const title = ["name", "title", "member_name", "contact_name", "reference_month", "display_body", "body"].map((k) => str(data[k])).find(Boolean) ?? "Registro";
              return (
                <details key={str(row.id) || i} className="border-t border-border pt-1">
                  <summary className="cursor-pointer truncate">{title}</summary>
                  {Object.entries(data).filter(([k]) => FIELDS[k] && k !== "id" && !k.endsWith("_id")).map(([k, v]) => <p key={k} className="pl-3">{FIELDS[k]}: {show(k, v)}</p>)}
                </details>
              );
            })}
            {!!records.data?.next && <Btn variant="ghost" onClick={() => setAfter(str(records.data?.next))}>Próxima página</Btn>}
            <div className="flex items-center justify-between gap-2 pt-2">
              <h3 className="font-bold">Memória do negócio · informações conferidas</h3>
              <Btn variant="ghost" onClick={() => setMemory(true)}>Registrar</Btn>
            </div>
            {list(q.data?.memory).map((fact, i) => (
              <p key={i} className="whitespace-pre-wrap"><b>{str(fact.title)}</b>{"\n"}{str(fact.content)}{"\n"}
                <span className="text-muted-foreground">Origem: {str(fact.evidence)} · Conferido por: {str(fact.approved_by)}</span></p>
            ))}
            <h3 className="font-bold">Histórico do processo · últimas 30 observações</h3>
            <p className="text-muted-foreground">A importação registra o que já existia. Mudanças mostram quando foram observadas; não são datas históricas reconstruídas.</p>
            {list(q.data?.events).map((e, i) => (
              <p key={i}>
                {label(e.dataset)} · {EVENTS[str(e.kind)] ?? str(e.kind)} · {str(e.observed_at).slice(0, 10)}
                {e.kind === "changed" && ` · ${str(e.previous_status) || "—"} → ${str(e.current_status) || "—"}`}
              </p>
            ))}
          </>
        )}
      </div>
      {memory && (
        <FieldsModal title="Registrar memória do negócio" fields={MEMORY} value={{}} onClose={() => setMemory(false)}
          onSave={async (v) => {
            if (str(v.title).trim() && str(v.content).trim() && str(v.evidence).trim()) return call("saveInfrastructureMemory", v);
            window.alert("Preencha título, conteúdo e origem.");
            return false;
          }} />
      )}
    </Modal>
  );
}
