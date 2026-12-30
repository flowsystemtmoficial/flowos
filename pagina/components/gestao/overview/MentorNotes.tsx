"use client";

// O que só o fundador sabe e o Mentor IA precisa: a situação de hoje e as decisões da última conversa.
import { useState } from "react";
import { Btn, Field, Modal, inputClass } from "@/components/imobgrowth/app/ui";
import type { Market } from "@/lib/gestao/business";
import { str } from "@/lib/gestao/mapping";
import { MENTOR_FIELDS, mentorNotes, saveMentorNotes } from "@/lib/gestao/prompts/mentor-visao";
import { useSave } from "../mapping-parts";

export function MentorNotes({ market }: { market: Market }) {
  const [form, setForm] = useState<Record<string, string>>();
  const { busy, save } = useSave();
  const open = () => {
    const saved = mentorNotes(market);
    setForm(Object.fromEntries(MENTOR_FIELDS.map(([key]) => [key, str(saved[key])])));
  };
  const submit = async () => {
    if (form && (await save(() => saveMentorNotes(market, form)))) setForm(undefined);
  };
  return (
    <>
      <Btn variant="ghost" onClick={open}>Situação e decisões</Btn>
      <Modal open={!!form} onClose={() => setForm(undefined)} title="Situação e decisões" wide>
        <div className="space-y-3">
          <p className="text-sm text-muted-foreground">
            Vai no briefing do Mentor IA, que você cola numa IA externa. Campo vazio fica de fora; clientes e MRR o sistema já envia.
          </p>
          {MENTOR_FIELDS.map(([key, label, placeholder, rows]) => (
            <Field key={key} label={label}>
              <textarea className={inputClass} rows={rows} maxLength={4000} placeholder={placeholder} value={form?.[key] ?? ""}
                onChange={(e) => setForm({ ...form, [key]: e.target.value })} />
            </Field>
          ))}
          <Btn className="w-full" loading={busy} onClick={() => void submit()}>Salvar</Btn>
        </div>
      </Modal>
    </>
  );
}
