import { useEffect, useMemo, useRef, useState } from "react";
import { useLocation, Link } from "wouter";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { useToast } from "@/hooks/use-toast";
import {
  Loader2,
  Eye,
  EyeOff,
  ArrowLeft,
  Mail,
  Lock,
  KeyRound,
  ShieldCheck,
} from "lucide-react";
import { PlatformLogo } from "@/components/brand/PlatformLogo";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import * as z from "zod";
import {
  Form,
  FormControl,
  FormField,
  FormItem,
  FormLabel,
  FormMessage,
} from "@/components/ui/form";
import { motion, AnimatePresence } from "framer-motion";
import { Skeleton } from "@/components/ui/skeleton";
import { formatError } from "@/lib/utils";

type LoginStep = "email" | "password" | "create-password";

const emailSchema = z.object({
  email: z.string().email("E-mail inválido"),
});
type EmailFormValues = z.infer<typeof emailSchema>;

const passwordSchema = z.object({
  password: z.string().min(6, "A senha deve ter pelo menos 6 caracteres"),
});
type PasswordFormValues = z.infer<typeof passwordSchema>;

const createPasswordSchema = z
  .object({
    password: z
      .string()
      .min(8, "A senha deve ter pelo menos 8 caracteres")
      .regex(/[A-Z]/, "A senha deve conter pelo menos uma letra maiúscula")
      .regex(/[a-z]/, "A senha deve conter pelo menos uma letra minúscula")
      .regex(/\d/, "A senha deve conter pelo menos um número"),
    confirmPassword: z.string(),
  })
  .refine((data) => data.password === data.confirmPassword, {
    message: "As senhas não coincidem",
    path: ["confirmPassword"],
  });
type CreatePasswordFormValues = z.infer<typeof createPasswordSchema>;

interface CTLoginProps {
  slug: string;
}

