"use client";

// O que a visão geral e a sala de Personas usam em comum. As personas são registros do Business.
import { mutate } from "@/lib/imob-app/api";
import { str, type NicheObj, type Obj } from "@/lib/gestao/mapping";
import { inputClass } from "@/components/imobgrowth/app/ui";
import { identity, PERSONA } from "./model";

export const savePersona = (persona: Obj, infraId: string | undefined, nicheId: string) =>
  mutate("alinhamento:saveBusiness", {
    entity: "persona", ...(persona.id ? { id: persona.id } : {}), status: str(persona.status) || "ativa",
    ...Object.fromEntries(PERSONA.map(([k]) => [k, str(persona[k])])),
    niche_id: nicheId, infrastructure_id: infraId,
  });

export function NicheSelect({ persona, niches, disabled, onLink }: {
  persona: Obj; niches: NicheObj[]; disabled: boolean; onLink: (nicheId: string) => void;
}) {
  const value = niches.some((n) => n.id === str(persona.niche_id)) ? str(persona.niche_id) : "";
  return (
    <div className="w-full max-w-xs">
      <select aria-label={`Nicho de ${identity(persona).name}`} className={inputClass} value={value} disabled={disabled}
        onChange={(e) => onLink(e.target.value)}>
        <option value="" disabled>Vincular a um nicho…</option>
        {niches.filter((n) => n.status !== "arquivado" || n.id === value).map((n) => (
          <option key={n.id} value={n.id}>{str(n.name)}</option>
        ))}
      </select>
    </div>
  );
}
