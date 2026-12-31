"use client";

// Funcionários, login de cada um e permissões no PDV.
import { useState } from "react";
import { Btn, Modal, Page, Pill } from "@/components/imobgrowth/app/ui";
import { action, mutate } from "@/lib/restaurante/api";
import { Crud, FormModal, toValues, useAction, type FieldDef } from "./kit";

type Employee = {
  _id: string; nome: string; cargo: string; ativo: boolean; hasAccount?: boolean;
  username?: string | null; permissions?: string[] | null;
  /** Login de quem está usando o painel ou do dono: a tela não o altera. */
  protectedAccount?: boolean;
};

const KEPT_ACCESS = "o login continua ativo, com o mesmo acesso";

const CARGOS = { "Garçom": "Garçom", Caixa: "Caixa", Cozinha: "Cozinha", Gerente: "Gerente (acesso total)" };
const FIELDS: FieldDef[] = [
  { key: "nome", label: "Nome", required: true },
  { key: "cargo", label: "Cargo", type: "select", required: true, options: CARGOS },
];
const LOGIN_FIELDS: FieldDef[] = [
  { key: "username", label: "Usuário", required: true },
  { key: "password", label: "Senha provisória (mín. 6)", type: "password", required: true },
];
const PASSWORD_FIELDS: FieldDef[] = [{ key: "newPassword", label: "Nova senha provisória (mín. 6)", type: "password", required: true, full: true }];

// Mesmas chaves do servidor (grill/employee_access.js).
const PERMISSIONS: [string, [string, string][]][] = [
  ["Vendas", [["Caixa", "Caixa"], ["Mesas", "Mesas"], ["Comandas", "Comandas"], ["DarDesconto", "Dar desconto (menos garçom e cozinha)"]]],
  ["Produtos", [["Categorias", "Categorias"], ["Variacoes", "Variações"], ["Opcoes", "Opções"], ["Produtos", "Produtos"], ["PrecosLote", "Preços em lote"]]],
  ["Financeiro", [["AcertoGarcons", "Acerto de garçons"], ["Contas", "Contas"], ["CategoriasFin", "Categorias financeiras"], ["Lancamentos", "Lançamentos"], ["Fornecedores", "Fornecedores"], ["FrentesCaixa","Frentes de caixa"], ["FormasPagamento", "Formas de pagamento"], ["MetodosPagamento", "Métodos de pagamento"]]],
  ["Relatórios", [["RelFluxoCaixa", "Fluxo de caixa"], ["RelItensVendidos", "Itens vendidos"], ["RelVendasPagamento", "Vendas por pagamento"], ["RelVendasPeriodo", "Vendas por período"]]],
  ["Loja", [["Configuracoes", "Configurações"], ["DadosLoja", "Dados da loja"], ["DadosFiscais", "Dados fiscais"], ["MesasCadastro", "Cadastro de mesas"], ["MotivosCancelamento", "Motivos de cancelamento"], ["StatusVenda", "Status das vendas"], ["Turnos", "Turnos"], ["CanaisVenda", "Canais de venda"], ["Garcons", "Garçons"], ["Usuarios", "Usuários"]]],
];

// O que cada cargo abre no PDV sem personalização (GrillAccess.CanAccessModule no desktop).
function defaultKeys(cargo: string): string[] {
  const c = cargo.toLowerCase();
  if (c.includes("gerente")) return PERMISSIONS.flatMap(([, items]) => items.map(([key]) => key));
  if (c.includes("caixa")) return ["Caixa", "Mesas", "Comandas", "Delivery", "Clientes"];
  if (c.includes("cozinha") || c.includes("churrasqueiro")) return ["Mesas", "Delivery"];
  return ["Mesas", "Comandas", "Delivery", "Clientes"];
}

