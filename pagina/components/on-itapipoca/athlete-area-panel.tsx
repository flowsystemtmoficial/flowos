"use client";

import { useState, useEffect, useCallback } from "react";
import { motion, AnimatePresence } from "motion/react";
import { z } from "zod";
import { toast } from "sonner";
import {
  Check,
  Loader2,
  MessageCircle,
  Copy,
  Camera,
  LogOut,
  User,
  CircleCheck,
  RefreshCw,
  QrCode
} from "lucide-react";
import { SpotlightArea } from "@/components/on-itapipoca/motion-ui";
import { useRouter } from "next/navigation";
import { contato, evento, modalidadesInscricao, categoriasPeso } from "@/app/(sites)/on-itapipoca/data/event";
import { useOpemEvent } from "@/hooks/use-opem-event";
import { formatLotPeriod, formatLotPrice } from "@/lib/opem-event";
import { BracketDiagram } from "@/components/on-itapipoca/bracket-view";
import type { MyBracketData } from "@/lib/opem-event";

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
  birthDate?: string;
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
  priceLot?: {
    id: string;
    name: string;
    priceCents: number;
  } | null;
}

interface Campos {
  academia: string;
  faixa: string;
  modalidade: string;
  peso: string;
  dataNascimento: string;
  observacoes: string;
}

type Erros = Partial<Record<keyof Campos, string>>;

const faixas = ["Branca", "Cinza", "Amarela", "Laranja", "Verde", "Azul", "Roxa", "Marrom", "Preta"];

const vazio: Campos = {
  academia: "",
  faixa: "",
  modalidade: "",
  peso: "",
  dataNascimento: "",
  observacoes: "",
};

