"use client";

import { useState, useEffect } from "react";
import { motion, AnimatePresence } from "motion/react";
import { z } from "zod";
import { toast } from "sonner";
import {
  Check,
  Loader2,
  MessageCircle,
  PartyPopper,
  Copy,
  Camera,
  LogOut,
  Lock,
  Mail,
  Phone,
  User,
  Award,
  Shield,
  CircleCheck,
  RefreshCw,
  QrCode
} from "lucide-react";
import { Reveal, SpotlightArea } from "@/components/on-itapipoca/motion-ui";
import { contato, evento, modalidadesInscricao } from "@/app/on-itapipoca/data/event";

interface UserType {
  _id: string;
  name: string;
  email: string;
  role: string;
  photoUrl?: string;
  phone?: string;
}

interface RegistrationType {
  registered: boolean;
  registrationId?: string;
  status?: string;
  belt?: string;
  academy?: string;
  weight?: string;
  modality?: string;
  notes?: string;
  member?: {
    id: string;
    name: string;
    email: string;
    phone: string;
    photoUrl: string;
  };
  payment?: {
    id: string;
    status: string;
    qrCode: string;
    qrCodeBase64: string;
    ticketUrl: string;
    amount: number;
  } | null;
}

interface Campos {
  academia: string;
  faixa: string;
  modalidade: string;
  peso: string;
  observacoes: string;
}

type Erros = Partial<Record<keyof Campos, string>>;

const faixas = ["Branca", "Azul", "Roxa", "Marrom", "Preta"];

const vazio: Campos = {
  academia: "",
  faixa: "",
  modalidade: "",
  peso: "",
  observacoes: "",
};

function linkWhatsApp(r: RegistrationType) {
  if (!r.member) return "";
  const texto = [
    `Ficha de Inscrição — ${evento.nome} ${evento.edicao}`,
    `Nome: ${r.member.name}`,
    `E-mail: ${r.member.email}`,
    `Telefone: ${r.member.phone}`,
    `Academia: ${r.academy}`,
    `Faixa: ${r.belt}`,
    `Modalidade: ${r.modality}`,
    `Peso: ${r.weight} kg`,
    r.notes ? `Obs: ${r.notes}` : "",
  ]
    .filter(Boolean)
    .join("\n");
  return `https://wa.me/${contato.whatsapp}?text=${encodeURIComponent(texto)}`;
}

