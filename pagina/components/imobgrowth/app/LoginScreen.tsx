"use client";

// Mesmo desenho do login do app Flutter (features/auth/presentation/login_screen.dart, flavor imobgrowth),
// mas o formulário segue o tema (claro ou escuro) do cliente. O painel do vídeo é sempre escuro.
import { ArrowRight, Building2, User, X } from "lucide-react";
import { useRouter } from "next/navigation";
import { useState, useSyncExternalStore } from "react";
import { login, logout, query } from "@/lib/imob-app/api";
import type { Tenant } from "@/lib/imob-app/types";
import { cn } from "@/lib/utils";
import { accentText, labelClass, LoginButton, LoginError, LoginInput, PasswordInput } from "./loginUi";
import PasswordRecovery, { type RecoveryStep } from "./PasswordRecovery";
import { useBrand } from "./Providers";

const REMEMBER_KEY = "imob_login_user";
const noSubscribe = () => () => {};
const savedUser = () => window.localStorage.getItem(REMEMBER_KEY) || "";

function Logo({ url, className }: { url: string; className: string }) {
  // eslint-disable-next-line @next/next/no-img-element
  if (url) return <img src={url} alt="" className={cn("shrink-0 object-contain", className)} />;
  return <Building2 className={cn("shrink-0 text-primary", className)} />;
}

export default function LoginScreen() {
  return <Login home="/painel" checkTenant />;
}

