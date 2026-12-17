"use client";

import { useState, useEffect } from "react";
import { useRouter } from "next/navigation";
import { motion } from "motion/react";
import { toast } from "sonner";
import { Loader2, Lock, Mail, Check, ArrowLeft } from "lucide-react";
import { SpotlightArea } from "@/components/on-itapipoca/motion-ui";
import { evento } from "@/app/(sites)/on-itapipoca/data/event";
import Link from "next/link";

export default function LoginPage() {
  const router = useRouter();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [loading, setLoading] = useState(false);
  const [checkingAuth, setCheckingAuth] = useState(true);

  // Se já estiver logado, redireciona direto para a Área do Atleta
  useEffect(() => {
    fetch("/api/auth/me")
      .then((res) => res.json())
      .then((data) => {
        if (data.success && data.authenticated && data.user) {
          router.push("/on-itapipoca/area-atleta");
        } else {
          setCheckingAuth(false);
        }
      })
      .catch(() => setCheckingAuth(false));
  }, [router]);

  const handleLogin = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!email || !password) {
      toast.error("E-mail e Senha são obrigatórios.");
      return;
    }
    setLoading(true);
    try {
      const res = await fetch("/api/auth/login", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email, password }),
      });
      const data = await res.json();
      if (!res.ok || !data.success) {
        throw new Error(data.error || "E-mail ou senha incorretos.");
      }
      toast.success("Login efetuado com sucesso!");
      router.push("/on-itapipoca/area-atleta");
    } catch (err: any) {
      toast.error(err.message);
    } finally {
      setLoading(false);
    }
  };

  if (checkingAuth) {
    return (
      <div className="theme-on-itapipoca min-h-screen bg-background flex flex-col items-center justify-center text-center p-6">
        <Loader2 className="size-8 animate-spin text-blood mb-3" />
        <p className="text-sm text-muted-foreground">Verificando sessão...</p>
      </div>
    );
  }

  return (
    <div className="theme-on-itapipoca min-h-screen bg-background text-foreground antialiased selection:bg-blood selection:text-primary-foreground flex flex-col items-center justify-center px-6 py-12 relative overflow-hidden">
      {/* Background radial gradient */}
      <div className="absolute inset-0 bg-[radial-gradient(ellipse_at_50%_35%,transparent,var(--background)_85%)] z-0" />
      <div className="grain-overlay pointer-events-none absolute inset-0 opacity-[0.05] mix-blend-overlay z-0" />

      <motion.div
        initial={{ opacity: 0, y: 20 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ duration: 0.8, ease: [0.16, 1, 0.3, 1] }}
        className="w-full max-w-md z-10"
      >
        <Link
          href="/on-itapipoca"
          className="inline-flex items-center gap-2 text-xs tracking-widest text-muted-foreground hover:text-foreground transition-colors uppercase mb-8"
        >
          <ArrowLeft className="size-4" /> Voltar ao site
        </Link>

        <div className="text-center mb-8">
          <h1 className="font-display text-4xl text-foreground uppercase tracking-widest leading-none">
            Acessar Conta
          </h1>
          <p className="text-xs text-muted-foreground mt-2">
            Acompanhe sua inscrição e pagamento Pix do {evento.nome}
          </p>
        </div>

        <SpotlightArea className="border border-border bg-card/40 p-8 shadow-2xl backdrop-blur-sm" strength={12}>
          <form onSubmit={handleLogin} className="grid gap-6">
            <div className="grid gap-2">
              <span className="text-[0.65rem] tracking-[0.25em] text-muted-foreground uppercase">E-mail</span>
              <div className="relative">
                <Mail className="absolute left-3 top-3.5 size-4 text-muted-foreground" />
                <input
                  type="email"
                  required
                  placeholder="exemplo@email.com"
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  className="w-full border border-border bg-background/60 pl-10 pr-4 py-3 text-sm text-foreground outline-none transition-colors focus:border-gold"
                />
              </div>
            </div>

            <div className="grid gap-2">
              <span className="text-[0.65rem] tracking-[0.25em] text-muted-foreground uppercase">Senha</span>
              <div className="relative">
                <Lock className="absolute left-3 top-3.5 size-4 text-muted-foreground" />
                <input
                  type="password"
                  required
                  placeholder="Sua senha de acesso"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  className="w-full border border-border bg-background/60 pl-10 pr-4 py-3 text-sm text-foreground outline-none transition-colors focus:border-gold"
                />
              </div>
            </div>

            <button
              type="submit"
              disabled={loading}
              className="font-display w-full py-4 bg-blood hover:bg-blood-glow text-primary-foreground text-lg tracking-widest uppercase transition-colors flex items-center justify-center gap-2 shadow-[var(--shadow-blood)] disabled:opacity-60 mt-2"
            >
              {loading ? (
                <>
                  <Loader2 className="size-5 animate-spin" /> Conectando...
                </>
              ) : (
                <>
                  <Check className="size-5" /> Entrar
                </>
              )}
            </button>
          </form>

          <div className="mt-6 text-center border-t border-border pt-6">
            <p className="text-xs text-muted-foreground">
              Não tem uma conta de atleta?{" "}
              <Link href="/on-itapipoca/cadastro" className="text-gold hover:underline transition-colors">
                Cadastre-se aqui
              </Link>
            </p>
          </div>
        </SpotlightArea>
      </motion.div>
    </div>
  );
}