export function FormInscricao() {
  // Estados de Autenticação e Usuário
  const [user, setUser] = useState<UserType | null>(null);
  const [authMode, setAuthMode] = useState<"login" | "register">("login");
  const [loadingUser, setLoadingUser] = useState(true);
  const [enviandoAuth, setEnviandoAuth] = useState(false);

  // Campos dos formulários de Auth
  const [nameAuth, setNameAuth] = useState("");
  const [emailAuth, setEmailAuth] = useState("");
  const [phoneAuth, setPhoneAuth] = useState("");
  const [passwordAuth, setPasswordAuth] = useState("");

  // Estados de Inscrição
  const [registration, setRegistration] = useState<RegistrationType | null>(null);
  const [loadingRegistration, setLoadingRegistration] = useState(false);
  const [dados, setDados] = useState<Campos>(vazio);
  const [photoUrl, setPhotoUrl] = useState("");
  const [uploadingPhoto, setUploadingPhoto] = useState(false);
  const [erros, setErros] = useState<Erros>({});
  const [enviando, setEnviando] = useState(false);
  const [copiado, setCopiado] = useState(false);

  // Verifica a sessão na montagem
  useEffect(() => {
    checkAuth();
  }, []);

  const checkAuth = async () => {
    try {
      const res = await fetch("/api/auth/me");
      const data = await res.json();
      if (data.success && data.authenticated && data.user) {
        setUser(data.user);
        await fetchRegistration();
      } else {
        setUser(null);
        setRegistration(null);
      }
    } catch (err) {
      console.error("Erro checkAuth:", err);
    } finally {
      setLoadingUser(false);
    }
  };

  const fetchRegistration = async () => {
    setLoadingRegistration(true);
    try {
      const res = await fetch("/api/auth/get-registration");
      const data = await res.json();
      if (data.success && data.registration) {
        setRegistration(data.registration);
        if (data.registration.registered) {
          setPhotoUrl(data.registration.member.photoUrl || "");
          // Preenche os dados caso o usuário precise editar ou ver
          setDados({
            academia: data.registration.academy || "",
            faixa: data.registration.belt || "",
            modalidade: data.registration.modality || "",
            peso: data.registration.weight || "",
            observacoes: data.registration.notes || "",
          });
        } else if (data.registration.member) {
          // Se tem cadastro mas não está inscrito, preenche a foto se já houver no membro
          setPhotoUrl(data.registration.member.photoUrl || "");
        }
      }
    } catch (err) {
      console.error("Erro fetchRegistration:", err);
    } finally {
      setLoadingRegistration(false);
    }
  };

  const handleLogin = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!emailAuth || !passwordAuth) {
      toast.error("E-mail e Senha são obrigatórios.");
      return;
    }
    setEnviandoAuth(true);
    try {
      const res = await fetch("/api/auth/login", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email: emailAuth, password: passwordAuth }),
      });
      const data = await res.json();
      if (!res.ok || !data.success) {
        throw new Error(data.error || "E-mail ou senha incorretos.");
      }
      toast.success("Login efetuado com sucesso!");
      setUser(data.user);
      await fetchRegistration();
    } catch (err: any) {
      toast.error(err.message);
    } finally {
      setEnviandoAuth(false);
    }
  };

  const handleRegister = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!nameAuth || !emailAuth || !passwordAuth) {
      toast.error("Nome, E-mail e Senha são obrigatórios.");
      return;
    }
    setEnviandoAuth(true);
    try {
      const res = await fetch("/api/auth/register", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          name: nameAuth,
          email: emailAuth,
          phone: phoneAuth,
          password: passwordAuth,
        }),
      });
      const data = await res.json();
      if (!res.ok || !data.success) {
        throw new Error(data.error || "Erro ao cadastrar.");
      }
      toast.success("Conta criada! Efetuando login...");
      
      // Auto login
      const loginRes = await fetch("/api/auth/login", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ email: emailAuth, password: passwordAuth }),
      });
      const loginData = await loginRes.json();
      if (loginRes.ok && loginData.success) {
        setUser(loginData.user);
        await fetchRegistration();
      } else {
        setAuthMode("login");
      }
    } catch (err: any) {
      toast.error(err.message);
    } finally {
      setEnviandoAuth(false);
    }
  };

  const handleLogout = async () => {
    try {
      await fetch("/api/auth/logout", { method: "POST" });
      setUser(null);
      setRegistration(null);
      setPhotoUrl("");
      toast.success("Sessão encerrada.");
    } catch (err) {
      toast.error("Erro ao desconectar.");
    }
  };

  const set = (campo: keyof Campos, valor: string) => {
    setDados((d) => ({ ...d, [campo]: valor }));
    setErros((e) => ({ ...e, [campo]: undefined }));
  };

  const copiarPix = () => {
    if (registration?.payment?.qrCode) {
      navigator.clipboard.writeText(registration.payment.qrCode);
      setCopiado(true);
      toast.success("Código Pix copiado!");
      setTimeout(() => setCopiado(false), 2000);
    }
  };

  const handlePhotoUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;

    setUploadingPhoto(true);
    try {
      const formData = new FormData();
      formData.append("file", file);

      const res = await fetch("/api/upload", {
        method: "POST",
        body: formData,
      });

      const result = await res.json();
      if (!res.ok || !result.success) {
        throw new Error(result.error || "Erro ao enviar foto de perfil.");
      }

      setPhotoUrl(result.url);
      toast.success("Foto de perfil carregada com sucesso!");

      // Se já está cadastrado/inscrito, atualiza o cadastro imediatamente
      if (registration?.registered && user) {
        const updateRes = await fetch("/api/register-athlete", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            nome: user.name,
            email: user.email,
            telefone: user.phone || registration.member?.phone || "",
            academia: registration.academy,
            faixa: registration.belt,
            modalidade: registration.modality,
            peso: registration.weight,
            observacoes: registration.notes,
            photoUrl: result.url,
          }),
        });
        if (updateRes.ok) {
          toast.success("Foto do atleta atualizada no sistema!");
          await fetchRegistration();
        }
      }
    } catch (err: any) {
      toast.error(err.message);
    } finally {
      setUploadingPhoto(false);
    }
  };

  const enviarInscricao = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!user) return;

    if (!photoUrl) {
      toast.error("Por favor, adicione uma foto de perfil para sua ficha de atleta.");
      return;
    }

    const schemaInscricao = z.object({
      academia: z
        .string()
        .trim()
        .min(2, { message: "Informe sua academia ou equipe" })
        .max(100, { message: "Nome muito longo" }),
      faixa: z.string().min(1, { message: "Selecione sua faixa" }),
      modalidade: z.string().min(1, { message: "Selecione a modalidade" }),
      peso: z
        .string()
        .trim()
        .regex(/^\d{2,3}([.,]\d{1,2})?$/, { message: "Peso em kg. Ex: 76,5" }),
      observacoes: z.string().trim().max(500, { message: "Máximo de 500 caracteres" }).optional(),
    });

    const parsed = schemaInscricao.safeParse(dados);
    if (!parsed.success) {
      const novos: Erros = {};
      for (const issue of parsed.error.issues) {
        const key = issue.path[0] as keyof Campos;
        if (!novos[key]) novos[key] = issue.message;
      }
      setErros(novos);
      toast.error("Confira os campos destacados antes de enviar.");
      return;
    }

    setEnviando(true);
    try {
      const res = await fetch("/api/register-athlete", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          nome: user.name,
          email: user.email,
          telefone: user.phone || phoneAuth || "",
          academia: parsed.data.academia,
          faixa: parsed.data.faixa,
          modalidade: parsed.data.modalidade,
          peso: parsed.data.peso,
          observacoes: parsed.data.observacoes || "",
          photoUrl: photoUrl,
        }),
      });

      const result = await res.json();

      if (!res.ok || !result.success) {
        throw new Error(result.error || "Ocorreu um erro ao processar sua inscrição.");
      }

      toast.success("Inscrição realizada! Redirecionando para a área do atleta...");
      await fetchRegistration();
    } catch (err: any) {
      console.error("[FormInscricao] Erro ao enviar inscrição:", err);
      toast.error(err.message || "Não foi possível enviar a inscrição. Tente novamente mais tarde.");
    } finally {
      setEnviando(false);
    }
  };

  return (
    <section id="formulario" className="relative bg-ink py-28 sm:py-36">
      <div className="mx-auto max-w-3xl px-6">
        <Reveal>
          <p className="mb-4 text-xs tracking-[0.35em] text-blood uppercase">07 — Área do Atleta</p>
          <h2 className="font-display text-5xl leading-[0.95] sm:text-7xl">
            {user ? "Minha Conta" : "Garanta sua chave"}
          </h2>
          <p className="mt-5 max-w-xl text-sm leading-relaxed text-muted-foreground">
            {user
              ? `Bem-vindo, ${user.name}! Gerencie sua inscrição, acompanhe o pagamento Pix e adicione sua foto de atleta.`
              : "Cadastre-se ou entre em sua conta para preencher a inscrição e realizar o pagamento Pix."}
          </p>
        </Reveal>

        {loadingUser ? (
          <div className="mt-14 flex flex-col items-center justify-center border border-border bg-card/20 p-12 text-center rounded-lg">
            <Loader2 className="size-8 animate-spin text-blood mb-3" />
            <p className="text-sm text-muted-foreground">Carregando informações da conta...</p>
          </div>
        ) : (
          <AnimatePresence mode="wait">
            {/* 1. SE NÃO LOGADO: FORMULÁRIO DE LOGIN OU REGISTRO */}
            {!user && (
              <motion.div
                key={authMode}
                initial={{ opacity: 0, y: 15 }}
                animate={{ opacity: 1, y: 0 }}
                exit={{ opacity: 0, y: -15 }}
                transition={{ duration: 0.3 }}
                className="mt-14"
              >
                <SpotlightArea className="border border-border bg-card/40 p-6 sm:p-10" strength={12}>
                  <div className="mb-6 flex justify-between items-center border-b border-border pb-4">
                    <h3 className="font-display text-2xl text-foreground">
                      {authMode === "login" ? "Entrar na Conta" : "Criar Conta de Atleta"}
                    </h3>
                    <button
                      type="button"
                      onClick={() => setAuthMode(authMode === "login" ? "register" : "login")}
                      className="text-xs text-gold hover:underline transition-colors"
                    >
                      {authMode === "login" ? "Não tem conta? Cadastre-se" : "Já tem conta? Entrar"}
                    </button>
                  </div>

                  <form onSubmit={authMode === "login" ? handleLogin : handleRegister} className="grid gap-6">
                    {authMode === "register" && (
                      <div className="grid gap-2">
                        <span className="text-[0.65rem] tracking-[0.25em] text-muted-foreground uppercase">Nome Completo</span>
                        <div className="relative">
                          <User className="absolute left-3 top-3.5 size-4 text-muted-foreground" />
                          <input
                            type="text"
                            required
                            placeholder="Seu nome oficial de atleta"
                            value={nameAuth}
                            onChange={(e) => setNameAuth(e.target.value)}
                            className="w-full border border-border bg-background/60 pl-10 pr-4 py-3 text-sm text-foreground outline-none transition-colors focus:border-gold"
                          />
                        </div>
                      </div>
                    )}

                    <div className="grid gap-2">
                      <span className="text-[0.65rem] tracking-[0.25em] text-muted-foreground uppercase">E-mail</span>
                      <div className="relative">
                        <Mail className="absolute left-3 top-3.5 size-4 text-muted-foreground" />
                        <input
                          type="email"
                          required
                          placeholder="exemplo@email.com"
                          value={emailAuth}
                          onChange={(e) => setEmailAuth(e.target.value)}
                          className="w-full border border-border bg-background/60 pl-10 pr-4 py-3 text-sm text-foreground outline-none transition-colors focus:border-gold"
                        />
                      </div>
                    </div>

                    {authMode === "register" && (
                      <div className="grid gap-2">
                        <span className="text-[0.65rem] tracking-[0.25em] text-muted-foreground uppercase">WhatsApp / Celular</span>
                        <div className="relative">
                          <Phone className="absolute left-3 top-3.5 size-4 text-muted-foreground" />
                          <input
                            type="tel"
                            placeholder="(85) 99999-0000"
                            value={phoneAuth}
                            onChange={(e) => setPhoneAuth(e.target.value)}
                            className="w-full border border-border bg-background/60 pl-10 pr-4 py-3 text-sm text-foreground outline-none transition-colors focus:border-gold"
                          />
                        </div>
                      </div>
                    )}

                    <div className="grid gap-2">
                      <span className="text-[0.65rem] tracking-[0.25em] text-muted-foreground uppercase">Senha</span>
                      <div className="relative">
                        <Lock className="absolute left-3 top-3.5 size-4 text-muted-foreground" />
                        <input
                          type="password"
                          required
                          placeholder="Mínimo 6 caracteres"
                          value={passwordAuth}
                          onChange={(e) => setPasswordAuth(e.target.value)}
                          className="w-full border border-border bg-background/60 pl-10 pr-4 py-3 text-sm text-foreground outline-none transition-colors focus:border-gold"
                        />
                      </div>
                    </div>

                    <button
                      type="submit"
                      disabled={enviandoAuth}
                      className="font-display w-full py-4 bg-blood hover:bg-blood-glow text-primary-foreground text-lg tracking-widest uppercase transition-colors flex items-center justify-center gap-2 shadow-[var(--shadow-blood)] disabled:opacity-60 mt-2"
                    >
                      {enviandoAuth ? (
                        <>
                          <Loader2 className="size-5 animate-spin" /> Processando...
                        </>
                      ) : (
                        <>
                          <Check className="size-5" /> {authMode === "login" ? "Entrar" : "Criar Conta"}
                        </>
                      )}
                    </button>
                  </form>
                </SpotlightArea>
              </motion.div>
            )}

            {/* 2. SE LOGADO MAS CARREGANDO INSCRIÇÃO */}
            {user && loadingRegistration && (
              <motion.div
                key="loading-registration"
                initial={{ opacity: 0 }}
                animate={{ opacity: 1 }}
                exit={{ opacity: 0 }}
                className="mt-14 flex flex-col items-center justify-center border border-border bg-card/20 p-12 text-center rounded-lg"
              >
                <Loader2 className="size-8 animate-spin text-blood mb-3" />
                <p className="text-sm text-muted-foreground">Buscando detalhes da sua inscrição...</p>
              </motion.div>
            )}

            {/* 3. SE LOGADO E NÃO INSCRITO NO EVENTO AINDA */}
            {user && !loadingRegistration && (!registration || !registration.registered) && (
              <motion.div
                key="register-event"
                initial={{ opacity: 0, y: 15 }}
                animate={{ opacity: 1, y: 0 }}
                exit={{ opacity: 0, y: -15 }}
                className="mt-14"
              >
                <form onSubmit={enviarInscricao} noValidate>
                  <SpotlightArea className="border border-border bg-card/40 p-6 sm:p-10" strength={14}>
                    
                    {/* Header de Atleta Logado */}
                    <div className="mb-8 flex flex-col gap-4 border-b border-border pb-6 sm:flex-row sm:items-center sm:justify-between">
                      <div className="flex items-center gap-3">
                        <div className="flex size-10 items-center justify-center rounded-full bg-blood/20 text-blood">
                          <User className="size-5" />
                        </div>
                        <div>
                          <p className="text-xs text-muted-foreground uppercase tracking-wider">Logado como</p>
                          <h4 className="font-display text-lg text-foreground">{user.name}</h4>
                        </div>
                      </div>
                      <button
                        type="button"
                        onClick={handleLogout}
                        className="inline-flex items-center justify-center gap-1 text-xs text-muted-foreground hover:text-blood transition-colors self-start sm:self-center"
                      >
                        <LogOut className="size-3.5" /> Sair da conta
                      </button>
                    </div>

                    {/* Foto de Perfil / Ficha do Atleta */}
                    <div className="mb-8 flex flex-col items-center gap-6 sm:flex-row sm:items-start">
                      <div className="relative group">
                        <div className="relative size-32 sm:size-36 overflow-hidden rounded-full border-2 border-blood bg-ink flex items-center justify-center shadow-lg transition-transform group-hover:scale-105 duration-300">
                          {photoUrl ? (
                            // eslint-disable-next-line @next/next/no-img-element
                            <img src={photoUrl} alt="Foto de perfil" className="size-full object-cover" />
                          ) : (
                            <div className="flex flex-col items-center text-center p-3 text-muted-foreground">
                              <Camera className="size-7 mb-1 text-blood/60" />
                              <span className="text-[10px] uppercase font-bold tracking-widest leading-tight">Foto de Perfil</span>
                            </div>
                          )}

                          {uploadingPhoto && (
                            <div className="absolute inset-0 bg-black/75 flex items-center justify-center">
                              <Loader2 className="size-6 animate-spin text-gold" />
                            </div>
                          )}
                        </div>
                        
                        <label className="absolute -bottom-1 -right-1 flex size-9 cursor-pointer items-center justify-center rounded-full bg-blood hover:bg-blood-glow text-white shadow-md transition-colors border border-ink">
                          <Camera className="size-4.5" />
                          <input
                            type="file"
                            accept="image/*"
                            onChange={handlePhotoUpload}
                            className="hidden"
                          />
                        </label>
                      </div>

                      <div className="flex-1 text-center sm:text-left">
                        <h4 className="font-display text-xl text-foreground">Sua Foto de Atleta</h4>
                        <p className="mt-2 text-xs leading-relaxed text-muted-foreground">
                          A foto de perfil é obrigatória e será impressa na sua ficha oficial do torneio. 
                          Clique no ícone de câmera para selecionar e carregar uma foto nítida do seu rosto.
                        </p>
                        {!photoUrl && (
                          <span className="mt-3 inline-block text-xs font-semibold px-2.5 py-1 bg-blood/10 border border-blood text-blood animate-pulse rounded">
                            Foto obrigatória
                          </span>
                        )}
                      </div>
                    </div>

                    {/* Campos de Inscrição */}
                    <div className="grid gap-6 sm:grid-cols-2">
                      <Campo
                        label="Academia / equipe"
                        value={dados.academia}
                        onChange={(v) => set("academia", v)}
                        erro={erros.academia}
                        maxLength={100}
                        placeholder="Ex: Iron Gym"
                      />
                      <Select
                        label="Faixa"
                        value={dados.faixa}
                        onChange={(v) => set("faixa", v)}
                        erro={erros.faixa}
                        options={faixas}
                      />
                      <Select
                        label="Modalidade"
                        value={dados.modalidade}
                        onChange={(v) => set("modalidade", v)}
                        erro={erros.modalidade}
                        options={[...modalidadesInscricao]}
                      />
                      <Campo
                        label="Peso (kg)"
                        value={dados.peso}
                        onChange={(v) => set("peso", v)}
                        erro={erros.peso}
                        maxLength={6}
                        placeholder="76,5"
                      />
                      <div className="sm:col-span-2">
                        <Campo
                          label="Observações (opcional)"
                          value={dados.observacoes}
                          onChange={(v) => set("observacoes", v)}
                          erro={erros.observacoes}
                          maxLength={500}
                          textarea
                          placeholder="Restrições médicas, nome social ou outras informações"
                        />
                      </div>
                    </div>

                    <div className="mt-8 flex flex-col gap-3 sm:flex-row sm:items-center">
                      <button
                        type="submit"
                        disabled={enviando || uploadingPhoto}
                        className="font-display inline-flex items-center justify-center gap-2 bg-blood px-8 py-4 text-xl tracking-widest text-primary-foreground uppercase shadow-[var(--shadow-blood)] transition-colors hover:bg-blood-glow disabled:opacity-60"
                      >
                        {enviando ? (
                          <>
                            <Loader2 className="size-5 animate-spin" /> Enviando...
                          </>
                        ) : (
                          <>
                            <Check className="size-5" /> Confirmar e Pagar
                          </>
                        )}
                      </button>
                    </div>

                  </SpotlightArea>
                </form>
              </motion.div>
            )}

            {/* 4. SE LOGADO E INSCRITO NO EVENTO: ÁREA DO ATLETA (DASHBOARD) */}
            {user && !loadingRegistration && registration && registration.registered && (
              <motion.div
                key="athlete-area"
                initial={{ opacity: 0, y: 15 }}
                animate={{ opacity: 1, y: 0 }}
                exit={{ opacity: 0, y: -15 }}
                className="mt-14"
              >
                <SpotlightArea className="border border-blood bg-card p-6 sm:p-10 shadow-[var(--shadow-blood)] rounded-lg" strength={8}>
                  
                  {/* Top Bar da Área do Atleta */}
                  <div className="flex flex-col gap-4 border-b border-border pb-6 sm:flex-row sm:items-center sm:justify-between">
                    <div className="flex items-center gap-3">
                      <div className="relative group cursor-pointer">
                        <div className="relative size-16 overflow-hidden rounded-full border border-blood bg-ink flex items-center justify-center">
                          {photoUrl ? (
                            // eslint-disable-next-line @next/next/no-img-element
                            <img src={photoUrl} alt="Foto atleta" className="size-full object-cover" />
                          ) : (
                            <Camera className="size-5 text-muted-foreground" />
                          )}
                          {uploadingPhoto && (
                            <div className="absolute inset-0 bg-black/75 flex items-center justify-center">
                              <Loader2 className="size-4 animate-spin text-gold" />
                            </div>
                          )}
                          <div className="absolute inset-0 bg-black/40 opacity-0 group-hover:opacity-100 flex items-center justify-center transition-opacity">
                            <Camera className="size-4 text-white" />
                          </div>
                        </div>
                        <input
                          type="file"
                          accept="image/*"
                          onChange={handlePhotoUpload}
                          className="absolute inset-0 opacity-0 cursor-pointer"
                        />
                      </div>
                      <div>
                        <div className="flex items-center gap-2">
                          <span className="text-[10px] font-bold tracking-widest text-blood uppercase bg-blood/10 border border-blood/20 px-2 py-0.5 rounded">
                            Competidor
                          </span>
                          <span className="text-[10px] font-bold tracking-widest text-gold uppercase bg-gold/10 border border-gold/20 px-2 py-0.5 rounded">
                            Chave #{registration.registrationId?.slice(-6).toUpperCase()}
                          </span>
                        </div>
                        <h3 className="font-display text-2xl text-foreground mt-1">{user.name}</h3>
                      </div>
                    </div>

                    <div className="flex items-center gap-3">
                      <button
                        type="button"
                        onClick={fetchRegistration}
                        className="inline-flex items-center justify-center gap-1.5 text-xs text-muted-foreground hover:text-gold transition-colors"
                        title="Atualizar Status"
                      >
                        <RefreshCw className="size-3.5" /> Atualizar
                      </button>
                      <button
                        type="button"
                        onClick={handleLogout}
                        className="inline-flex items-center justify-center gap-1.5 text-xs text-muted-foreground hover:text-blood transition-colors"
                      >
                        <LogOut className="size-3.5" /> Sair
                      </button>
                    </div>
                  </div>

                  {/* Status do Pagamento e Inscrição */}
                  {registration.payment ? (
                    registration.payment.status === "paid" ? (
                      <div className="mt-8 border border-emerald-500/20 bg-emerald-500/5 p-6 flex flex-col sm:flex-row items-center gap-4 rounded-lg">
                        <CircleCheck className="size-12 text-emerald-400 shrink-0" />
                        <div>
                          <h4 className="font-display text-xl text-emerald-400 uppercase tracking-wider">Inscrição Confirmada!</h4>
                          <p className="mt-1.5 text-sm text-muted-foreground leading-relaxed">
                            Seu pagamento foi aprovado e sua inscrição para o <span className="text-foreground font-semibold">{evento.nome}</span> está ativa.
                            O QR Code abaixo ou comprovante não são mais necessários, seu nome já está na lista oficial de chaves.
                          </p>
                        </div>
                      </div>
                    ) : (
                      <div className="mt-8 border border-blood/30 bg-ink/50 p-6 flex flex-col items-center text-center rounded-lg shadow-inner">
                        <div className="mb-4 flex items-center gap-2 text-gold">
                          <span className="relative flex h-2 w-2">
                            <span className="animate-ping absolute inline-flex h-full w-full rounded-full bg-gold opacity-75"></span>
                            <span className="relative inline-flex rounded-full h-2 w-2 bg-gold"></span>
                          </span>
                          <span className="text-xs font-semibold tracking-[0.2em] uppercase">Aguardando Pagamento Pix</span>
                        </div>

                        <p className="text-sm text-muted-foreground mb-6 max-w-lg">
                          Pague a taxa de inscrição de <span className="text-foreground font-bold">{registration.payment.amount.toLocaleString('pt-BR', { style: 'currency', currency: 'BRL' })}</span> via Pix abaixo para ativar sua participação:
                        </p>

                        {registration.payment.qrCodeBase64 && (
                          <div className="relative p-3 bg-white rounded shadow-lg mb-6 hover:scale-[1.02] transition-transform duration-300">
                            {/* eslint-disable-next-line @next/next/no-img-element */}
                            <img
                              src={`data:image/png;base64,${registration.payment.qrCodeBase64}`}
                              alt="QR Code Pix"
                              className="w-48 h-48 sm:w-56 sm:h-56 object-contain"
                            />
                          </div>
                        )}

                        <div className="w-full max-w-md flex flex-col gap-2">
                          <button
                            type="button"
                            onClick={copiarPix}
                            className="w-full font-display py-3.5 bg-gold hover:bg-gold/80 text-black font-bold text-sm tracking-widest uppercase transition-colors flex items-center justify-center gap-2 rounded shadow-md"
                          >
                            {copiado ? (
                              <>
                                <Check className="size-4" /> Copiado!
                              </>
                            ) : (
                              <>
                                <Copy className="size-4" /> Copiar Código Pix
                              </>
                            )}
                          </button>

                          {registration.payment.ticketUrl && (
                            <a
                              href={registration.payment.ticketUrl}
                              target="_blank"
                              rel="noopener noreferrer"
                              className="w-full text-center py-2 text-xs font-semibold tracking-widest text-muted-foreground hover:text-gold uppercase transition-colors underline"
                            >
                              Pagar com Cartão de Crédito
                            </a>
                          )}
                        </div>
                      </div>
                    )
                  ) : (
                    <div className="mt-8 border border-gold/20 bg-gold/5 p-6 flex flex-col sm:flex-row items-center gap-4 rounded-lg">
                      <QrCode className="size-12 text-gold shrink-0" />
                      <div>
                        <h4 className="font-display text-xl text-gold uppercase tracking-wider">Aguardando Fatura</h4>
                        <p className="mt-1.5 text-sm text-muted-foreground leading-relaxed">
                          A inscrição foi recebida, mas o código Pix ainda está sendo processado pela administração. 
                          Clique em <span className="text-foreground font-semibold">Atualizar</span> em instantes para visualizar a cobrança.
                        </p>
                      </div>
                    </div>
                  )}

                  {/* Resumo da Inscrição */}
                  <div className="mt-8">
                    <h4 className="text-xs font-bold tracking-[0.25em] text-muted-foreground uppercase border-b border-border pb-2 mb-4">
                      Detalhes da Inscrição
                    </h4>
                    <ul className="grid gap-4 text-sm sm:grid-cols-2">
                      <li className="flex justify-between border-b border-border/40 pb-2 sm:border-0 sm:pb-0">
                        <span className="text-muted-foreground">Academia/Equipe:</span>
                        <span className="text-foreground font-medium">{registration.academy}</span>
                      </li>
                      <li className="flex justify-between border-b border-border/40 pb-2 sm:border-0 sm:pb-0">
                        <span className="text-muted-foreground">Faixa:</span>
                        <span className="text-foreground font-medium">{registration.belt}</span>
                      </li>
                      <li className="flex justify-between border-b border-border/40 pb-2 sm:border-0 sm:pb-0">
                        <span className="text-muted-foreground">Modalidade:</span>
                        <span className="text-foreground font-medium">{registration.modality}</span>
                      </li>
                      <li className="flex justify-between border-b border-border/40 pb-2 sm:border-0 sm:pb-0">
                        <span className="text-muted-foreground">Peso da Categoria:</span>
                        <span className="text-foreground font-medium">{registration.weight} kg</span>
                      </li>
                      {registration.notes && (
                        <li className="sm:col-span-2 flex flex-col gap-1 mt-2">
                          <span className="text-muted-foreground text-xs">Observações:</span>
                          <span className="text-foreground bg-ink/30 border border-border/30 p-3 text-xs rounded italic">
                            {registration.notes}
                          </span>
                        </li>
                      )}
                    </ul>
                  </div>

                  {/* Ações Finais */}
                  <div className="mt-8 flex flex-col gap-3 sm:flex-row border-t border-border pt-6">
                    <a
                      href={linkWhatsApp(registration)}
                      target="_blank"
                      rel="noopener noreferrer"
                      className="font-display inline-flex items-center justify-center gap-2 bg-blood px-6 py-3 text-lg tracking-widest text-primary-foreground uppercase transition-colors hover:bg-blood-glow"
                    >
                      <MessageCircle className="size-5" />
                      Enviar Ficha no WhatsApp
                    </a>
                    
                    <button
                      type="button"
                      onClick={() => {
                        // Se o atleta quiser mudar os dados, podemos reabrir a edição
                        // Por padrão, mantemos no visualizador
                        toast.info("Para alterar os dados da inscrição (como categoria/peso), entre em contato com a organização via WhatsApp.");
                      }}
                      className="font-display inline-flex items-center justify-center border border-border px-6 py-3 text-lg tracking-widest text-foreground uppercase transition-colors hover:border-gold hover:text-gold"
                    >
                      Solicitar Alteração
                    </button>
                  </div>

                </SpotlightArea>
              </motion.div>
            )}
          </AnimatePresence>
        )}
      </div>
    </section>
  );
}

