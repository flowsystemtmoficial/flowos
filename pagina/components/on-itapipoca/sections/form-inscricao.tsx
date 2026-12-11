"use client";

import { useEffect, useState } from "react";
import { motion } from "motion/react";
import { Reveal, SpotlightArea } from "@/components/on-itapipoca/motion-ui";

export function FormInscricao() {
  const [user, setUser] = useState<{ name: string } | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    fetch("/api/auth/me")
      .then((res) => res.json())
      .then((data) => {
        if (data.success && data.authenticated && data.user) {
          setUser(data.user);
        } else {
          setUser(null);
        }
      })
      .catch(() => setUser(null))
      .finally(() => setLoading(false));
  }, []);

  return (
    <section id="inscricao-conta" className="relative bg-ink py-28 sm:py-36">
      <div className="mx-auto max-w-3xl px-6">
        <Reveal>
          <p className="mb-4 text-xs tracking-[0.35em] text-blood uppercase">06 — Inscrição</p>
          <h2 className="font-display text-5xl leading-[0.95] sm:text-7xl">
            {user ? "Sua conta está pronta" : "Garanta sua chave"}
          </h2>
          <p className="mt-5 max-w-xl text-sm leading-relaxed text-muted-foreground">
            {user
              ? `Olá, ${user.name}! Acesse sua área exclusiva para preencher a ficha, escolher categoria e pagar via Pix.`
              : "Cadastre-se ou entre em sua conta para acessar a área do atleta e concluir sua inscrição."}
          </p>
        </Reveal>

        <motion.div
          initial={{ opacity: 0, y: 15 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.4 }}
          className="mt-14"
        >
          <SpotlightArea className="border border-border bg-card/40 p-8 sm:p-12 text-center" strength={12}>
            {loading ? (
              <p className="text-sm text-muted-foreground">Verificando sessão...</p>
            ) : user ? (
              <>
                <p className="text-xs tracking-[0.25em] text-gold uppercase mb-3">Conta conectada</p>
                <h3 className="font-display text-3xl text-foreground mb-4">ÁREA DO ATLETA</h3>
                <p className="text-sm text-muted-foreground leading-relaxed max-w-lg mx-auto mb-8">
                  Sua inscrição, pagamento Pix e ficha de competidor ficam em um painel separado do site do evento.
                </p>
                <a
                  href="/on-itapipoca/area-atleta"
                  className="font-display inline-flex px-8 py-3.5 bg-blood hover:bg-blood-glow text-primary-foreground uppercase tracking-wider text-sm transition-colors shadow-[var(--shadow-blood)]"
                >
                  Ir para Área do Atleta
                </a>
              </>
            ) : (
              <>
                <p className="text-xs tracking-[0.25em] text-gold uppercase mb-3">Inscrições abertas</p>
                <h3 className="font-display text-3xl text-foreground mb-4">FAÇA PARTE DO TORNEIO</h3>
                <p className="text-sm text-muted-foreground leading-relaxed max-w-lg mx-auto mb-8">
                  Crie sua conta de atleta ou entre com e-mail e senha. Depois do cadastro, você será levado direto
                  para a área exclusiva de inscrição.
                </p>
                <div className="flex flex-col sm:flex-row justify-center gap-4">
                  <a
                    href="/on-itapipoca/login"
                    className="font-display px-8 py-3.5 border border-border text-foreground hover:border-gold hover:text-gold uppercase tracking-wider text-sm transition-colors text-center"
                  >
                    Acessar Conta
                  </a>
                  <a
                    href="/on-itapipoca/cadastro"
                    className="font-display px-8 py-3.5 bg-blood hover:bg-blood-glow text-primary-foreground uppercase tracking-wider text-sm transition-colors text-center shadow-[var(--shadow-blood)]"
                  >
                    Criar Conta de Atleta
                  </a>
                </div>
              </>
            )}
          </SpotlightArea>
        </motion.div>
      </div>
    </section>
  );
}
