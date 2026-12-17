"use client";

import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import Link from "next/link";
import { motion } from "motion/react";
import { Loader2, ArrowLeft } from "lucide-react";
import { AthleteAreaPanel } from "@/components/on-itapipoca/athlete-area-panel";
import { evento } from "@/app/(sites)/on-itapipoca/data/event";

export default function AreaAtletaPage() {
  const router = useRouter();
  const [checkingAuth, setCheckingAuth] = useState(true);
  const [userName, setUserName] = useState("");

  useEffect(() => {
    fetch("/api/auth/me")
      .then((res) => res.json())
      .then((data) => {
        if (!data.success || !data.authenticated || !data.user) {
          router.replace("/on-itapipoca/login");
          return;
        }
        setUserName(data.user.name);
        setCheckingAuth(false);
      })
      .catch(() => router.replace("/on-itapipoca/login"));
  }, [router]);

  if (checkingAuth) {
    return (
      <div className="theme-on-itapipoca min-h-screen bg-background flex flex-col items-center justify-center text-center p-6">
        <Loader2 className="size-8 animate-spin text-blood mb-3" />
        <p className="text-sm text-muted-foreground">Carregando sua área do atleta...</p>
      </div>
    );
  }

  return (
    <div className="theme-on-itapipoca min-h-screen bg-background text-foreground antialiased selection:bg-blood selection:text-primary-foreground">
      <div className="absolute inset-0 bg-[radial-gradient(ellipse_at_50%_20%,transparent,var(--background)_80%)] z-0" />
      <div className="grain-overlay pointer-events-none absolute inset-0 opacity-[0.05] mix-blend-overlay z-0" />

      <div className="relative z-10 mx-auto max-w-3xl px-6 py-10 sm:py-14">
        <Link
          href="/on-itapipoca"
          className="inline-flex items-center gap-2 text-xs tracking-widest text-muted-foreground hover:text-foreground transition-colors uppercase mb-8"
        >
          <ArrowLeft className="size-4" /> Voltar ao site do evento
        </Link>

        <motion.div
          initial={{ opacity: 0, y: 16 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.7, ease: [0.16, 1, 0.3, 1] }}
        >
          <p className="mb-3 text-xs tracking-[0.35em] text-blood uppercase">Área do Atleta</p>
          <h1 className="font-display text-4xl leading-[0.95] sm:text-5xl uppercase tracking-wide">
            Minha Inscrição
          </h1>
          <p className="mt-4 max-w-xl text-sm leading-relaxed text-muted-foreground">
            {userName
              ? `Bem-vindo, ${userName}! Complete sua ficha, acompanhe o pagamento Pix e gerencie sua participação no ${evento.nome}.`
              : `Gerencie sua inscrição e pagamento no ${evento.nome}.`}
          </p>
        </motion.div>

        <div className="mt-10">
          <AthleteAreaPanel />
        </div>
      </div>
    </div>
  );
}
