"use client";

import { Banknote, CreditCard, QrCode } from "lucide-react";
import { Reveal } from "@/components/queromais/aceternity";
import { pagamentos } from "@/components/queromais/site-data";

const icones: Record<string, typeof QrCode> = {
  Pix: QrCode,
  Dinheiro: Banknote,
  "Cartão de crédito": CreditCard,
  "Cartão de débito": CreditCard,
};

export function Pagamento() {
  return (
    <section className="pb-6 pt-6 sm:pb-8 sm:pt-8">
      <div className="mx-auto max-w-2xl px-6">
        <Reveal>
          <div className="flex flex-col items-center gap-4 rounded-3xl border border-border bg-card/60 px-6 py-6 text-center backdrop-blur sm:flex-row sm:justify-between sm:text-left">
            <p className="text-sm font-semibold uppercase tracking-[0.2em] text-accent">
              Formas de pagamento
            </p>
            <div className="flex flex-wrap items-center justify-center gap-3">
              {pagamentos.map((nome) => {
                const Icon = icones[nome] ?? QrCode;
                return (
                  <span
                    key={nome}
                    className="inline-flex items-center gap-2 rounded-full border border-border bg-secondary px-4 py-2 text-sm font-medium text-foreground"
                  >
                    <Icon className="size-4 text-accent" /> {nome}
                  </span>
                );
              })}
            </div>
          </div>
        </Reveal>
      </div>
    </section>
  );
}
