import React, { useState, useEffect } from "react";
import { useLocation } from "wouter";
import { useMutation, useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { useToast } from "@/hooks/use-toast";
import {
  Loader2,
  AlertCircle,
  Eye,
  EyeOff,
  Globe,
  Check,
  X,
} from "lucide-react";
import { useForm, useWatch } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import * as z from "zod";
import {
  Form,
  FormControl,
  FormField,
  FormItem,
  FormLabel,
  FormMessage,
  FormDescription,
} from "@/components/ui/form";
import { motion, AnimatePresence } from "framer-motion";
import { cn } from "@/lib/utils";
import { generateSubdomainSlug } from "@/lib/subdomain";
import {
  AuthMarketingPanel,
  AuthWordmark,
} from "@/components/auth/AuthMarketingPanel";
import {
  PLATFORM_NAME,
  formatSubdomainHost,
  buildTenantLoginUrl,
} from "@/lib/platform";

const firstAccessSchema = z.object({
  email: z.string().email("E-mail inválido"),
  token: z.string().min(1, "O token de convite é obrigatório"),
  name: z.string().min(3, "Nome deve ter pelo menos 3 caracteres"),
  ctName: z
    .string()
    .min(3, "O nome da casa de leilão deve ter pelo menos 3 caracteres")
    .optional()
    .or(z.literal("")),
  subdomain: z
    .string()
    .min(2, "O subdomínio deve ter pelo menos 2 caracteres")
    .regex(/^[a-z0-9]+$/, "Use apenas letras minúsculas e números")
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
});

type FirstAccessFormValues = z.infer<typeof firstAccessSchema>;

export default function FirstAccess() {
  const [isLoading, setIsLoading] = useState(false);
  const [isValidating, setIsValidating] = useState(false);
  const [invitationValid, setInvitationValid] = useState<boolean | null>(null);
  const [validationMessage, setValidationMessage] = useState("");
  const [needsCT, setNeedsCT] = useState(false);
  const [showPwd, setShowPwd] = useState(false);
  const [isSubdomainAvailable, setIsSubdomainAvailable] = useState<boolean | null>(
    null,
  );
  const [isCheckingSubdomain, setIsCheckingSubdomain] = useState(false);

  const [, setLocation] = useLocation();
  const { toast } = useToast();
  const { login } = useAuth();

  const validateMutation = useMutation(api.invitations.validateInvitationToken);
  const completeMutation = useMutation(api.invitations.completeFirstAccess);

  const form = useForm<FirstAccessFormValues>({
    resolver: zodResolver(firstAccessSchema),
    defaultValues: {
      email: "",
      token: "",
      name: "",
      ctName: "",
      subdomain: "",
      password: "",
    },
  });

  const subdomainValue = useWatch({ control: form.control, name: "subdomain" });
  const [isSubdomainTouched, setIsSubdomainTouched] = useState(false);
  const [hasInviteFromUrl, setHasInviteFromUrl] = useState(false);

  useEffect(() => {
    document.title = `Primeiro acesso — ${PLATFORM_NAME}`;
  }, []);

  useEffect(() => {
    if (subdomainValue && subdomainValue.length >= 2) {
      setIsCheckingSubdomain(true);
      const timer = setTimeout(() => {
        setIsCheckingSubdomain(false);
      }, 500);
      return () => clearTimeout(timer);
    }
    setIsSubdomainAvailable(null);
    setIsCheckingSubdomain(false);
    return undefined;
  }, [subdomainValue]);

  const checkResult = useQuery(
    api.cts.checkSubdomainAvailability,
    subdomainValue && subdomainValue.length >= 2
      ? { subdomain: subdomainValue }
      : "skip",
  );

  useEffect(() => {
    if (subdomainValue && subdomainValue.length >= 2 && checkResult !== undefined) {
      setIsSubdomainAvailable(checkResult.available);
    } else {
      setIsSubdomainAvailable(null);
    }
  }, [checkResult, subdomainValue]);

  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    const email = params.get("email");
    const token = params.get("token");

    if (email && token) {
      setHasInviteFromUrl(true);
      form.setValue("email", email);
      form.setValue("token", token);

      const autoValidate = async () => {
        setIsValidating(true);
        try {
          const result = await validateMutation({ email, token });
          if (result.valid) {
            setInvitationValid(true);
            setNeedsCT(!result.invitation?.ctId);
            setValidationMessage(
              "Convite validado! Defina seus dados de acesso abaixo.",
            );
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
      void autoValidate();
    }
  }, [form, validateMutation]);

  const handleValidate = async () => {
    const email = form.getValues("email");
    const token = form.getValues("token");

    if (!email || !token) {
      toast({
        variant: "destructive",
        title: "Campos incompletos",
        description: "Preencha o e-mail e o token para validar.",
      });
      return;
    }

    setIsValidating(true);
    try {
      const result = await validateMutation({ email, token });
      if (result.valid) {
        setInvitationValid(true);
        setNeedsCT(!result.invitation?.ctId);
        setValidationMessage(
          "Convite validado! Defina seus dados de acesso abaixo.",
        );
        toast({ title: "Convite válido", description: "Continue preenchendo seus dados." });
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

  const onSubmit = async (values: FirstAccessFormValues) => {
    if (needsCT && !values.ctName) {
      form.setError("ctName", {
        message: "O nome da casa de leilão é obrigatório para o primeiro acesso.",
      });
      return;
    }

    if (needsCT && !values.subdomain) {
      form.setError("subdomain", {
        message: "O subdomínio é obrigatório para o primeiro acesso.",
      });
      return;
    }

    if (needsCT && isSubdomainAvailable === false) {
      form.setError("subdomain", { message: "Este subdomínio não está disponível." });
      return;
    }

    setIsLoading(true);
    try {
      const result = await completeMutation({
        email: values.email,
        token: values.token,
        name: values.name,
        password: values.password,
        ctName: values.ctName || undefined,
        subdomain: values.subdomain || undefined,
      });

      login(result.token);
      toast({
        title: "Conta ativada!",
        description: `Bem-vindo ao ${PLATFORM_NAME}.`,
      });

      if (result.subdomain) {
        const queryParams = `?token=${result.token}&firstAccess=true`;
        window.location.href = buildTenantLoginUrl(result.subdomain, queryParams);
      } else {
        setLocation("/");
      }
    } catch (error: unknown) {
      toast({
        variant: "destructive",
        title: "Erro na ativação",
        description:
          error instanceof Error
            ? error.message
            : "Não foi possível ativar sua conta.",
      });
    } finally {
      setIsLoading(false);
    }
  };

  const subdomainPreview =
    subdomainValue && subdomainValue.length >= 2
      ? formatSubdomainHost(subdomainValue)
      : null;

  return (
    <div className="min-h-screen grid lg:grid-cols-2 bg-background overflow-hidden">
      <AuthMarketingPanel
        headline={
          <>
            Sua operação no{" "}
            <span className="text-primary">AutoFlow</span> começa aqui.
          </>
        }
        subtitle="Controle veículos, custos, FIPE e lucro em uma plataforma feita para casas de leilão."
        footer={`Configure sua conta e comece a gerenciar seu estoque · ${PLATFORM_NAME}`}
      />

      <div className="flex flex-col h-full lg:overflow-y-auto custom-scrollbar bg-background">
        <div className="flex-1 flex flex-col justify-center p-6 sm:p-12 lg:p-16 max-w-xl mx-auto w-full">
          <div className="mb-10 flex flex-col items-center lg:items-start">
            <AuthWordmark />
          </div>

          <div className="space-y-2 mb-10 text-center lg:text-left">
            <span className="text-xs uppercase tracking-[0.3em] text-primary">
              Ativação de conta
            </span>
            <h2 className="text-3xl sm:text-4xl font-bold tracking-tight text-foreground">
              Primeiro acesso
            </h2>
            <p className="text-muted-foreground font-medium">
              Valide seu convite e configure o acesso à sua casa de leilão.
            </p>
          </div>

          <Form {...form}>
            <form onSubmit={form.handleSubmit(onSubmit)} className="space-y-6">
              <AnimatePresence mode="wait">
                {hasInviteFromUrl && isValidating && invitationValid === null ? (
                  <motion.div
                    key="validating-invite"
                    initial={{ opacity: 0 }}
                    animate={{ opacity: 1 }}
                    className="flex flex-col items-center justify-center gap-4 py-16 text-center"
                  >
                    <Loader2 className="h-10 w-10 animate-spin text-primary" />
                    <div className="space-y-1">
                      <p className="font-medium">Validando seu convite...</p>
                      <p className="text-sm text-muted-foreground">
                        Aguarde enquanto confirmamos seu acesso ao AutoFlow.
                      </p>
                    </div>
                  </motion.div>
                ) : !invitationValid ? (
                  <motion.div
                    key="validation-step"
                    initial={{ opacity: 0, y: 10 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, x: -20 }}
                    className="space-y-5"
                  >
                    <FormField
                      control={form.control}
                      name="email"
                      render={({ field }) => (
                        <FormItem className="space-y-1.5">
                          <FormLabel className="text-muted-foreground text-xs font-bold uppercase tracking-wider">
                            E-mail
                          </FormLabel>
                          <FormControl>
                            <Input
                              placeholder="seu@email.com"
                              {...field}
                              className="h-12 bg-card border-border focus:border-primary/50 transition-all rounded-xl"
                            />
                          </FormControl>
                          <FormMessage className="text-destructive text-[10px] font-bold uppercase" />
                        </FormItem>
                      )}
                    />
                    <FormField
                      control={form.control}
                      name="token"
                      render={({ field }) => (
                        <FormItem className="space-y-1.5">
                          <FormLabel className="text-muted-foreground text-xs font-bold uppercase tracking-wider">
                            Token de convite
                          </FormLabel>
                          <FormControl>
                            <Input
                              placeholder="Código do convite"
                              {...field}
                              className="h-12 bg-card border-border focus:border-primary/50 transition-all font-mono tracking-widest uppercase rounded-xl"
                            />
                          </FormControl>
                          <FormMessage className="text-destructive text-[10px] font-bold uppercase" />
                          <FormDescription className="text-[10px] text-muted-foreground font-medium">
                            Verifique o e-mail de convite enviado para você.
                          </FormDescription>
                        </FormItem>
                      )}
                    />

                    {invitationValid === false && (
                      <motion.div
                        initial={{ opacity: 0, scale: 0.95 }}
                        animate={{ opacity: 1, scale: 1 }}
                        className="p-4 rounded-2xl bg-destructive/5 border border-destructive/20 flex items-start gap-3"
                      >
                        <AlertCircle className="w-5 h-5 text-destructive shrink-0 mt-0.5" />
                        <p className="text-xs text-destructive font-bold uppercase tracking-tight">
                          {validationMessage}
                        </p>
                      </motion.div>
                    )}

                    <Button
                      type="button"
                      onClick={handleValidate}
                      className="w-full h-12 text-sm font-bold uppercase tracking-widest rounded-xl shadow-glow"
                      disabled={isValidating}
                    >
                      {isValidating ? (
                        <>
                          <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                          Validando convite...
                        </>
                      ) : (
                        "Validar acesso"
                      )}
                    </Button>
                  </motion.div>
                ) : (
                  <motion.div
                    key="account-step"
                    initial={{ opacity: 0, x: 20 }}
                    animate={{ opacity: 1, x: 0 }}
                    className="space-y-6"
                  >
                    <div className="grid gap-5">
                      <FormField
                        control={form.control}
                        name="name"
                        render={({ field }) => (
                          <FormItem className="space-y-1.5">
                            <FormLabel className="text-muted-foreground text-xs font-bold uppercase tracking-wider">
                              Nome do responsável
                            </FormLabel>
                            <FormControl>
                              <Input
                                placeholder="Seu nome completo"
                                {...field}
                                className="h-12 bg-card border-border rounded-xl focus:border-primary/50"
                              />
                            </FormControl>
                            <FormMessage className="text-destructive text-[10px] font-bold" />
                          </FormItem>
                        )}
                      />

                      {needsCT && (
                        <>
                          <FormField
                            control={form.control}
                            name="ctName"
                            render={({ field }) => (
                              <FormItem className="space-y-1.5">
                                <FormLabel className="text-muted-foreground text-xs font-bold uppercase tracking-wider">
                                  Nome da casa de leilão
                                </FormLabel>
                                <FormControl>
                                  <Input
                                    placeholder="Ex: Leilões Silva"
                                    {...field}
                                    onChange={(e) => {
                                      field.onChange(e);
                                      if (!isSubdomainTouched) {
                                        const slug = generateSubdomainSlug(
                                          e.target.value,
                                        );
                                        form.setValue("subdomain", slug, {
                                          shouldValidate: true,
                                          shouldDirty: true,
                                        });
                                      }
                                    }}
                                    className="h-12 bg-card border-border rounded-xl focus:border-primary/50"
                                  />
                                </FormControl>
                                <FormMessage className="text-destructive text-[10px] font-bold" />
                              </FormItem>
                            )}
                          />

                          <FormField
                            control={form.control}
                            name="subdomain"
                            render={({ field }) => (
                              <FormItem className="space-y-1.5">
                                <FormLabel className="text-muted-foreground text-xs font-bold uppercase tracking-wider">
                                  Subdomínio da sua conta
                                </FormLabel>
                                <FormControl>
                                  <div className="relative group">
                                    <div className="absolute left-4 top-1/2 -translate-y-1/2 text-muted-foreground group-focus-within:text-primary transition-colors">
                                      <Globe size={16} />
                                    </div>
                                    <Input
                                      placeholder="gerado automaticamente"
                                      {...field}
                                      onChange={(e) => {
                                        field.onChange(e);
                                        setIsSubdomainTouched(true);
                                      }}
                                      className={cn(
                                        "h-12 bg-card border-border pl-12 pr-12 rounded-xl focus:border-primary/50",
                                        isSubdomainAvailable === true &&
                                          "border-emerald-500/30",
                                        isSubdomainAvailable === false &&
                                          "border-destructive/30",
                                      )}
                                    />
                                    <div className="absolute right-4 top-1/2 -translate-y-1/2 flex items-center">
                                      {isCheckingSubdomain && (
                                        <Loader2 className="w-4 h-4 animate-spin text-primary" />
                                      )}
                                      {!isCheckingSubdomain &&
                                        isSubdomainAvailable === true && (
                                          <Check className="w-4 h-4 text-emerald-500" />
                                        )}
                                      {!isCheckingSubdomain &&
                                        isSubdomainAvailable === false && (
                                          <X className="w-4 h-4 text-destructive" />
                                        )}
                                    </div>
                                  </div>
                                </FormControl>
                                <FormMessage className="text-destructive text-[10px] font-bold" />
                                {subdomainPreview && (
                                  <FormDescription className="text-[10px] font-mono text-primary/70 bg-primary/5 p-2 rounded-lg border border-primary/10 text-center">
                                    {subdomainPreview}
                                  </FormDescription>
                                )}
                              </FormItem>
                            )}
                          />
                        </>
                      )}

                      <FormField
                        control={form.control}
                        name="password"
                        render={({ field }) => (
                          <FormItem className="space-y-1.5">
                            <FormLabel className="text-muted-foreground text-xs font-bold uppercase tracking-wider">
                              Sua senha
                            </FormLabel>
                            <FormControl>
                              <div className="relative">
                                <Input
                                  type={showPwd ? "text" : "password"}
                                  placeholder="••••••••"
                                  {...field}
                                  className="h-12 bg-card border-border rounded-xl focus:border-primary/50 pr-10"
                                />
                                <button
                                  type="button"
                                  onClick={() => setShowPwd(!showPwd)}
                                  className="absolute right-3 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground transition-colors"
                                >
                                  {showPwd ? <EyeOff size={16} /> : <Eye size={16} />}
                                </button>
                              </div>
                            </FormControl>
                            <FormMessage className="text-destructive text-[10px] font-bold" />
                          </FormItem>
                        )}
                      />
                    </div>

                    <div className="pt-4">
                      <Button
                        type="submit"
                        className="w-full h-14 text-sm font-bold uppercase tracking-widest rounded-xl shadow-glow"
                        disabled={isLoading}
                      >
                        {isLoading ? (
                          <>
                            <Loader2 className="mr-2 h-5 w-5 animate-spin" />
                            Ativando conta...
                          </>
                        ) : (
                          "Acessar o AutoFlow"
                        )}
                      </Button>
                    </div>
                  </motion.div>
                )}
              </AnimatePresence>
            </form>
          </Form>
        </div>
      </div>
    </div>
  );
}
