import React, { useState } from "react";
import { useLocation, Link } from "wouter";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { useToast } from "@/hooks/use-toast";
import { Loader2, ArrowLeft, Eye, EyeOff } from "lucide-react";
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
import { CheckCircle2, AlertCircle } from "lucide-react";
import { formatError } from "@/lib/utils";
import {
  AuthMarketingPanel,
  AuthWordmark,
} from "@/components/auth/AuthMarketingPanel";
import { PLATFORM_NAME, AUTH_TOKEN_KEY } from "@/lib/platform";
import { buildTenantLoginUrl } from "@/lib/urls";

const loginSchema = z.object({
  email: z.string().email("E-mail inválido"),
  password: z.string().min(6, "A senha deve ter pelo menos 6 caracteres"),
});

const firstAccessSchema = z
  .object({
    email: z.string().email("E-mail inválido"),
    token: z.string().min(1, "O token de convite é obrigatório"),
    name: z.string().min(3, "Nome deve ter pelo menos 3 caracteres"),
    ctName: z
      .string()
      .min(3, "O nome da casa de leilão deve ter pelo menos 3 caracteres")
      .optional()
      .or(z.literal("")),
    password: z
      .string()
      .min(8, "A senha deve ter pelo menos 8 caracteres")
      .regex(/[A-Z]/, "A senha deve conter pelo menos uma letra maiúscula")
      .regex(/[a-z]/, "A senha deve conter pelo menos uma letra minúscula")
      .regex(/\d/, "A senha deve conter pelo menos um número")
      .regex(
        /[!@#$%^&*(),.?":{}|<>]/,
        "A senha deve conter pelo menos um caractere especial",
      ),
    confirmPassword: z.string(),
  })
  .refine((data) => data.password === data.confirmPassword, {
    message: "As senhas não coincidem",
    path: ["confirmPassword"],
  });

type LoginFormValues = z.infer<typeof loginSchema>;
type FirstAccessFormValues = z.infer<typeof firstAccessSchema>;

export default function Login() {
  const [isLoading, setIsLoading] = useState(false);
  const [showPwd, setShowPwd] = useState(false);
  const [mode] = useState<"signin" | "first-access">("signin");

  const [, setLocation] = useLocation();
  const [invitationValid, setInvitationValid] = useState<boolean | null>(null);
  const [validationMessage, setValidationMessage] = useState("");
  const [needsCT, setNeedsCT] = useState(false);
  const [isValidating, setIsValidating] = useState(false);

  const { toast } = useToast();
  const { login, user, token } = useAuth();

  const loginMutation = useMutation(api.auth.login);
  const validateInvitationMutation = useMutation(api.invitations.validateInvitationToken);
  const completeFirstAccessMutation = useMutation(api.invitations.completeFirstAccess);

  const loginForm = useForm<LoginFormValues>({
    resolver: zodResolver(loginSchema),
    defaultValues: {
      email: "",
      password: "",
    },
  });

  const firstAccessForm = useForm<FirstAccessFormValues>({
    resolver: zodResolver(firstAccessSchema),
    defaultValues: {
      email: "",
      token: "",
      name: "",
      ctName: "",
      password: "",
      confirmPassword: "",
    },
  });

  React.useEffect(() => {
    document.title = `Entrar — ${PLATFORM_NAME}`;
  }, []);

  React.useEffect(() => {
    if (user) {
      setLocation("/");
      return;
    }

    const params = new URLSearchParams(window.location.search);
    const urlToken = params.get("token");
    if (urlToken && !user && token === urlToken) {
      console.error("Auto-login failed: invalid or expired token");
      toast({
        variant: "destructive",
        title: "Falha no login automático",
        description:
          "Seu token de acesso é inválido ou expirou. Por favor, entre manualmente.",
      });
      localStorage.removeItem(AUTH_TOKEN_KEY);
      window.history.replaceState({}, document.title, window.location.pathname);
    } else if (urlToken && !token) {
      login(urlToken);
    }
  }, [user, token, setLocation, login, toast]);

  const onLoginSubmit = async (values: LoginFormValues) => {
    setIsLoading(true);
    try {
      const result = await loginMutation({
        email: values.email,
        password: values.password,
      });

      login(result.token);
    } catch (error: unknown) {
      console.error("Login error:", error);
      toast({
        variant: "destructive",
        title: "Erro no login",
        description:
          formatError(error) || "Credenciais inválidas ou servidor indisponível.",
      });
    } finally {
      setIsLoading(false);
    }
  };

  const handleValidateInvitation = async () => {
    const email = firstAccessForm.getValues("email");
    const tokenValue = firstAccessForm.getValues("token");

    if (!email || !tokenValue) {
      toast({
        variant: "destructive",
        title: "Campos incompletos",
        description: "Por favor, preencha o e-mail e o token para validar.",
      });
      return;
    }

    setIsValidating(true);
    try {
      const result = await validateInvitationMutation({ email, token: tokenValue });
      if (result.valid) {
        setInvitationValid(true);
        setNeedsCT(!result.invitation?.ctId);
        setValidationMessage("Convite validado! Agora defina seus dados de acesso.");
      } else {
        setInvitationValid(false);
        setValidationMessage(result.message || "Convite inválido ou expirado.");
      }
    } catch {
      setInvitationValid(false);
      setValidationMessage("Erro ao validar convite.");
    } finally {
      setIsValidating(false);
    }
  };

  const onFirstAccessSubmit = async (values: FirstAccessFormValues) => {
    if (needsCT && !values.ctName) {
      firstAccessForm.setError("ctName", {
        message: "O nome da casa de leilão é obrigatório.",
      });
      return;
    }

    setIsLoading(true);
    try {
      const result = await completeFirstAccessMutation({
        email: values.email,
        token: values.token,
        name: values.name,
        password: values.password,
        ctName: values.ctName || undefined,
      });

      login(result.token);
      toast({
        title: "Conta ativada!",
        description: `Bem-vindo ao ${PLATFORM_NAME}!`,
      });

      if (result.subdomain) {
        const queryParams = `?token=${result.token}&firstAccess=true`;
        window.location.href = buildTenantLoginUrl(result.subdomain, queryParams);
      } else {
        setLocation("/onboarding");
      }
    } catch (error: unknown) {
      toast({
        variant: "destructive",
        title: "Erro ao ativar conta",
        description:
          error instanceof Error
            ? error.message
            : "Ocorreu um erro ao processar sua solicitação.",
      });
    } finally {
      setIsLoading(false);
    }
  };

  return (
    <div className="min-h-screen grid lg:grid-cols-2 bg-background">
      <AuthMarketingPanel
        headline={
          mode === "signin" ? (
            <>
              Sua operação de leilões{" "}
              <span className="text-primary">continua aqui</span>
            </>
          ) : (
            <>
              <span className="text-primary">começa agora</span>
            </>
          )
        }
        subtitle={
          mode === "signin"
            ? "Controle veículos, custos, FIPE e lucro em uma plataforma feita para casas de leilão."
            : "Ative sua conta e comece a cadastrar veículos em minutos."
        }
        footer={`Feito para o sucesso da sua operação · ${PLATFORM_NAME}`}
      />

      <div className="relative flex items-center justify-center p-6 sm:p-12 overflow-y-auto">

        <div className="lg:hidden absolute top-6 left-1/2 -translate-x-1/2">
          <AuthWordmark className="items-center" />
        </div>

        <motion.div
          key={mode}
          initial={{ opacity: 0, x: 20 }}
          animate={{ opacity: 1, x: 0 }}
          transition={{ duration: 0.4 }}
          className="w-full max-w-md my-12"
        >
          <span className="text-xs uppercase tracking-[0.3em] text-primary">
            {mode === "signin" ? "Acesso restrito" : "Ativação de conta"}
          </span>
          <h1 className="text-3xl sm:text-4xl font-bold mt-2 leading-tight">
            {mode === "signin" ? (
              <>
                Acesse sua <span className="text-primary">conta</span>
              </>
            ) : (
              <>
                Primeiro <span className="text-primary">acesso</span>
              </>
            )}
          </h1>
          <p className="mt-3 text-muted-foreground">
            {mode === "signin"
              ? "Entre com seus dados para gerenciar seus veículos"
              : "Valide seu convite e configure sua senha"}
          </p>

          <AnimatePresence>
            <motion.div
                initial={{ opacity: 0, height: 0 }}
                animate={{ opacity: 1, height: "auto" }}
                exit={{ opacity: 0, height: 0 }}
                className="overflow-hidden"
              >
                <div className="my-8 flex items-center gap-4">
                  <div className="h-px flex-1 bg-border/60" />
                  <span className="text-[10px] font-black uppercase tracking-[0.2em] text-muted-foreground/60">
                    Ou acesse sua conta
                  </span>
                  <div className="h-px flex-1 bg-border/60" />
                </div>

                {mode === "signin" ? (
                  <Form {...loginForm}>
                    <form
                      onSubmit={loginForm.handleSubmit(onLoginSubmit)}
                      className="mt-8 space-y-4"
                    >
                      <FormField
                        control={loginForm.control}
                        name="email"
                        render={({ field }) => (
                          <FormItem>
                            <FormLabel>E-mail</FormLabel>
                            <FormControl>
                              <Input
                                placeholder="voce@email.com"
                                {...field}
                                autoComplete="email"
                                className="h-12 bg-card/40 focus-visible:ring-primary"
                              />
                            </FormControl>
                            <FormMessage />
                          </FormItem>
                        )}
                      />
                      <FormField
                        control={loginForm.control}
                        name="password"
                        render={({ field }) => (
                          <FormItem>
                            <div className="flex items-center justify-between">
                              <FormLabel>Senha</FormLabel>
                              <Link
                                href="/forgot-password"
                                className="text-xs text-muted-foreground hover:text-primary transition"
                              >
                                Esqueci a senha
                              </Link>
                            </div>
                            <FormControl>
                              <div className="relative">
                                <Input
                                  type={showPwd ? "text" : "password"}
                                  placeholder="••••••••"
                                  {...field}
                                  autoComplete="current-password"
                                  className="h-12 pr-11 bg-card/40 focus-visible:ring-primary"
                                />
                                <button
                                  type="button"
                                  onClick={() => setShowPwd((v) => !v)}
                                  className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground transition"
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
                        className="w-full h-12 font-semibold shadow-glow mt-2"
                        disabled={isLoading}
                      >
                        {isLoading ? (
                          <>
                            <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                            Entrando...
                          </>
                        ) : (
                          "Entrar"
                        )}
                      </Button>
                    </form>
                  </Form>
                ) : (
                  <Form {...firstAccessForm}>
                    <form
                      onSubmit={firstAccessForm.handleSubmit(onFirstAccessSubmit)}
                      className="mt-8 space-y-4"
                    >
                      <div className="grid grid-cols-1 gap-4">
                        <FormField
                          control={firstAccessForm.control}
                          name="email"
                          render={({ field }) => (
                            <FormItem>
                              <FormLabel>E-mail</FormLabel>
                              <FormControl>
                                <Input
                                  placeholder="seu@email.com"
                                  {...field}
                                  disabled={invitationValid === true}
                                  className="h-12 bg-card/40"
                                />
                              </FormControl>
                              <FormMessage />
                            </FormItem>
                          )}
                        />
                        <FormField
                          control={firstAccessForm.control}
                          name="token"
                          render={({ field }) => (
                            <FormItem>
                              <FormLabel>Token de convite</FormLabel>
                              <FormControl>
                                <Input
                                  placeholder="Cole seu token aqui"
                                  {...field}
                                  disabled={invitationValid === true}
                                  className="h-12 bg-card/40"
                                />
                              </FormControl>
                              <FormMessage />
                            </FormItem>
                          )}
                        />
                      </div>

                      {invitationValid !== true && (
                        <Button
                          type="button"
                          variant="outline"
                          className="w-full h-12 border-primary/50 text-primary hover:bg-primary/5"
                          onClick={handleValidateInvitation}
                          disabled={isValidating}
                        >
                          {isValidating ? (
                            <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                          ) : null}
                          Validar convite
                        </Button>
                      )}

                      {invitationValid === false && (
                        <div className="p-3 bg-red-500/10 border border-red-500/20 rounded-md flex items-center gap-2 text-red-500 text-sm">
                          <AlertCircle className="h-4 w-4" />
                          {validationMessage}
                        </div>
                      )}

                      {invitationValid === true && (
                        <div className="space-y-4 animate-in slide-in-from-top duration-300">
                          <div className="p-3 bg-green-500/10 border border-green-500/20 rounded-md flex items-center gap-2 text-green-500 text-sm mb-4">
                            <CheckCircle2 className="h-4 w-4" />
                            {validationMessage}
                          </div>

                          {needsCT && (
                            <FormField
                              control={firstAccessForm.control}
                              name="ctName"
                              render={({ field }) => (
                                <FormItem>
                                  <FormLabel>Nome da casa de leilão</FormLabel>
                                  <FormControl>
                                    <Input
                                      placeholder="Ex: Imóveis Silva..."
                                      {...field}
                                      className="h-12 bg-card/40"
                                    />
                                  </FormControl>
                                  <FormMessage />
                                </FormItem>
                              )}
                            />
                          )}

                          <FormField
                            control={firstAccessForm.control}
                            name="name"
                            render={({ field }) => (
                              <FormItem>
                                <FormLabel>Nome completo</FormLabel>
                                <FormControl>
                                  <Input
                                    placeholder="Como gostaria de ser chamado"
                                    {...field}
                                    className="h-12 bg-card/40"
                                  />
                                </FormControl>
                                <FormMessage />
                              </FormItem>
                            )}
                          />

                          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                            <FormField
                              control={firstAccessForm.control}
                              name="password"
                              render={({ field }) => (
                                <FormItem>
                                  <FormLabel>Nova senha</FormLabel>
                                  <FormControl>
                                    <Input
                                      type="password"
                                      placeholder="••••••••"
                                      {...field}
                                      className="h-12 bg-card/40"
                                    />
                                  </FormControl>
                                  <FormMessage />
                                </FormItem>
                              )}
                            />
                            <FormField
                              control={firstAccessForm.control}
                              name="confirmPassword"
                              render={({ field }) => (
                                <FormItem>
                                  <FormLabel>Confirmar senha</FormLabel>
                                  <FormControl>
                                    <Input
                                      type="password"
                                      placeholder="••••••••"
                                      {...field}
                                      className="h-12 bg-card/40"
                                    />
                                  </FormControl>
                                  <FormMessage />
                                </FormItem>
                              )}
                            />
                          </div>

                          <Button
                            type="submit"
                            className="w-full h-12 font-semibold shadow-glow"
                            disabled={isLoading}
                          >
                            {isLoading ? (
                              <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                            ) : null}
                            Concluir ativação
                          </Button>
                        </div>
                      )}
                    </form>
                  </Form>
                )}
              </motion.div>
          </AnimatePresence>
        </motion.div>
      </div>
    </div>
  );
}
