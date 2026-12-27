"use client";

// Limpa anos da Odisseia da aba aberta. Reaproveita a importação com `replace`, que mantém as revisões de ciclo.
import { useState } from "react";
import { toast } from "sonner";
import { mutate } from "@/lib/imob-app/api";
import { parseOdisseia, YEARS } from "@/lib/gestao/prompts/odisseia";
import { str, type Obj } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { Btn, Modal } from "@/components/imobgrowth/app/ui";
import { download } from "./AiTools";
import { useSave } from "./mapping-parts";
import { P } from "@/lib/gestao/product";

/** `anos` é a saída de odisseiaExport: só os anos com conteúdo, no formato que "Importar" aceita. */
export function OdisseiaClear({ produto, title, anos }: { produto: string; title: string; anos: Obj[] }) {
  const [open, setOpen] = useState(false);
  const [selected, setSelected] = useState<number[]>([]);
  const { busy, save } = useSave();
  const filled = anos.map((a) => a.ano as number);
  const backup = anos.filter((a) => selected.includes(a.ano as number));

  const replaceYears = (list: Obj[]) => mutate("alinhamento:importBuOdisseia", { key: P.key, produto, anos: list, replace: true });

  const clear = async () => {
    const previous = backup;
    const ok = await save(() => replaceYears(previous.map((a) => ({ ano: a.ano, tema: "", direcao: "" }))), "");
    if (!ok) return;
    setOpen(false);
    toast.success(`Odisseia limpa: ${previous.map((a) => a.ano).join(", ")}.`, {
      duration: 15000,
      // `parseOdisseia` repõe os trimestres vazios: o servidor numera pela posição na lista.
      action: { label: "Desfazer", onClick: () => void save(() => replaceYears(parseOdisseia(JSON.stringify({ anos: previous }))), "Odisseia restaurada.") },
    });
  };

  const toggle = (year: number) => setSelected((list) => (list.includes(year) ? list.filter((y) => y !== year) : [...list, year]));

  return (
    <>
      <Btn variant="danger" disabled={!filled.length} onClick={() => { setSelected(filled); setOpen(true); }}>Limpar</Btn>
      <Modal open={open} onClose={() => setOpen(false)} title={`Limpar Odisseia · ${title}`}>
        <div className="space-y-3">
          <p className="text-sm text-muted-foreground">
            Apaga tema, direção, trimestres, alvos, meses e semanas dos anos marcados, só nesta aba. As revisões de ciclo ficam.
          </p>
          <div className="space-y-2">
            {YEARS.map((year) => {
              const found = anos.find((a) => a.ano === year);
              const checked = selected.includes(year);
              return (
                <label key={year} className={cn("flex items-center gap-3 rounded-lg border px-3 py-2 text-sm",
                  !found ? "border-dashed border-border opacity-50" : checked ? "cursor-pointer border-red-500/50 bg-red-500/10" : "cursor-pointer border-border hover:bg-muted")}>
                  <input type="checkbox" className="size-4" disabled={!found} checked={checked} onChange={() => toggle(year)} />
                  <span className="font-bold">{year}</span>
                  <span className="min-w-0 flex-1 truncate text-muted-foreground">{found ? str(found.tema) || "sem tema" : "vazio"}</span>
                </label>
              );
            })}
          </div>
          <div className="flex flex-wrap justify-end gap-2">
            <Btn variant="ghost" disabled={!backup.length}
              onClick={() => download(`odisseia_${produto || "geral"}_${new Date().toLocaleDateString("sv-SE")}.json`, "application/json", JSON.stringify({ anos: backup }, null, 2))}>
              Baixar cópia antes
            </Btn>
            <Btn variant="danger" loading={busy} disabled={!backup.length} onClick={() => void clear()}>
              Limpar {backup.length} {backup.length === 1 ? "ano" : "anos"}
            </Btn>
          </div>
        </div>
      </Modal>
    </>
  );
}
