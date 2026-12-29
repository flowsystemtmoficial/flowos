"use client";

// Sala das Dores: quanto o lead perde, por quê, como provar, o que perguntar e como estancamos.
import { MotionConfig } from "motion/react";
import Link from "next/link";
import { useState } from "react";
import type { Market } from "@/lib/gestao/business";
import { allNiches, obj, putNiche, str, type Obj } from "@/lib/gestao/mapping";
import { PAIN_SECTIONS, applyNiche, painsPrompt, parseNiche } from "@/lib/gestao/prompts/mapping";
import { AiButton } from "../AiTools";
import { ActNav } from "../market/parts";
import { FieldsModal, useSave } from "../mapping-parts";
import { AccountAct } from "./Account";
import { PainsHero } from "./Command";
import { Conversation } from "./Conversation";
import { Dossier } from "./Dossier";
import { Plan } from "./Plan";
import type { Edit } from "./model";

const ACTS = [["dores", "Dores"], ["conta", "Conta"], ["conversa", "Conversa"], ["estancar", "Estancar"]] as const;

export function PainsRoom({ market, id }: { market: Market; id: string }) {
  const { save } = useSave();
  const [edit, setEdit] = useState<Edit | null>(null);
  const niche = allNiches(market).find((n) => n.id === decodeURIComponent(id));
  if (!niche) {
    return <p className="text-sm text-muted-foreground">Nicho não encontrado. <Link href="/gestao/dores" className="underline">Ver todos os nichos</Link></p>;
  }
  const painMap = obj(niche.pain_map), account = obj(niche.account), solution = obj(niche.solution), opportunity = obj(niche.opportunity);
  const put = (patch: Obj) => save(() => putNiche(market, { ...niche, ...patch }));
  const remove = edit?.remove;
  return (
    <MotionConfig reducedMotion="user">
      <Link href="/gestao/dores" className="text-sm text-muted-foreground hover:text-foreground">‹ Todos os nichos</Link>
      <PainsHero niche={str(niche.name)} painMap={painMap} account={account} solution={solution}
        opportunity={opportunity} onEdit={setEdit} actions={
          <AiButton title={`Dores · ${str(niche.name)}`} allowReplace
            prompt={() => painsPrompt(niche, market)}
            onImport={async (text, replace) => {
              await putNiche(market, applyNiche(niche, parseNiche(text, PAIN_SECTIONS), PAIN_SECTIONS, replace));
              return "Dores importadas.";
            }} />
        } />
      <ActNav acts={ACTS} label="Atos das dores" />
      <Dossier painMap={painMap} onEdit={setEdit} onReorder={(next) => put({ pain_map: { ...painMap, pains: next } })} />
      <AccountAct painMap={painMap} account={account} onEdit={setEdit} onSave={(v) => put({ account: v })} />
      <Conversation solution={solution} opportunity={opportunity} account={account} onEdit={setEdit} onSave={(v) => put({ account: v })} />
      <Plan account={account} onEdit={setEdit} />
      {edit && (
        <FieldsModal title={edit.title} fields={edit.fields} value={edit.value} onClose={() => setEdit(null)}
          onSave={(v) => put(edit.save(v))}
          onDelete={remove ? () => put(remove()) : undefined} />
      )}
    </MotionConfig>
  );
}
