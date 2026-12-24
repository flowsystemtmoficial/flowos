"use client";

import { useState } from "react";
import { useAction } from "@/lib/imob-app/queries";
import type { Task } from "@/lib/imob-app/types";
import { Btn, Field, Modal, Select, inputClass } from "./ui";

/** Data em ms no formato do campo `datetime-local` (horário do aparelho). */
const toLocal = (ms: number) => new Date(ms - new Date(ms).getTimezoneOffset() * 60_000).toISOString().slice(0, 16);

/** Agenda uma visita ou um retorno; com `task`, edita. */
export function TaskForm({ leadId, task, onClose }: { leadId?: string; task?: Task; onClose: () => void }) {
  const { busy, save } = useAction();
  const [kind, setKind] = useState(task?.kind ?? "visit");
  const [title, setTitle] = useState(task?.title ?? "");
  const [due, setDue] = useState(task ? toLocal(task.dueAt) : "");

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    const data = { kind, title, dueAt: new Date(due).toISOString() };
    const out = task
      ? await save("updateTask", { id: task._id, ...data }, "Atividade salva")
      : await save("createTask", { leadId, ...data }, "Agendado");
    if (out) onClose();
  }

  return (
    <Modal open onClose={onClose} title={task ? "Editar atividade" : "Agendar"}>
      <form onSubmit={submit} className="space-y-3">
        <Field label="Tipo"><Select value={kind} onChange={(e) => setKind(e.target.value)} options={{ visit: "Visita", followup: "Retornar contato" }} /></Field>
        <Field label="Título (opcional)"><input className={inputClass} value={title} onChange={(e) => setTitle(e.target.value)} /></Field>
        <Field label="Data e hora"><input className={inputClass} type="datetime-local" value={due} onChange={(e) => setDue(e.target.value)} required /></Field>
        <Btn type="submit" loading={busy} className="w-full">{task ? "Salvar" : "Agendar"}</Btn>
      </form>
    </Modal>
  );
}