function linkWhatsApp(r: RegistrationType) {
  if (!r.member) return "";
  const texto = [
    `Ficha de Inscrição — ${evento.nome} ${evento.edicao}`,
    `Nome: ${r.member.name}`,
    `E-mail: ${r.member.email}`,
    `Telefone: ${r.member.phone}`,
    r.priceLot ? `Lote: ${r.priceLot.name} (${formatLotPrice(r.priceLot.priceCents)})` : "",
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

const PAYMENT_POLL_MS = 5000;

export function AthleteAreaPanel() {
  const router = useRouter();
  const { currentLot, loading: loadingEvent } = useOpemEvent();

  // Estados de Autenticação e Usuário
  const [user, setUser] = useState<UserType | null>(null);
  const [loadingUser, setLoadingUser] = useState(true);

  // Estados de Inscrição
  const [registration, setRegistration] = useState<RegistrationType | null>(null);
  const [loadingRegistration, setLoadingRegistration] = useState(false);
  const [dados, setDados] = useState<Campos>(vazio);
  const [photoUrl, setPhotoUrl] = useState("");
  const [uploadingPhoto, setUploadingPhoto] = useState(false);
  const [erros, setErros] = useState<Erros>({});
  const [enviando, setEnviando] = useState(false);
  const [copiado, setCopiado] = useState(false);
  const [pollingPayment, setPollingPayment] = useState(false);
  const [myBracket, setMyBracket] = useState<MyBracketData | null>(null);
  const [loadingBracket, setLoadingBracket] = useState(false);

  // Verifica a sessão na montagem
  useEffect(() => {
    checkAuth();
  }, []);

  const fetchRegistration = useCallback(async (options?: { silent?: boolean }) => {
    const silent = options?.silent ?? false;
    if (!silent) setLoadingRegistration(true);
    try {
      const res = await fetch("/api/auth/get-registration", { cache: "no-store" });
      const data = await res.json();
      if (data.success && data.registration) {
        setRegistration((prev) => {
          const next = data.registration as RegistrationType;
          const wasPending = prev?.payment && prev.payment.status !== "paid";
          const isPaid = next.payment?.status === "paid";
          if (wasPending && isPaid) {
            toast.success("Pagamento confirmado! Sua inscrição está ativa.");
          }
          return next;
        });
        if (data.registration.registered) {
          setPhotoUrl(data.registration.member.photoUrl || "");
          setDados({
            academia: data.registration.academy || "",
            faixa: data.registration.belt || "",
            modalidade: data.registration.modality || "",
            peso: data.registration.weight || "",
            dataNascimento: data.registration.birthDate || "",
            observacoes: data.registration.notes || "",
          });
        } else if (data.registration.member) {
          setPhotoUrl(data.registration.member.photoUrl || "");
        }
      }
    } catch (err) {
      console.error("Erro fetchRegistration:", err);
    } finally {
      if (!silent) setLoadingRegistration(false);
    }
  }, []);

  const paymentPending =
    registration?.registered &&
    (!registration.payment || registration.payment.status !== "paid");

  useEffect(() => {
    if (!paymentPending) {
      setPollingPayment(false);
      return;
    }

    setPollingPayment(true);
    const poll = () => {
      if (document.visibilityState === "visible") {
        fetchRegistration({ silent: true });
      }
    };

    const id = setInterval(poll, PAYMENT_POLL_MS);
    return () => {
      clearInterval(id);
      setPollingPayment(false);
    };
  }, [paymentPending, fetchRegistration]);

  const isRegistrationActive =
    registration?.registered &&
    (registration.payment?.status === "paid" ||
      registration.status === "confirmed" ||
      registration.status === "checked_in" ||
      registration.status === "paid");

  useEffect(() => {
    if (!isRegistrationActive) {
      setMyBracket(null);
      return;
    }

    setLoadingBracket(true);
    fetch("/api/my-bracket", { cache: "no-store" })
      .then((res) => res.json())
      .then((data) => {
        if (data.success) setMyBracket(data.bracket ?? null);
      })
      .catch(() => setMyBracket(null))
      .finally(() => setLoadingBracket(false));
  }, [isRegistrationActive, registration?.registrationId]);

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

  const handleLogout = async () => {
    try {
      await fetch("/api/auth/logout", { method: "POST" });
      setUser(null);
      setRegistration(null);
      setPhotoUrl("");
      toast.success("Sessão encerrada.");
      router.replace("/on-itapipoca");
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
        const updateData = await updateRes.json().catch(() => ({}));
        if (updateRes.ok && updateData.success !== false) {
          toast.success("Foto de perfil atualizada com sucesso!");
          await fetchRegistration();
        } else {
          throw new Error(updateData.error || "Erro ao salvar a foto no cadastro do atleta.");
        }
      } else {
        toast.success("Foto de perfil carregada com sucesso!");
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

    if (!currentLot) {
      toast.error("Nenhum lote de inscrição disponível no momento. Aguarde a abertura do próximo lote.");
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
      peso: z.string().min(1, { message: "Selecione a categoria de peso" }),
      dataNascimento: z
        .string()
        .min(1, { message: "Informe sua data de nascimento" })
        .regex(/^\d{4}-\d{2}-\d{2}$/, { message: "Use o formato AAAA-MM-DD" }),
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
          telefone: user.phone || "",
          academia: parsed.data.academia,
          faixa: parsed.data.faixa,
          modalidade: parsed.data.modalidade,
          peso: parsed.data.peso,
          dataNascimento: parsed.data.dataNascimento,
          observacoes: parsed.data.observacoes || "",
          photoUrl: photoUrl,
        }),
      });

      const result = await res.json();

      if (!res.ok || !result.success) {
        throw new Error(result.error || "Ocorreu um erro ao processar sua inscrição.");
      }

      toast.success("Inscrição realizada com sucesso!");
      await fetchRegistration();
    } catch (err: any) {
      console.error("[FormInscricao] Erro ao enviar inscrição:", err);
      toast.error(err.message || "Não foi possível enviar a inscrição. Tente novamente mais tarde.");
    } finally {
      setEnviando(false);
    }
  };

  return (
    <div className="w-full">
        {loadingUser ? (
          <div className="flex flex-col items-center justify-center border border-border bg-card/20 p-12 text-center rounded-lg">
            <Loader2 className="size-8 animate-spin text-blood mb-3" />
            <p className="text-sm text-muted-foreground">Carregando informações da conta...</p>
          </div>
        ) : (
          <AnimatePresence mode="wait">
            {user && loadingRegistration && (
              <motion.div
                key="loading-registration"
                initial={{ opacity: 0 }}
                animate={{ opacity: 1 }}
                exit={{ opacity: 0 }}
                className="flex flex-col items-center justify-center border border-border bg-card/20 p-12 text-center rounded-lg"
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

                    {currentLot ? (
                      <div className="mb-8 border border-gold/30 bg-gold/5 p-4 rounded-lg">
                        <p className="text-[0.65rem] tracking-[0.25em] text-gold uppercase font-bold">Lote vigente</p>
                        <div className="mt-2 flex flex-col gap-1 sm:flex-row sm:items-center sm:justify-between">
                          <p className="font-display text-xl text-foreground">{currentLot.name}</p>
                          <p className="font-display text-2xl text-gold">{formatLotPrice(currentLot.priceCents)}</p>
                        </div>
                        {formatLotPeriod(currentLot.opensAt, currentLot.closesAt) && (
                          <p className="mt-2 text-xs text-muted-foreground">
                            {formatLotPeriod(currentLot.opensAt, currentLot.closesAt)}
                          </p>
                        )}
                      </div>
                    ) : !loadingEvent ? (
                      <div className="mb-8 border border-blood/30 bg-blood/5 p-4 rounded-lg text-sm text-muted-foreground">
                        Nenhum lote de inscrição disponível no momento. Acompanhe a seção de lotes acima.
                      </div>
                    ) : null}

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
                      <Select
                        label="Categoria de peso"
                        value={dados.peso}
                        onChange={(v) => set("peso", v)}
                        erro={erros.peso}
                        options={[...categoriasPeso]}
                      />
                      <Campo
                        label="Data de nascimento"
                        type="date"
                        value={dados.dataNascimento}
                        onChange={(v) => set("dataNascimento", v)}
                        erro={erros.dataNascimento}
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
                        disabled={enviando || uploadingPhoto || loadingEvent || !currentLot}
                        className="font-display inline-flex items-center justify-center gap-2 bg-blood px-8 py-4 text-xl tracking-widest text-primary-foreground uppercase shadow-[var(--shadow-blood)] transition-colors hover:bg-blood-glow disabled:opacity-60"
                      >
                        {enviando ? (
                          <>
                            <Loader2 className="size-5 animate-spin" /> Enviando...
                          </>
                        ) : (
                          <>
                            <Check className="size-5" /> Confirmar e Pagar
                            {currentLot ? ` (${formatLotPrice(currentLot.priceCents)})` : ""}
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
                        onClick={() => fetchRegistration()}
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
                          {pollingPayment && (
                            <span className="text-[10px] tracking-wider text-muted-foreground normal-case">
                              · verificando automaticamente
                            </span>
                          )}
                        </div>

                        <p className="text-sm text-muted-foreground mb-6 max-w-lg">
                          Pague a taxa de inscrição
                          {registration.priceLot ? (
                            <> do <span className="text-foreground font-bold">{registration.priceLot.name}</span></>
                          ) : null}{" "}
                          de <span className="text-foreground font-bold">{registration.payment.amount.toLocaleString('pt-BR', { style: 'currency', currency: 'BRL' })}</span> via Pix abaixo para ativar sua participação:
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
                          {pollingPayment ? (
                            <> Verificando automaticamente a cada poucos segundos.</>
                          ) : (
                            <> Clique em <span className="text-foreground font-semibold">Atualizar</span> em instantes para visualizar a cobrança.</>
                          )}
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
                      {registration.priceLot && (
                        <li className="flex justify-between border-b border-border/40 pb-2 sm:border-0 sm:pb-0 sm:col-span-2">
                          <span className="text-muted-foreground">Lote:</span>
                          <span className="text-foreground font-medium">
                            {registration.priceLot.name} ({formatLotPrice(registration.priceLot.priceCents)})
                          </span>
                        </li>
                      )}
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
                        <span className="text-muted-foreground">Categoria de peso:</span>
                        <span className="text-foreground font-medium">{registration.weight}</span>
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

                  {/* Minha Chave */}
                  {isRegistrationActive && (
                    <div className="mt-8 border border-gold/20 bg-gold/5 p-6 rounded-lg">
                      <div className="flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between mb-4">
                        <div>
                          <h4 className="font-display text-xl text-gold uppercase tracking-wider">Minha Chave</h4>
                          <p className="mt-1 text-sm text-muted-foreground">
                            Acompanhe sua divisão e próximas lutas.
                          </p>
                        </div>
                        <a
                          href="/on-itapipoca/chaves"
                          className="text-xs font-semibold tracking-widest text-foreground uppercase underline hover:text-gold"
                        >
                          Ver todas as chaves
                        </a>
                      </div>
                      {loadingBracket ? (
                        <div className="flex items-center gap-2 text-sm text-muted-foreground">
                          <Loader2 className="size-4 animate-spin" /> Carregando chaveamento...
                        </div>
                      ) : myBracket ? (
                        <div>
                          <p className="mb-3 text-sm font-medium text-foreground">{myBracket.divisionLabel}</p>
                          <BracketDiagram
                            bracket={myBracket.bracket}
                            highlightRegistrationId={myBracket.myRegistrationId}
                          />
                        </div>
                      ) : (
                        <p className="text-sm text-muted-foreground">
                          Sua chave ainda não foi publicada. A organização divulgará após o fechamento das inscrições.
                        </p>
                      )}
                    </div>
                  )}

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