export default function CTLogin({ slug }: CTLoginProps) {
  const [step, setStep] = useState<LoginStep>("email");
  const [submittedEmail, setSubmittedEmail] = useState<string>("");
  const [isLoading, setIsLoading] = useState(false);
  const [showPwd, setShowPwd] = useState(false);
  const [showCreatePwd, setShowCreatePwd] = useState(false);
  const [autoCheckTriggered, setAutoCheckTriggered] = useState(false);

  const [, setLocation] = useLocation();
  const { toast } = useToast();
  const { login } = useAuth();

  const ct = useQuery(api.cts.getBySlug, { slug, minimal: true });
  const loginMutation = useMutation(api.auth.login);
  const setInitialPasswordMutation = useMutation(api.auth.setInitialPassword);
  const verifyEmailMutation = useMutation(api.auth.verifyEmail);
  const processedVerificationTokenRef = useRef<string | null>(null);

  // Resolução do subdomain efetivo para o backend (usa o do CT quando disponível)
  const loginSubdomain = ct?.subdomain || slug || undefined;

  const loginStatus = useQuery(
    api.auth.checkLoginStatus,
    submittedEmail
      ? { email: submittedEmail, slug: loginSubdomain }
      : "skip",
  );

  // Avança o passo conforme o resultado do checkLoginStatus
  useEffect(() => {
    if (!submittedEmail || loginStatus === undefined) return;

    if (!loginStatus.exists) {
      toast({
        variant: "destructive",
        title: "Conta não encontrada",
        description:
          "Não encontramos uma conta com este e-mail. Faça seu cadastro pelo site da academia.",
      });
      setSubmittedEmail("");
      setStep("email");
      return;
    }

    setStep(loginStatus.needsFirstAccess ? "create-password" : "password");
  }, [loginStatus, submittedEmail, toast]);

  // Token de verificação de e-mail antigo / auto-login (compatibilidade)
  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    const token = params.get("token");
    const isFirstAccess = params.get("firstAccess") === "true";

    if (token) {
      if (processedVerificationTokenRef.current === token) {
        return;
      }
      processedVerificationTokenRef.current = token;

      if (isFirstAccess) {
        login(token);
        toast({
          title: "Bem-vindo!",
          description: "Conta ativada. Vamos cadastrar seu primeiro veículo.",
        });
        setLocation("/onboarding");
        window.history.replaceState({}, document.title, window.location.pathname);
        return;
      }

      const verify = async () => {
        setIsLoading(true);
        try {
          const result = await verifyEmailMutation({ token });
          login(result.token);
          toast({
            title: "E-mail verificado!",
            description: "Sua conta foi ativada com sucesso.",
          });
          setLocation("/");
        } catch (error: any) {
          toast({
            variant: "destructive",
            title: "Erro na verificação",
            description:
              error.message || "Link de verificação inválido ou expirado.",
          });
        } finally {
          setIsLoading(false);
          window.history.replaceState({}, document.title, window.location.pathname);
        }
      };
      verify();
    }
  }, [verifyEmailMutation, login, setLocation, toast]);

  const emailForm = useForm<EmailFormValues>({
    resolver: zodResolver(emailSchema),
    defaultValues: { email: "" },
  });

  const passwordForm = useForm<PasswordFormValues>({
    resolver: zodResolver(passwordSchema),
    defaultValues: { password: "" },
  });

  const createPasswordForm = useForm<CreatePasswordFormValues>({
    resolver: zodResolver(createPasswordSchema),
    defaultValues: { password: "", confirmPassword: "" },
  });

  // Auto-preenche o e-mail vindo do cadastro recém-concluído (?email=...&firstAccess=true)
  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    const prefilledEmail = params.get("email");
    if (
      prefilledEmail &&
      !autoCheckTriggered &&
      !emailForm.getValues("email")
    ) {
      emailForm.setValue("email", prefilledEmail);
      setSubmittedEmail(prefilledEmail.toLowerCase().trim());
      setAutoCheckTriggered(true);
    }
  }, [emailForm, autoCheckTriggered]);

  const onEmailSubmit = (values: EmailFormValues) => {
    const normalized = values.email.toLowerCase().trim();
    setSubmittedEmail(normalized);
  };

  const onPasswordSubmit = async (values: PasswordFormValues) => {
    if (!submittedEmail) return;
    setIsLoading(true);
    try {
      const result = await loginMutation({
        email: submittedEmail,
        password: values.password,
        slug: loginSubdomain,
      });
      login(result.token);
      setLocation("/");
    } catch (error: unknown) {
      console.error("Login error:", error);
      const message = formatError(error) || "Credenciais inválidas.";
      toast({
        variant: "destructive",
        title: "Erro no login",
        description: message,
      });
    } finally {
      setIsLoading(false);
    }
  };

  const onCreatePasswordSubmit = async (values: CreatePasswordFormValues) => {
    if (!submittedEmail) return;
    setIsLoading(true);
    try {
      const result = await setInitialPasswordMutation({
        email: submittedEmail,
        password: values.password,
        slug: loginSubdomain,
      });
      login(result.token);
      toast({
        title: "Senha criada!",
        description: "Bem-vindo. Sua conta está pronta para uso.",
      });
      setLocation("/");
    } catch (error: unknown) {
      const message =
        formatError(error) || "Não foi possível concluir o primeiro acesso.";
      toast({
        variant: "destructive",
        title: "Erro ao criar senha",
        description: message,
      });
    } finally {
      setIsLoading(false);
    }
  };

  const resetToEmail = () => {
    setStep("email");
    setSubmittedEmail("");
    passwordForm.reset({ password: "" });
    createPasswordForm.reset({ password: "", confirmPassword: "" });
  };

  const isCheckingEmail = !!submittedEmail && loginStatus === undefined;

  const ctName = useMemo(() => ct?.name || "Centro de Treinamento", [ct]);
  const primaryColor = ct?.primaryColor || "#3B82F6";

  if (ct === undefined) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-background">
        <div className="w-full max-w-md p-8 space-y-6">
          <Skeleton className="h-12 w-3/4 mx-auto" />
          <Skeleton className="h-64 w-full" />
        </div>
      </div>
    );
  }

  if (ct === null) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-background p-4 text-center">
        <div>
          <h1 className="text-4xl font-bold mb-4">CT Não Encontrado</h1>
          <p className="text-muted-foreground mb-8">
            O negocio com o identificador <strong>{slug}</strong> não foi
            encontrado.
          </p>
          <div className="mb-8 flex justify-center">
            <PlatformLogo variant="full" height={40} />
          </div>
          <Button onClick={() => setLocation("/login")}>
            Voltar para o AutoFlow
          </Button>
        </div>
      </div>
    );
  }

  const stepTitle =
    step === "email"
      ? "Acesse sua conta"
      : step === "password"
        ? "Bem-vindo de volta"
        : "Crie sua senha";

  const stepSubtitle =
    step === "email"
      ? "Informe seu e-mail para continuar"
      : step === "password"
        ? `Entrando como ${submittedEmail}`
        : `Primeiro acesso — defina sua senha para ${submittedEmail}`;

  return (
    <div className="min-h-screen flex flex-col lg:flex-row bg-background">
      {/* LEFT - Visual Identity */}
      <div className="relative hidden lg:flex lg:w-1/2 flex-col justify-between p-12 overflow-hidden bg-[#050505]">
        <div className="absolute inset-0 overflow-hidden pointer-events-none">
          <div className="absolute top-1/2 left-0 -translate-y-1/2 text-[15vw] font-black text-white/[0.02] select-none tracking-tighter leading-none whitespace-nowrap italic -ml-20">
            AUTOFLOW
          </div>
          <div className="absolute -top-[10%] -right-[10%] w-[50%] h-[50%] bg-primary/10 blur-[120px] rounded-full" />
          <div className="absolute -bottom-[10%] -left-[10%] w-[40%] h-[40%] bg-primary/5 blur-[100px] rounded-full" />

          {ct.landingPage?.hero?.backgroundImage && (
            <div className="absolute inset-0 opacity-20">
              <img
                src={ct.landingPage.hero.backgroundImage}
                alt="Background"
                className="w-full h-full object-cover grayscale"
              />
              <div className="absolute inset-0 bg-linear-to-b from-[#050505] via-transparent to-[#050505]" />
            </div>
          )}
        </div>

        <div className="relative z-10">
          <PlatformLogo variant="full" height={40} />
        </div>

        <div className="relative z-10 max-w-xl mx-auto lg:mx-0">
          <h2 className="text-6xl sm:text-7xl font-black text-white uppercase leading-[1.1] mb-8 tracking-tighter italic pb-2">
            Área do <br />
            <span className="text-transparent bg-clip-text bg-linear-to-r from-primary to-amber-500 inline-block pr-4">
              Membro
            </span>
          </h2>
          <div className="w-20 h-1.5 bg-primary rounded-full mb-8" />
          <p className="text-xl text-gray-400 leading-relaxed font-medium max-w-md">
            Gerencie suas vendas, controle suas visitas em {" "}
            {ctName}. A plataforma definitiva para o sucesso da sua imobiliária.
          </p>
        </div>

        <div className="relative z-10">
          <p className="text-[10px] uppercase tracking-[0.3em] text-gray-600 font-bold">
            DESENVOLVIDO POR AUTOFLOW
          </p>
        </div>
      </div>

      {/* RIGHT - Forms */}
      <div className="flex-1 flex items-center justify-center p-6 sm:p-12 overflow-y-auto bg-background">
        <div className="w-full max-w-md space-y-10 py-8">
          <div className="text-center">
            <div className="mb-10 flex justify-center">
              {ct.logoUrl || ct.logo ? (
                <div className="relative group">
                  <div className="absolute -inset-4 bg-primary/10 blur-xl rounded-full opacity-0 group-hover:opacity-100 transition-opacity duration-500" />
                  <img
                    src={ct.logoUrl || ct.logo}
                    alt={ct.name}
                    className="h-24 w-auto object-contain relative z-10"
                  />
                </div>
              ) : (
                <PlatformLogo
                  variant="mark"
                  height={96}
                  className="mx-auto shadow-2xl shadow-primary/20 rounded-3xl"
                  imgClassName="rounded-3xl"
                />
              )}
            </div>

            <AnimatePresence mode="wait">
              <motion.div
                key={step}
                initial={{ opacity: 0, y: 10 }}
                animate={{ opacity: 1, y: 0 }}
                exit={{ opacity: 0, y: -10 }}
                transition={{ duration: 0.2 }}
                className="space-y-3"
              >
                <h1 className="text-4xl font-black tracking-tight text-foreground uppercase italic leading-none">
                  {stepTitle}
                </h1>
                <p className="text-muted-foreground text-sm font-medium">
                  {stepSubtitle}
                </p>
              </motion.div>
            </AnimatePresence>
          </div>

          <AnimatePresence mode="wait">
            {step === "email" && (
              <motion.div
                key="step-email"
                initial={{ opacity: 0, x: -20 }}
                animate={{ opacity: 1, x: 0 }}
                exit={{ opacity: 0, x: 20 }}
                transition={{ duration: 0.25 }}
              >
                <Form {...emailForm}>
                  <form
                    onSubmit={emailForm.handleSubmit(onEmailSubmit)}
                    className="space-y-6"
                  >
                    <FormField
                      control={emailForm.control}
                      name="email"
                      render={({ field }) => (
                        <FormItem>
                          <FormLabel className="text-xs font-bold uppercase tracking-wider text-muted-foreground">
                            E-mail
                          </FormLabel>
                          <FormControl>
                            <div className="relative">
                              <Mail className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-muted-foreground" />
                              <Input
                                placeholder="seu@email.com"
                                {...field}
                                autoComplete="email"
                                autoFocus
                                className="h-12 pl-10 bg-muted/30 border-border focus-visible:ring-offset-0 focus-visible:ring-1 rounded-xl transition-all"
                                style={
                                  {
                                    "--tw-ring-color": primaryColor,
                                  } as React.CSSProperties
                                }
                              />
                            </div>
                          </FormControl>
                          <FormMessage />
                        </FormItem>
                      )}
                    />

                    <Button
                      type="submit"
                      className="w-full h-12 text-white font-black uppercase tracking-widest transition-all hover:scale-[1.02] active:scale-[0.98] shadow-lg shadow-primary/20 rounded-xl"
                      disabled={isCheckingEmail}
                      style={{
                        background: `linear-gradient(135deg, ${primaryColor} 0%, #2563EB 100%)`,
                      }}
                    >
                      {isCheckingEmail ? (
                        <>
                          <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                          Verificando...
                        </>
                      ) : (
                        "Continuar"
                      )}
                    </Button>
                  </form>
                </Form>
              </motion.div>
            )}

            {step === "password" && (
              <motion.div
                key="step-password"
                initial={{ opacity: 0, x: 20 }}
                animate={{ opacity: 1, x: 0 }}
                exit={{ opacity: 0, x: -20 }}
                transition={{ duration: 0.25 }}
              >
                <Form {...passwordForm}>
                  <form
                    onSubmit={passwordForm.handleSubmit(onPasswordSubmit)}
                    className="space-y-6"
                  >
                    <FormField
                      control={passwordForm.control}
                      name="password"
                      render={({ field }) => (
                        <FormItem>
                          <div className="flex items-center justify-between mb-1">
                            <FormLabel className="text-xs font-bold uppercase tracking-wider text-muted-foreground">
                              Senha
                            </FormLabel>
                            <Link
                              href="/forgot-password"
                              className="text-[10px] font-bold uppercase tracking-widest hover:opacity-80 transition-opacity"
                              style={{ color: primaryColor }}
                            >
                              Esqueceu a senha?
                            </Link>
                          </div>
                          <FormControl>
                            <div className="relative">
                              <Lock className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-muted-foreground" />
                              <Input
                                type={showPwd ? "text" : "password"}
                                placeholder="••••••••"
                                {...field}
                                autoComplete="current-password"
                                autoFocus
                                className="h-12 pl-10 pr-10 bg-muted/30 border-border focus-visible:ring-offset-0 focus-visible:ring-1 rounded-xl transition-all"
                                style={
                                  {
                                    "--tw-ring-color": primaryColor,
                                  } as React.CSSProperties
                                }
                              />
                              <button
                                type="button"
                                onClick={() => setShowPwd(!showPwd)}
                                className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground transition-colors"
                              >
                                {showPwd ? (
                                  <EyeOff className="w-4 h-4" />
                                ) : (
                                  <Eye className="w-4 h-4" />
                                )}
                              </button>
                            </div>
                          </FormControl>
                          <FormMessage />
                        </FormItem>
                      )}
                    />

                    <Button
                      type="submit"
                      className="w-full h-12 text-white font-black uppercase tracking-widest transition-all hover:scale-[1.02] active:scale-[0.98] shadow-lg shadow-primary/20 rounded-xl"
                      disabled={isLoading}
                      style={{
                        background: `linear-gradient(135deg, ${primaryColor} 0%, #2563EB 100%)`,
                      }}
                    >
                      {isLoading ? (
                        <>
                          <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                          Entrando...
                        </>
                      ) : (
                        "Entrar no Painel"
                      )}
                    </Button>

                    <button
                      type="button"
                      onClick={resetToEmail}
                      className="w-full text-center text-[10px] font-bold uppercase tracking-widest text-muted-foreground hover:text-foreground transition-colors"
                    >
                      Usar outro e-mail
                    </button>
                  </form>
                </Form>
              </motion.div>
            )}

            {step === "create-password" && (
              <motion.div
                key="step-create-password"
                initial={{ opacity: 0, x: 20 }}
                animate={{ opacity: 1, x: 0 }}
                exit={{ opacity: 0, x: -20 }}
                transition={{ duration: 0.25 }}
              >
                <div className="mb-6 p-4 rounded-2xl bg-emerald-500/5 border border-emerald-500/20 flex items-start gap-3">
                  <ShieldCheck className="w-5 h-5 text-emerald-500 shrink-0 mt-0.5" />
                  <div>
                    <p className="text-xs font-bold uppercase tracking-wider text-emerald-500 mb-1">
                      Primeiro acesso identificado
                    </p>
                    <p className="text-[11px] text-muted-foreground leading-relaxed">
                      Defina uma senha forte para acessar o painel. Você usará essa
                      senha junto com este e-mail nos próximos logins.
                    </p>
                  </div>
                </div>

                <Form {...createPasswordForm}>
                  <form
                    onSubmit={createPasswordForm.handleSubmit(onCreatePasswordSubmit)}
                    className="space-y-5"
                  >
                    <FormField
                      control={createPasswordForm.control}
                      name="password"
                      render={({ field }) => (
                        <FormItem>
                          <FormLabel className="text-xs font-bold uppercase tracking-wider text-muted-foreground">
                            Nova senha
                          </FormLabel>
                          <FormControl>
                            <div className="relative">
                              <KeyRound className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-muted-foreground" />
                              <Input
                                type={showCreatePwd ? "text" : "password"}
                                placeholder="Mín. 8, com maiúscula, minúscula e número"
                                {...field}
                                autoComplete="new-password"
                                autoFocus
                                className="h-12 pl-10 pr-10 bg-muted/30 border-border focus-visible:ring-offset-0 focus-visible:ring-1 rounded-xl transition-all"
                                style={
                                  {
                                    "--tw-ring-color": primaryColor,
                                  } as React.CSSProperties
                                }
                              />
                              <button
                                type="button"
                                onClick={() => setShowCreatePwd(!showCreatePwd)}
                                className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground transition-colors"
                              >
                                {showCreatePwd ? (
                                  <EyeOff className="w-4 h-4" />
                                ) : (
                                  <Eye className="w-4 h-4" />
                                )}
                              </button>
                            </div>
                          </FormControl>
                          <FormMessage />
                        </FormItem>
                      )}
                    />

                    <FormField
                      control={createPasswordForm.control}
                      name="confirmPassword"
                      render={({ field }) => (
                        <FormItem>
                          <FormLabel className="text-xs font-bold uppercase tracking-wider text-muted-foreground">
                            Confirmar senha
                          </FormLabel>
                          <FormControl>
                            <div className="relative">
                              <KeyRound className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-muted-foreground" />
                              <Input
                                type={showCreatePwd ? "text" : "password"}
                                placeholder="Repita a senha"
                                {...field}
                                autoComplete="new-password"
                                className="h-12 pl-10 bg-muted/30 border-border focus-visible:ring-offset-0 focus-visible:ring-1 rounded-xl transition-all"
                                style={
                                  {
                                    "--tw-ring-color": primaryColor,
                                  } as React.CSSProperties
                                }
                              />
                            </div>
                          </FormControl>
                          <FormMessage />
                        </FormItem>
                      )}
                    />

                    <Button
                      type="submit"
                      className="w-full h-12 text-white font-black uppercase tracking-widest transition-all hover:scale-[1.02] active:scale-[0.98] shadow-lg shadow-primary/20 rounded-xl"
                      disabled={isLoading}
                      style={{
                        background: `linear-gradient(135deg, ${primaryColor} 0%, #2563EB 100%)`,
                      }}
                    >
                      {isLoading ? (
                        <>
                          <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                          Criando senha...
                        </>
                      ) : (
                        "Criar minha senha"
                      )}
                    </Button>

                    <button
                      type="button"
                      onClick={resetToEmail}
                      className="w-full text-center text-[10px] font-bold uppercase tracking-widest text-muted-foreground hover:text-foreground transition-colors"
                    >
                      Usar outro e-mail
                    </button>
                  </form>
                </Form>
              </motion.div>
            )}
          </AnimatePresence>
        </div>
      </div>
    </div>
  );
}