/** `checkTenant`: exige conta de corretor do domínio. A gestão interna não tem tenant. */
export function Login({
  home,
  checkTenant,
  headline = ["SEUS IMÓVEIS", "NA VITRINE"],
  tagline = "Cadastre seus imóveis e envie seu catálogo digital aos clientes.",
}: {
  home: string;
  checkTenant?: boolean;
  headline?: [string, string];
  tagline?: string;
}) {
  const brand = useBrand();
  const router = useRouter();
  const saved = useSyncExternalStore(noSubscribe, savedUser, () => "");
  // null = o usuário ainda não mexeu; vale o que ficou salvo.
  const [typed, setTyped] = useState<string | null>(null);
  const [rememberChoice, setRemember] = useState<boolean | null>(null);
  const email = typed ?? saved;
  const remember = rememberChoice ?? saved !== "";
  const [password, setPassword] = useState("");
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const [recovery, setRecovery] = useState<RecoveryStep | null>(null);
  // Só no celular: o formulário abre por cima do painel da marca.
  const [open, setOpen] = useState(false);

  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError("");
    try {
      const session = await login(email.trim().toLowerCase(), password);
      // Domínio de um cliente só aceita a conta daquele cliente.
      if (checkTenant) {
        const tenant = await query<Tenant>("imob:getMyTenant");
        if (brand.slug && tenant.slug !== brand.slug) throw new Error(`Sua conta não pertence a ${brand.appName}.`);
      }
      if (remember) window.localStorage.setItem(REMEMBER_KEY, email.trim());
      else window.localStorage.removeItem(REMEMBER_KEY);
      router.replace(session.needsPasswordChange ? `${home}/senha` : home);
    } catch (err) {
      await logout();
      setError(err instanceof Error ? err.message : "Não foi possível entrar.");
      setBusy(false);
    }
  }

  function close() {
    setOpen(false);
    setRecovery(null);
    setError("");
  }

  return (
    <main className="relative h-dvh overflow-hidden bg-background text-foreground min-[801px]:grid min-[801px]:grid-cols-2">
      <section className="relative h-full overflow-hidden bg-[#121212] text-white" onClick={() => setOpen(true)}>
        {brand.loginVideoUrl ? (
          <video src={brand.loginVideoUrl} autoPlay muted loop playsInline className="absolute inset-0 size-full object-cover" />
        ) : (
          <div className="absolute -right-12 -top-12 size-[300px] rounded-full bg-primary/[0.08]" />
        )}
        <div className="absolute inset-0 bg-gradient-to-b from-black/20 to-black/80" />

        <div className={cn("relative flex h-full flex-col px-8 py-10", open && "max-[800px]:invisible")}>
          <div className="flex items-center gap-3">
            <Logo url={brand.logoUrl} className="size-7" />
            <span className="truncate text-base font-bold uppercase tracking-[2px]">{brand.appName}</span>
          </div>
          <h2 className="mt-auto text-4xl font-extrabold leading-[1.05] tracking-tight">
            {headline[0]}<br />{headline[1]}
          </h2>
          <div className="mt-6 h-1 w-[60px] bg-primary" />
          <p className="mt-8 text-base leading-snug text-white/90">{tagline}</p>
          <p className="mt-12 text-[10px] font-bold tracking-[2px] text-white/40">DESENVOLVIDO POR LAISNEX</p>
          <button type="button" className="sr-only min-[801px]:hidden">Entrar</button>
        </div>
      </section>

      <section
        className={cn(
          "absolute inset-0 overflow-y-auto bg-card/85 backdrop-blur-[30px] min-[801px]:static min-[801px]:flex min-[801px]:bg-card",
          open ? "flex" : "hidden",
        )}
      >
        <button type="button" onClick={close} aria-label="Fechar" className="absolute right-4 top-4 cursor-pointer p-2 text-muted-foreground min-[801px]:hidden">
          <X className="size-6" />
        </button>

        <div className="m-auto w-full max-w-[464px] px-8 py-12">
          <Logo url={brand.logoUrl} className="mx-auto size-12" />
          <h1 className="mt-6 text-center text-[22px] font-bold tracking-[1px]">
            {recovery ? "RECUPERAÇÃO DE SENHA" : "ACESSE SUA CONTA"}
          </h1>
          <p className="mb-8 mt-2 text-center text-sm text-muted-foreground">
            {!recovery ? "Informe seu email para continuar"
              : recovery === "email" ? "Informe seu e-mail para receber o código"
              : "Digite o código recebido e sua nova senha"}
          </p>

          {recovery ? (
            <PasswordRecovery appName={brand.appName} step={recovery} onStep={setRecovery} onExit={() => setRecovery(null)} />
          ) : (
            <form onSubmit={submit}>
              <label htmlFor="login-user" className={cn(labelClass, "mb-3")}>USUÁRIO</label>
              <LoginInput
                id="login-user"
                icon={User}
                placeholder="Digite seu usuário"
                value={email}
                onChange={(e) => setTyped(e.target.value)}
                autoComplete="username"
                autoCapitalize="none"
                spellCheck={false}
                required
              />
              <label htmlFor="login-password" className={cn(labelClass, "mb-3 mt-6")}>SENHA</label>
              <PasswordInput
                id="login-password"
                placeholder="Senha"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                autoComplete="current-password"
                required
              />

              <div className="mt-4 flex flex-wrap items-center justify-between gap-2">
                <label className="flex cursor-pointer items-center gap-2 text-sm text-muted-foreground">
                  Lembrar usuário
                  <input type="checkbox" role="switch" checked={remember} onChange={(e) => setRemember(e.target.checked)} className="peer sr-only" />
                  <span className="relative h-6 w-11 rounded-full bg-muted transition after:absolute after:left-1 after:top-1 after:size-4 after:rounded-full after:bg-muted-foreground after:transition peer-checked:bg-primary/40 peer-checked:after:translate-x-5 peer-checked:after:bg-primary peer-focus-visible:ring-2 peer-focus-visible:ring-primary" />
                </label>
                <button
                  type="button"
                  onClick={() => {
                    setError("");
                    setRecovery("email");
                  }}
                  className={cn("cursor-pointer text-[13px] font-semibold", accentText)}
                >
                  Esqueci minha senha
                </button>
              </div>

              <LoginError>{error}</LoginError>
              <LoginButton loading={busy}>
                Entrar <ArrowRight className="size-5" />
              </LoginButton>
            </form>
          )}
        </div>
      </section>
    </main>
  );
}
