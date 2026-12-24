"use client";

import { useState } from "react";
import { mutate } from "@/lib/imob-app/api";
import { useAction, useTenant } from "@/lib/imob-app/queries";
import { Btn, Card, Empty, Field, Page, Select } from "./ui";

// Mesmos cabeçalhos que o servidor reconhece (servidor/src/imobgrowth/import.js).
const KINDS = {
  leads: {
    label: "Clientes e leads",
    action: "imob:importLeads",
    template: "nome;telefone;email;observacoes\nMaria Souza;(85) 99999-0000;maria@exemplo.com;Procura 3 quartos",
  },
  properties: {
    label: "Imóveis",
    action: "imob:importProperties",
    template:
      "titulo;finalidade;tipo;preco;bairro;cidade;estado;quartos;suites;banheiros;vagas;area;descricao;fotos\n" +
      "Apartamento no Centro;venda;apartamento;450.000,00;Centro;Fortaleza;CE;3;1;2;1;90;Perto de tudo;",
  },
};
type Kind = keyof typeof KINDS;
type Row = Record<string, string>;
type Result = { imported: number; skipped: { line: number; reason: string }[] };
const BATCH = 200;

const header = (v: string) => v.normalize("NFD").replace(/[\u0300-\u036f]/g, "").trim().toLowerCase();

/** CSV com aspas; o separador (; , ou tab) é o que mais aparece no cabeçalho. */
function parseCsv(text: string): Row[] {
  const clean = text.replace(/^\uFEFF/, "");
  const head = clean.split(/\r?\n/, 1)[0];
  const sep = [";", ",", "\t"].sort((a, b) => head.split(b).length - head.split(a).length)[0];
  const lines: string[][] = [];
  let line: string[] = [];
  let cell = "";
  let quoted = false;
  for (let i = 0; i < clean.length; i++) {
    const c = clean[i];
    if (quoted) {
      if (c !== '"') cell += c;
      else if (clean[i + 1] === '"') { cell += '"'; i++; }
      else quoted = false;
    } else if (c === '"' && !cell) quoted = true;
    else if (c === sep) { line.push(cell); cell = ""; }
    else if (c === "\n") { line.push(cell); lines.push(line); line = []; cell = ""; }
    else if (c !== "\r") cell += c;
  }
  if (cell || line.length) { line.push(cell); lines.push(line); }
  const [names, ...rest] = lines;
  if (!names) return [];
  const keys = names.map(header);
  return rest
    .filter((l) => l.some((v) => v.trim()))
    .map((l) => Object.fromEntries(keys.map((k, i) => [k, (l[i] ?? "").trim()])));
}

/** O Excel em português costuma salvar CSV em Windows-1252, não em UTF-8. */
async function readText(file: File) {
  const bytes = await file.arrayBuffer();
  try {
    return new TextDecoder("utf-8", { fatal: true }).decode(bytes);
  } catch {
    return new TextDecoder("windows-1252").decode(bytes);
  }
}

export default function ImportScreen() {
  const manager = !!useTenant().data?.isManager;
  const { busy, run } = useAction();
  const [kind, setKind] = useState<Kind>("leads");
  const [rows, setRows] = useState<Row[]>([]);
  const [result, setResult] = useState<Result | null>(null);
  if (!manager) return <Page title="Importar planilha"><Empty>Só o gestor da imobiliária importa dados.</Empty></Page>;

  async function send() {
    const total: Result = { imported: 0, skipped: [] };
    await run(async () => {
      for (let offset = 0; offset < rows.length; offset += BATCH) {
        const out = await mutate<Result>(KINDS[kind].action, { rows: rows.slice(offset, offset + BATCH), offset });
        total.imported += out.imported;
        total.skipped.push(...out.skipped);
        setResult({ ...total });
      }
      setRows([]);
    });
  }

  return (
    <Page title="Importar planilha" subtitle="Traga clientes e imóveis do sistema antigo">
      <Card className="max-w-xl space-y-3">
        <Field label="O que importar">
          <Select value={kind} options={{ leads: KINDS.leads.label, properties: KINDS.properties.label }}
            onChange={(e) => { setKind(e.target.value as Kind); setRows([]); setResult(null); }} />
        </Field>
        <a className="block text-sm font-semibold text-primary" download={`modelo-${kind}.csv`}
          href={`data:text/csv;charset=utf-8,${encodeURIComponent(`\uFEFF${KINDS[kind].template}\n`)}`}>
          Baixar modelo CSV
        </a>
        <input key={kind} type="file" accept=".csv,text/csv" className="block w-full text-sm" disabled={busy}
          onChange={async (e) => {
            const file = e.target.files?.[0];
            setResult(null);
            setRows(file ? parseCsv(await readText(file)) : []);
          }} />
        <p className="text-xs text-muted-foreground">
          {kind === "leads"
            ? "Cada linha precisa de telefone ou e-mail. Contato já cadastrado é pulado, e ninguém recebe notificação."
            : "Os imóveis importados entram no site na hora (use a coluna situacao = oculto para segurar). Títulos repetidos são pulados."}
        </p>
        <Btn loading={busy} disabled={!rows.length} onClick={() => void send()}>
          {rows.length ? `Importar ${rows.length} linha(s)` : "Escolha um arquivo"}
        </Btn>
      </Card>
      {result && (
        <Card className="max-w-xl space-y-2 text-sm">
          <p className="font-semibold">{result.imported} importado(s), {result.skipped.length} pulado(s)</p>
          <div className="max-h-72 overflow-y-auto">
            {result.skipped.map((s) => <p key={s.line} className="text-muted-foreground">Linha {s.line}: {s.reason}</p>)}
          </div>
        </Card>
      )}
    </Page>
  );
}