function Campo({
  label,
  value,
  onChange,
  erro,
  type = "text",
  maxLength,
  placeholder,
  autoComplete,
  textarea,
}: {
  label: string;
  value: string;
  onChange: (v: string) => void;
  erro?: string | undefined;
  type?: string;
  maxLength?: number;
  placeholder?: string;
  autoComplete?: string;
  textarea?: boolean;
}) {
  const base =
    "w-full border bg-background/60 px-4 py-3 text-sm text-foreground outline-none transition-colors placeholder:text-muted-foreground focus:border-gold";
  return (
    <label className="block">
      <span className="mb-2 block text-[0.65rem] tracking-[0.25em] text-muted-foreground uppercase">
        {label}
      </span>
      {textarea ? (
        <textarea
          rows={3}
          value={value}
          maxLength={maxLength}
          placeholder={placeholder}
          onChange={(e) => onChange(e.target.value)}
          className={`${base} resize-none ${erro ? "border-blood" : "border-border"}`}
        />
      ) : (
        <input
          type={type}
          value={value}
          maxLength={maxLength}
          placeholder={placeholder}
          autoComplete={autoComplete}
          onChange={(e) => onChange(e.target.value)}
          className={`${base} ${erro ? "border-blood" : "border-border"}`}
        />
      )}
      <AnimatePresence>
        {erro && (
          <motion.span
            initial={{ opacity: 0, y: -6 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0 }}
            className="mt-1 block text-xs text-blood"
          >
            {erro}
          </motion.span>
        )}
      </AnimatePresence>
    </label>
  );
}

function Select({
  label,
  value,
  onChange,
  erro,
  options,
}: {
  label: string;
  value: string;
  onChange: (v: string) => void;
  erro?: string | undefined;
  options: string[];
}) {
  return (
    <label className="block">
      <span className="mb-2 block text-[0.65rem] tracking-[0.25em] text-muted-foreground uppercase">
        {label}
      </span>
      <select
        value={value}
        onChange={(e) => onChange(e.target.value)}
        className={`w-full border bg-background/60 px-4 py-3 text-sm text-foreground outline-none transition-colors focus:border-gold ${
          erro ? "border-blood" : "border-border"
        }`}
      >
        <option value="">Selecione…</option>
        {options.map((o) => (
          <option key={o} value={o}>
            {o}
          </option>
        ))}
      </select>
      <AnimatePresence>
        {erro && (
          <motion.span
            initial={{ opacity: 0, y: -6 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0 }}
            className="mt-1 block text-xs text-blood"
          >
            {erro}
          </motion.span>
        )}
      </AnimatePresence>
    </label>
  );
}