function Permissions({ employee, onClose }: { employee: Employee; onClose: () => void }) {
  const { busy, run } = useAction();
  const [keys, setKeys] = useState(() => new Set(employee.permissions ?? defaultKeys(employee.cargo)));
  const toggle = (key: string) => setKeys((set) => {
    const next = new Set(set);
    if (!next.delete(key)) next.add(key);
    return next;
  });
  const save = async (permissions: string[] | null) => {
    if (await run(() => mutate("grill:setEmployeePermissions", { employeeId: employee._id, permissions }))) onClose();
  };
  return (
    <Modal open wide onClose={onClose} title={`Permissões no PDV · ${employee.nome}`}>
      <p className="text-sm text-muted-foreground">
        {employee.permissions ? "Permissões personalizadas." : "Hoje vale o padrão do cargo."} Gerente sempre tem acesso total.
      </p>
      <div className="grid gap-4 sm:grid-cols-2">
        {PERMISSIONS.map(([group, items]) => (
          <div key={group} className="space-y-1">
            <p className="text-xs font-semibold text-muted-foreground">{group}</p>
            {items.map(([key, label]) => (
              <label key={key} className="flex items-center gap-2 text-sm">
                <input type="checkbox" checked={keys.has(key)} onChange={() => toggle(key)} />{label}
              </label>
            ))}
          </div>
        ))}
      </div>
      {keys.size === 0 && <p className="text-sm text-red-500">Marque ao menos um acesso, ou use o padrão do cargo.</p>}
      <div className="flex justify-end gap-2">
        <Btn variant="ghost" onClick={() => save(null)} disabled={busy}>Usar o padrão do cargo</Btn>
        <Btn loading={busy} disabled={keys.size === 0} onClick={() => save([...keys])}>Salvar</Btn>
      </div>
    </Modal>
  );
}

export default function EquipeScreen() {
  const { run } = useAction();
  const [login, setLogin] = useState<Employee | null>(null);
  const [permissions, setPermissions] = useState<Employee | null>(null);
  return (
    <Page title="Equipe" subtitle="Quem trabalha no restaurante e como cada um entra">
      <Crud<Employee>
        list="grill:getEmployees"
        addLabel="Novo funcionário"
        fields={FIELDS}
        columns={[
          { label: "Nome", render: (e) => e.nome },
          { label: "Cargo", render: (e) => e.cargo },
          { label: "Login", render: (e) => (e.hasAccount ? e.username ?? "Criado" : "Sem login") },
          { label: "Situação", render: (e) => (e.ativo ? <Pill color="#22c55e">Ativo</Pill> : <Pill>Inativo</Pill>) },
        ]}
        name={(e) => (e.protectedAccount ? `${e.nome} (é a sua conta ou a do dono: ${KEPT_ACCESS})` : e.nome)}
        create={(v) => mutate("grill:createEmployee", v)}
        update={async (e, v) => {
          if (e.protectedAccount && v.cargo !== e.cargo
            && !window.confirm(`Esta é a sua conta ou a do dono: o cargo muda na ficha, mas ${KEPT_ACCESS}. Salvar mesmo assim?`)) {
            throw new Error("Nada foi alterado.");
          }
          return mutate("grill:editEmployee", { id: e._id, ...v });
        }}
        remove={(e) => mutate("grill:removeEmployee", { id: e._id })}
        actions={(e) => (
          <>
            <Btn variant="ghost" onClick={() => setLogin(e)}>{e.hasAccount ? "Nova senha" : "Criar login"}</Btn>
            {e.hasAccount && <Btn variant="ghost" onClick={() => setPermissions(e)}>Permissões</Btn>}
            <Btn variant="ghost" onClick={() => {
              if (e.protectedAccount && e.ativo
                && !window.confirm(`Esta é a sua conta ou a do dono: a ficha fica inativa, mas ${KEPT_ACCESS}. Continuar?`)) return;
              void run(() => mutate("grill:toggleEmployeeStatus", { id: e._id }));
            }}>{e.ativo ? "Desativar" : "Ativar"}</Btn>
          </>
        )}
      />
      {login && !login.hasAccount && (
        <FormModal title={`Login de ${login.nome}`} fields={LOGIN_FIELDS} initial={toValues(LOGIN_FIELDS)} onClose={() => setLogin(null)}
          onSave={(v) => run(() => action("adminAuth:createEmployeeAccount", { ...v, name: login.nome, cargo: login.cargo, employeeId: login._id }), "Login criado")} />
      )}
      {login?.hasAccount && (
        <FormModal title={`Senha de ${login.nome}`} fields={PASSWORD_FIELDS} initial={toValues(PASSWORD_FIELDS)} onClose={() => setLogin(null)}
          onSave={(v) => run(() => action("adminAuth:resetEmployeePassword", { employeeId: login._id, ...v }), "Senha redefinida")} />
      )}
      {permissions && <Permissions employee={permissions} onClose={() => setPermissions(null)} />}
    </Page>
  );
}
