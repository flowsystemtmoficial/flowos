import { Label } from "@/components/ui/label";
import { Input } from "@/components/ui/input";
import { Textarea } from "@/components/ui/textarea";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import {
  CRM_NEXT_ACTIONS,
  CUSTOM_NEXT_ACTION_SELECT,
  isPredefinedNextAction,
  NEXT_ACTION_LABELS,
} from "@/lib/crm/constants";

export type NextActionFormValues = {
  nextAction?: string;
  nextActionDate?: string;
  nextActionNotes?: string;
};

type Props = {
  values: NextActionFormValues;
  onChange: (v: NextActionFormValues) => void;
};

export function NextActionForm({ values, onChange }: Props) {
  const isCustomMode =
    !!values.nextAction && !isPredefinedNextAction(values.nextAction);

  const selectValue = isCustomMode
    ? CUSTOM_NEXT_ACTION_SELECT
    : values.nextAction ?? "";

  return (
    <div className="space-y-3">
      <div className="space-y-1">
        <Label>Próxima ação</Label>
        <Select
          value={selectValue}
          onValueChange={(v) => {
            if (v === CUSTOM_NEXT_ACTION_SELECT) {
              onChange({
                ...values,
                nextAction: isCustomMode ? values.nextAction : "",
              });
              return;
            }
            onChange({ ...values, nextAction: v });
          }}
        >
          <SelectTrigger>
            <SelectValue placeholder="Selecione..." />
          </SelectTrigger>
          <SelectContent>
            {CRM_NEXT_ACTIONS.map((a) => (
              <SelectItem key={a} value={a}>
                {NEXT_ACTION_LABELS[a]}
              </SelectItem>
            ))}
            <SelectItem value={CUSTOM_NEXT_ACTION_SELECT}>
              Ação personalizada…
            </SelectItem>
          </SelectContent>
        </Select>
      </div>

      {isCustomMode && (
        <div className="space-y-1">
          <Label>Descrição da ação</Label>
          <Input
            placeholder="Ex: Ligar após o treino da noite"
            value={values.nextAction ?? ""}
            onChange={(e) =>
              onChange({ ...values, nextAction: e.target.value })
            }
            maxLength={200}
          />
          <p className="text-xs text-muted-foreground">
            Texto livre — aparece na lista e nos filtros como digitado.
          </p>
        </div>
      )}

      <div className="space-y-1">
        <Label>Data do próximo contato</Label>
        <Input
          type="date"
          value={values.nextActionDate ?? ""}
          onChange={(e) =>
            onChange({ ...values, nextActionDate: e.target.value })
          }
        />
      </div>
      <div className="space-y-1">
        <Label>Notas</Label>
        <Textarea
          value={values.nextActionNotes ?? ""}
          onChange={(e) =>
            onChange({ ...values, nextActionNotes: e.target.value })
          }
          rows={2}
        />
      </div>
    </div>
  );
}

/** Valida antes de salvar no servidor. */
export function validateNextActionForm(values: NextActionFormValues): string | null {
  const action = values.nextAction?.trim();
  if (!action) return "Selecione ou descreva a próxima ação.";
  if (isPredefinedNextAction(action)) return null;
  if (action.length < 2) return "Ação personalizada deve ter pelo menos 2 caracteres.";
  if (action.length > 200) return "Ação personalizada muito longa (máximo 200 caracteres).";
  return null;
}
