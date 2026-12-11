"use client";

import { useMemo, useState } from "react";
import { Cake, Croissant, IceCreamBowl, Minus, MessageCircle, Plus, ShoppingBag } from "lucide-react";
import { Reveal, RevealText } from "@/components/queromais/aceternity";
import { openWithConfetti } from "@/components/queromais/confetti";
import { cardapio, categorias, info } from "@/components/queromais/site-data";

const icones = {
  salgados: Croissant,
  bolos: Cake,
  acai: IceCreamBowl,
};

function formatBRL(valor: number) {
  return valor.toLocaleString("pt-BR", { style: "currency", currency: "BRL" });
}

export function Pedido() {
  const [categoriaAtiva, setCategoriaAtiva] = useState(categorias[0].slug);
  const [quantidades, setQuantidades] = useState<Record<string, number>>({});

  const itensAtivos = cardapio[categoriaAtiva] ?? [];

  const resumo = useMemo(() => {
    const todosItens = Object.values(cardapio).flat();
    let totalItens = 0;
    let totalPreco = 0;
    for (const item of todosItens) {
      const qtd = quantidades[item.nome] ?? 0;
      totalItens += qtd;
      totalPreco += qtd * item.preco;
    }
    return { totalItens, totalPreco };
  }, [quantidades]);

  function alterarQtd(nome: string, delta: number) {
    setQuantidades((prev) => {
      const atual = prev[nome] ?? 0;
      const nova = Math.max(0, atual + delta);
      return { ...prev, [nome]: nova };
    });
  }

  function montarMensagem() {
    const todosItens = Object.values(cardapio).flat();
    const linhas = todosItens
      .filter((item) => (quantidades[item.nome] ?? 0) > 0)
      .map((item) => {
        const qtd = quantidades[item.nome];
        return `• ${qtd}x ${item.nome} — ${formatBRL(qtd * item.preco)}`;
      });

    const texto = [
      `Olá! Vim pelo site e quero fazer esse pedido:`,
      ...linhas,
      ``,
      `Total estimado: ${formatBRL(resumo.totalPreco)}`,
    ].join("\n");

    return `${info.whatsapp}?text=${encodeURIComponent(texto)}`;
  }

  function enviarPedido(e: React.MouseEvent<HTMLAnchorElement>) {
    openWithConfetti(e, montarMensagem());
  }

  return (
    <section id="pedido" className="pb-6 pt-6 sm:pb-8 sm:pt-8">
      <div className="mx-auto max-w-2xl px-6">
        <Reveal>
          <span className="font-display text-sm tracking-[0.35em] text-accent uppercase">
            Peça já
          </span>
        </Reveal>
        <RevealText
          text="Monte seu pedido"
          className="mt-4 font-display text-4xl sm:text-6xl"
        />
        <Reveal delay={0.1}>
          <p className="mt-4 text-muted-foreground">
            Escolha as quantidades e mande pronto no WhatsApp. Preços ilustrativos — o valor
            final é sempre confirmado por lá.
          </p>
        </Reveal>

        <Reveal delay={0.15}>
          <div className="mt-8 overflow-hidden rounded-3xl border border-border bg-card/70 backdrop-blur">
            <div className="flex gap-2 overflow-x-auto border-b border-border p-3">
              {categorias.map((c) => {
                const Icon = icones[c.slug as keyof typeof icones];
                const ativo = c.slug === categoriaAtiva;
                return (
                  <button
                    key={c.slug}
                    type="button"
                    onClick={() => setCategoriaAtiva(c.slug)}
                    className={`flex shrink-0 items-center gap-2 rounded-full px-4 py-2 text-sm font-semibold transition-colors ${
                      ativo
                        ? "bg-[image:var(--gradient-gold)] text-primary-foreground shadow-[var(--shadow-gold)]"
                        : "bg-secondary text-muted-foreground hover:text-foreground"
                    }`}
                  >
                    <Icon className="size-4" /> {c.nome}
                  </button>
                );
              })}
            </div>

            <ul className="divide-y divide-border">
              {itensAtivos.map((item) => {
                const qtd = quantidades[item.nome] ?? 0;
                return (
                  <li key={item.nome} className="flex items-center justify-between gap-3 px-5 py-4">
                    <div className="min-w-0">
                      <p className="truncate font-semibold text-foreground">{item.nome}</p>
                      <p className="text-sm text-muted-foreground">{formatBRL(item.preco)}</p>
                    </div>
                    <div className="flex shrink-0 items-center gap-3">
                      <button
                        type="button"
                        aria-label={`Diminuir ${item.nome}`}
                        onClick={() => alterarQtd(item.nome, -1)}
                        disabled={qtd === 0}
                        className="flex size-8 items-center justify-center rounded-full border border-border text-foreground transition-colors hover:border-accent/60 disabled:opacity-30"
                      >
                        <Minus className="size-4" />
                      </button>
                      <span className="w-5 text-center font-semibold tabular-nums text-foreground">
                        {qtd}
                      </span>
                      <button
                        type="button"
                        aria-label={`Aumentar ${item.nome}`}
                        onClick={() => alterarQtd(item.nome, 1)}
                        className="flex size-8 items-center justify-center rounded-full bg-[image:var(--gradient-gold)] text-primary-foreground transition-transform hover:scale-105"
                      >
                        <Plus className="size-4" />
                      </button>
                    </div>
                  </li>
                );
              })}
            </ul>

            <div className="flex flex-col gap-4 border-t border-border p-5 sm:flex-row sm:items-center sm:justify-between">
              <div className="flex items-center gap-2 text-sm text-muted-foreground">
                <ShoppingBag className="size-4 text-accent" />
                {resumo.totalItens === 0
                  ? "Nenhum item adicionado ainda"
                  : `${resumo.totalItens} ${resumo.totalItens === 1 ? "item" : "itens"} · ${formatBRL(resumo.totalPreco)}`}
              </div>
              <a
                href={resumo.totalItens > 0 ? montarMensagem() : undefined}
                target="_blank"
                rel="noreferrer"
                onClick={resumo.totalItens > 0 ? enviarPedido : (e) => e.preventDefault()}
                aria-disabled={resumo.totalItens === 0}
                className={`inline-flex items-center justify-center gap-2 rounded-full px-6 py-3 font-semibold shadow-[var(--shadow-gold)] transition-transform ${
                  resumo.totalItens > 0
                    ? "bg-[image:var(--gradient-gold)] text-primary-foreground hover:scale-[1.03]"
                    : "cursor-not-allowed bg-secondary text-muted-foreground shadow-none"
                }`}
              >
                <MessageCircle className="size-5" /> Enviar pedido no WhatsApp
              </a>
            </div>
          </div>
        </Reveal>
      </div>
    </section>
  );
}
