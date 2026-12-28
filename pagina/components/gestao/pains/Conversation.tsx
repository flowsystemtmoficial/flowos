"use client";

// Ato 3: o roteiro da primeira conversa, o modo reunião e quem decide.
import { Check, Copy, Presentation } from "lucide-react";
import { motion } from "motion/react";
import { useState } from "react";
import { Btn, Card, Modal } from "@/components/imobgrowth/app/ui";
import { list, str, texts, type Obj } from "@/lib/gestao/mapping";
import { cn } from "@/lib/utils";
import { Act, AddButton, EditButton, Kicker } from "../market/parts";
import { Simulator } from "./Account";
import { QUESTIONS, STAKEHOLDER, type OnEdit } from "./model";

export function Conversation({ solution, opportunity, account, onEdit, onSave }: {
  solution: Obj; opportunity: Obj; account: Obj; onEdit: OnEdit; onSave: (account: Obj) => Promise<boolean>;
}) {
  const questions = texts(solution.first_conversation_questions);
  // Marcadas pelo texto, para não trocar de dono quando o roteiro é editado.
  const [asked, setAsked] = useState<string[]>([]);
  const [meeting, setMeeting] = useState<number | null>(null);
  const [copied, setCopied] = useState(false);
  const done = questions.filter((q) => asked.includes(q)).length;
  const mark = (q: string) => setAsked((a) => (a.includes(q) ? a.filter((x) => x !== q) : [...a, q]));
  const edit = () => onEdit({ title: "Primeira conversa", fields: QUESTIONS, value: solution, save: (v) => ({ solution: v }) });
  const copy = async () => {
    await navigator.clipboard.writeText(questions.map((q, i) => `${i + 1}. ${q}`).join("\n"));
    setCopied(true);
    setTimeout(() => setCopied(false), 2000);
  };

  return (
    <Act id="conversa" step={3} title="A primeira conversa" question="O que perguntar para o dono enxergar a perda sozinho?"
      action={
        <div className="flex flex-wrap gap-2">
          {!!questions.length && (
            <>
              <Btn onClick={() => setMeeting(0)}><Presentation className="size-4" /> Modo reunião</Btn>
              <Btn variant="ghost" onClick={() => void copy()}><Copy className="size-4" /> {copied ? "Copiado" : "Copiar"}</Btn>
            </>
          )}
          <Btn variant="ghost" onClick={edit}>Editar</Btn>
        </div>
      }>
      <Card className="space-y-3">
        {!questions.length ? (
          <p className="text-sm text-muted-foreground">Nenhuma pergunta ainda.</p>
        ) : (
          <>
            <p className="text-xs font-semibold text-muted-foreground">{done} de {questions.length} feitas nesta sessão</p>
            <ol className="space-y-2">
              {questions.map((q, i) => {
                const on = asked.includes(q);
                return (
                  <li key={i}>
                    <motion.button type="button" onClick={() => mark(q)} aria-pressed={on}
                      initial={{ opacity: 0, y: 8 }} whileInView={{ opacity: 1, y: 0 }} viewport={{ once: true }} transition={{ delay: i * 0.04 }}
                      className={cn("flex w-full cursor-pointer items-start gap-3 rounded-xl border border-border p-3 text-left text-sm hover:border-primary/50", on && "bg-primary/10")}>
                      <span className={cn("flex size-6 shrink-0 items-center justify-center rounded-full text-xs font-black", on ? "bg-primary text-primary-foreground" : "bg-muted")}>
                        {on ? <Check className="size-3.5" /> : i + 1}
                      </span>
                      <span className={cn(on && "text-muted-foreground line-through")}>{q}</span>
                    </motion.button>
                  </li>
                );
              })}
            </ol>
          </>
        )}
      </Card>

      <Deciders opportunity={opportunity} onEdit={onEdit} />

      {meeting !== null && (
        <Modal open onClose={() => setMeeting(null)} title="Modo reunião" wide>
          {meeting < questions.length ? (
            <div className="space-y-6">
              <Kicker className="text-primary">Pergunta {meeting + 1} de {questions.length}</Kicker>
              <motion.p key={meeting} initial={{ opacity: 0, x: 16 }} animate={{ opacity: 1, x: 0 }}
                className="min-h-40 text-2xl font-black leading-snug tracking-tight text-balance md:text-3xl">
                {questions[meeting]}
              </motion.p>
              <div className="flex justify-between gap-2">
                <Btn variant="ghost" disabled={meeting === 0} onClick={() => setMeeting(meeting - 1)}>Anterior</Btn>
                <Btn onClick={() => {
                  const q = questions[meeting];
                  if (!asked.includes(q)) mark(q);
                  setMeeting(meeting + 1);
                }}>{meeting + 1 < questions.length ? "Próxima" : "Fechar a conta"}</Btn>
              </div>
            </div>
          ) : (
            <div className="space-y-4">
              <p className="text-xl font-black tracking-tight">Agora, com os seus números: quanto está ficando na mesa?</p>
              <Simulator account={account} onSave={onSave} compact />
              <Btn variant="ghost" onClick={() => setMeeting(questions.length - 1)}>Voltar às perguntas</Btn>
            </div>
          )}
        </Modal>
      )}
    </Act>
  );
}

function Deciders({ opportunity, onEdit }: { opportunity: Obj; onEdit: OnEdit }) {
  const people = list(opportunity.stakeholders);
  const open = (i: number) => onEdit({
    title: "Quem decide", fields: STAKEHOLDER, value: people[i] ?? {},
    save: (v) => ({ opportunity: { ...opportunity, stakeholders: i < people.length ? people.map((p, x) => (x === i ? v : p)) : [...people, v] } }),
    remove: i < people.length ? () => ({ opportunity: { ...opportunity, stakeholders: people.filter((_, x) => x !== i) } }) : undefined,
  });
  return (
    <div className="space-y-2">
      <div className="flex items-center justify-between gap-2">
        <Kicker>Quem decide</Kicker>
        <AddButton label="Pessoa" onClick={() => open(people.length)} />
      </div>
      <div className="grid gap-3 md:grid-cols-2">
        {people.map((p, i) => (
          <Card key={i} className="space-y-1">
            <div className="flex items-start justify-between gap-2">
              <p className="font-bold">{str(p.role) || "Sem nome"}</p>
              <EditButton label="Editar decisor" onClick={() => open(i)} />
            </div>
            <p className="whitespace-pre-wrap text-sm text-muted-foreground">{str(p.perception)}</p>
          </Card>
        ))}
      </div>
    </div>
  );
}
