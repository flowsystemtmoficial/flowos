import { useState, useMemo, lazy, Suspense } from "react";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAuth } from "@/hooks/use-auth";
import { useCt } from "@/hooks/use-ct-context";
import { useToast } from "@/hooks/use-toast";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Badge } from "@/components/ui/badge";
import {
  CheckCircle2,
  XCircle,
  UserCheck,
  Mail,
  Phone,
  Search,
  QrCode,
  Award,
  Download,
  Banknote,
  Camera,
  Swords,
  Trash2,
  Pencil,
  ChevronDown,
  SlidersHorizontal,
  Undo2,
} from "lucide-react";
import { cn, formatCurrency } from "@/lib/utils";
import type { Id } from "@convex/_generated/dataModel";
import { generateSeminarCertificate } from "@/lib/eventCertificates";
import QRCode from "qrcode";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from "@/components/ui/dialog";
import { Label } from "@/components/ui/label";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { ImageUpload } from "@/components/admin/ImageUpload";
import { PageLoader } from "@/router/PageLoader";

const FightCardLandscapeModal = lazy(() =>
  import("@/components/FightCardLandscapeModal").then((m) => ({
    default: m.FightCardLandscapeModal,
  })),
);
import { Collapsible, CollapsibleContent, CollapsibleTrigger } from "@/components/ui/collapsible";

const STATUS_META: Record<string, { label: string; color: string }> = {
  pending: {
    label: "Aguardando",
    color: "bg-amber-500/10 text-amber-400 border-amber-500/20",
  },
  confirmed: {
    label: "Confirmado",
    color: "bg-green-500/10 text-green-400 border-green-500/20",
  },
  cancelled: {
    label: "Cancelado",
    color: "bg-red-500/10 text-red-400 border-red-500/20",
  },
  waitlist: {
    label: "Lista de espera",
    color: "bg-slate-500/10 text-slate-400 border-slate-500/20",
  },
  checked_in: {
    label: "Check-in feito",
    color: "bg-blue-500/10 text-blue-400 border-blue-500/20",
  },
};

interface Props {
  eventId: Id<"events">;
  eventType: "graduation" | "tournament" | "seminar";
}

export function EventRegistrationsTable({ eventId, eventType }: Props) {
  const { token } = useAuth();
  const { toast } = useToast();

  const registrations = useQuery(api.events.listRegistrations, token ? { token, eventId } : "skip");
  const event = useQuery(api.events.getById, token ? { token, id: eventId } : "skip");
  const { myCT: unidade } = useCt();

  const approveRegistration = useMutation(api.events.approveRegistration);
  const rejectRegistration = useMutation(api.events.rejectRegistration);
  const restoreRegistration = useMutation(api.events.restoreRegistration);
  const deleteRegistration = useMutation(api.events.deleteRegistration);
  const checkInRegistration = useMutation(api.events.checkInRegistration);
  const setCompetitionResult = useMutation(api.events.setCompetitionResult);
  const updateRegistrationName = useMutation(api.events.updateRegistrationName);
  const approveEventCashPayment = useMutation(api.events.approveEventCashPayment);
  const updateRegistrationPhoto = useMutation(api.events.updateRegistrationPhoto);

  const [search, setSearch] = useState("");
  const [statusFilter, setStatusFilter] = useState<string>("all");
  const [filtersOpen, setFiltersOpen] = useState(false);
  const [showQR, setShowQR] = useState<{
    name: string;
    dataUrl: string;
  } | null>(null);
  /** Inscrição cuja foto está sendo editada no mini dialog. */
  const [editingPhoto, setEditingPhoto] = useState<{
    registrationId: Id<"eventRegistrations">;
    storageId: string;
    name: string;
  } | null>(null);
  /** Inscrição cujos dados (faixa/equipe/cidade/peso/altura/data nasc.) estão sendo editados. */
  const [editingData, setEditingData] = useState<{
    registrationId: Id<"eventRegistrations">;
    name: string;
    competitionDivision: string;
    competitionWeightKg: string;
    competitionHeightCm: string;
    belt: string;
    team: string;
    city: string;
    birthDate: string;
  } | null>(null);
  const [isSavingData, setIsSavingData] = useState(false);
  /** Seleção manual de dois inscritos para gerar card avulso. */
  const [pairPicker, setPairPicker] = useState<{
    open: boolean;
    aId: string;
    bId: string;
  }>({ open: false, aId: "", bId: "" });
  const [landscapeCardPair, setLandscapeCardPair] = useState<{
    a: any;
    b: any;
  } | null>(null);

  const filtered = useMemo(() => {
    if (!registrations) return [];
    const q = search.toLowerCase();
    return registrations.filter((r: any) => {
      if (statusFilter !== "all" && r.status !== statusFilter) return false;
      if (!q) return true;
      const name = r.student?.name ?? r.guestName ?? "";
      const email = r.student?.email ?? r.guestEmail ?? "";
      return name.toLowerCase().includes(q) || email.toLowerCase().includes(q);
    });
  }, [registrations, search, statusFilter]);

  const hasFilters = search.trim() !== "" || statusFilter !== "all";
  const activeFilterCount = (search.trim() ? 1 : 0) + (statusFilter !== "all" ? 1 : 0);

  const handleQrCode = async (reg: any) => {
    if (!reg.checkInToken) {
      toast({
        variant: "destructive",
        title: "Inscrição sem token de check-in.",
      });
      return;
    }
    try {
      const dataUrl = await QRCode.toDataURL(reg.checkInToken, {
        width: 320,
        margin: 1,
      });
      setShowQR({
        name: reg.student?.name ?? reg.guestName ?? "Inscrito",
        dataUrl,
      });
    } catch (e) {
      toast({
        variant: "destructive",
        title: "Erro ao gerar QR Code",
      });
    }
  };

  const handleCertificate = async (reg: any) => {
    if (!event || !unidade) return;
    const name = reg.student?.name ?? reg.guestName ?? "Participante";
    try {
      generateSeminarCertificate({
        participantName: name,
        eventTitle: event.title,
        eventDate: event.startsAt,
        ctName: unidade.name,
        ctLogoUrl: unidade.logoUrl,
      });
    } catch (e: any) {
      toast({
        variant: "destructive",
        title: "Erro ao gerar certificado",
        description: e.message,
      });
    }
  };

  return (
    <div className="rounded-2xl border border-card-border bg-card shadow-card overflow-hidden">
      <div className="p-4 border-b border-card-border">
        <Collapsible open={filtersOpen} onOpenChange={setFiltersOpen} className="w-full">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <CollapsibleTrigger asChild>
              <Button
                variant="outline"
                size="sm"
                className="h-9 border-card-border bg-card/60 gap-2"
              >
                <SlidersHorizontal className="w-3.5 h-3.5" />
                Filtros
                {hasFilters && (
                  <Badge className="h-5 min-w-5 px-1.5 bg-orange-500 text-[10px]">
                    {activeFilterCount}
                  </Badge>
                )}
                <ChevronDown
                  className={cn(
                    "w-3.5 h-3.5 text-muted-foreground transition-transform",
                    filtersOpen && "rotate-180",
                  )}
                />
              </Button>
            </CollapsibleTrigger>
          </div>
          <CollapsibleContent className="mt-3">
            <div className="rounded-xl border border-card-border bg-muted/20 p-4 space-y-3">
              <div className="relative w-full max-w-md">
                <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-muted-foreground" />
                <Input
                  className="pl-9 h-9"
                  placeholder="Buscar por nome ou e-mail..."
                  value={search}
                  onChange={(e) => setSearch(e.target.value)}
                />
              </div>
              <div className="space-y-1.5">
                <p className="text-[10px] font-semibold uppercase tracking-wide text-muted-foreground">
                  Status
                </p>
                <div className="flex items-center gap-1.5 flex-wrap">
                  {["all", "pending", "confirmed", "checked_in", "waitlist", "cancelled"].map(
                    (s) => {
                      const meta = STATUS_META[s];
                      const label = s === "all" ? "Todos" : meta?.label;
                      return (
                        <button
                          key={s}
                          type="button"
                          onClick={() => setStatusFilter(s)}
                          className={cn(
                            "px-2.5 py-1 rounded-md text-[11px] font-semibold border transition-all",
                            statusFilter === s
                              ? "bg-primary text-white border-primary"
                              : "bg-card text-muted-foreground border-card-border hover:border-primary/40",
                          )}
                        >
                          {label}
                        </button>
                      );
                    },
                  )}
                </div>
              </div>
              {hasFilters && (
                <Button
                  variant="ghost"
                  size="sm"
                  className="h-8 text-xs text-muted-foreground"
                  onClick={() => {
                    setSearch("");
                    setStatusFilter("all");
                  }}
                >
                  Limpar filtros
                </Button>
              )}
            </div>
          </CollapsibleContent>
        </Collapsible>
      </div>

      {registrations === undefined && (
        <div className="p-12 flex items-center justify-center">
          <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-orange-500" />
        </div>
      )}

      {registrations && filtered.length === 0 && (
        <div className="p-12 text-center text-sm text-muted-foreground">
          Nenhuma inscrição ainda.
        </div>
      )}

      {filtered.length > 0 && (
        <div className="divide-y divide-card-border">
          {filtered.map((r: any) => {
            const meta = STATUS_META[r.status];
            const name = r.student?.name ?? r.guestName ?? "Convidado";
            const email = r.student?.email ?? r.guestEmail;
            const phone = r.student?.phone ?? r.guestPhone;
            const initial = name.trim()[0]?.toUpperCase() ?? "?";
            return (
              <div
                key={r._id}
                className="p-4 flex flex-wrap items-center gap-3 hover:bg-muted/20 transition-colors"
              >
                {eventType === "tournament" && (
                  <button
                    type="button"
                    onClick={() =>
                      setEditingPhoto({
                        registrationId: r._id,
                        storageId: r.photoStorageId ?? "",
                        name,
                      })
                    }
                    title="Editar foto"
                    className="relative w-11 h-11 rounded-full overflow-hidden border-2 border-card-border bg-muted/30 flex-shrink-0 group/photo focus:outline-none focus:ring-2 focus:ring-orange-500/60"
                  >
                    {r.photoUrl ? (
                      <img
                        src={r.photoUrl}
                        alt={name}
                        className="absolute inset-0 w-full h-full object-cover"
                      />
                    ) : (
                      <span className="absolute inset-0 flex items-center justify-center text-sm font-bold text-muted-foreground">
                        {initial}
                      </span>
                    )}
                    <span className="absolute inset-0 bg-black/0 group-hover/photo:bg-black/40 transition-colors flex items-center justify-center text-white opacity-0 group-hover/photo:opacity-100">
                      <Camera className="w-4 h-4" />
                    </span>
                  </button>
                )}
                <div className="flex-1 min-w-[180px]">
                  <p className="font-bold text-foreground text-sm">{name}</p>
                  <div className="flex items-center gap-3 text-xs text-muted-foreground mt-0.5 flex-wrap">
                    {email && (
                      <span className="inline-flex items-center gap-1">
                        <Mail className="w-3 h-3" /> {email}
                      </span>
                    )}
                    {phone && (
                      <span className="inline-flex items-center gap-1">
                        <Phone className="w-3 h-3" /> {phone}
                      </span>
                    )}
                  </div>
                  {eventType === "tournament" &&
                    (r.competitionDivision || r.competitionWeightKg || r.competitionHeightCm) && (
                      <p className="text-[11px] text-amber-400 mt-1">
                        {r.competitionDivision}
                        {r.competitionWeightKg && ` · ${r.competitionWeightKg} kg`}
                        {r.competitionHeightCm && ` · ${r.competitionHeightCm} cm`}
                      </p>
                    )}
                </div>

                <Badge variant="outline" className={meta?.color}>
                  {meta?.label}
                </Badge>

                {r.payment && (
                  <div className="flex items-center gap-1.5">
                    <span className="text-xs font-semibold text-foreground">
                      {formatCurrency(r.payment.expectedAmount)}
                    </span>
                    {r.payment.paymentMethod === "cash" && (
                      <Badge
                        variant="outline"
                        className={cn(
                          "gap-1",
                          r.payment.status === "paid"
                            ? "bg-emerald-500/10 text-emerald-400 border-emerald-500/20"
                            : "bg-amber-500/10 text-amber-400 border-amber-500/20",
                        )}
                      >
                        <Banknote className="w-3 h-3" />
                        {r.payment.status === "paid" ? "Dinheiro · pago" : "Dinheiro"}
                      </Badge>
                    )}
                  </div>
                )}

                <div className="flex items-center gap-2 flex-wrap ml-auto">
                  {eventType === "tournament" && (
                    <input
                      type="text"
                      defaultValue={r.competitionResult ?? ""}
                      placeholder="Resultado..."
                      className="h-8 px-2 text-xs rounded-md border border-card-border bg-muted/30 w-32 focus:outline-none focus:border-primary"
                      onBlur={async (e) => {
                        if (!token) return;
                        if (e.target.value === (r.competitionResult ?? "")) return;
                        try {
                          await setCompetitionResult({
                            token,
                            registrationId: r._id,
                            competitionResult: e.target.value || undefined,
                          });
                          toast({ title: "Resultado salvo" });
                        } catch (e: any) {
                          toast({
                            variant: "destructive",
                            title: "Erro",
                            description: e.message,
                          });
                        }
                      }}
                    />
                  )}
                  <DropdownMenu>
                    <DropdownMenuTrigger asChild>
                      <Button
                        size="sm"
                        variant="outline"
                        className="h-8 gap-1.5 border-card-border"
                      >
                        Ações
                        <ChevronDown className="w-3.5 h-3.5 opacity-60" />
                      </Button>
                    </DropdownMenuTrigger>
                    <DropdownMenuContent align="end" className="bg-card border-card-border w-52">
                      {r.payment?.paymentMethod === "cash" &&
                        r.payment.cashApprovalStatus === "pending" && (
                          <DropdownMenuItem
                            onClick={async () => {
                              if (!token) return;
                              if (
                                !confirm(
                                  `Confirmar recebimento de ${formatCurrency(r.payment.expectedAmount)} em dinheiro?`,
                                )
                              )
                                return;
                              try {
                                await approveEventCashPayment({
                                  token,
                                  registrationId: r._id,
                                });
                                toast({ title: "Pagamento confirmado" });
                              } catch (e: any) {
                                toast({
                                  variant: "destructive",
                                  title: "Erro",
                                  description: e.message,
                                });
                              }
                            }}
                          >
                            <Banknote className="w-4 h-4 mr-2 text-amber-400" />
                            Confirmar dinheiro
                          </DropdownMenuItem>
                        )}
                      {r.status === "pending" &&
                        !(
                          r.payment?.paymentMethod === "cash" &&
                          r.payment.cashApprovalStatus === "pending"
                        ) && (
                          <DropdownMenuItem
                            onClick={async () => {
                              if (!token) return;
                              try {
                                await approveRegistration({
                                  token,
                                  registrationId: r._id,
                                });
                                toast({ title: "Inscrição aprovada" });
                              } catch (e: any) {
                                toast({
                                  variant: "destructive",
                                  title: "Erro",
                                  description: e.message,
                                });
                              }
                            }}
                          >
                            <CheckCircle2 className="w-4 h-4 mr-2 text-green-400" />
                            Aprovar
                          </DropdownMenuItem>
                        )}
                      {r.status !== "checked_in" && r.status !== "cancelled" && (
                        <DropdownMenuItem
                          onClick={async () => {
                            if (!token) return;
                            try {
                              await checkInRegistration({
                                token,
                                registrationId: r._id,
                              });
                              toast({ title: "Check-in realizado" });
                            } catch (e: any) {
                              toast({
                                variant: "destructive",
                                title: "Erro",
                                description: e.message,
                              });
                            }
                          }}
                        >
                          <UserCheck className="w-4 h-4 mr-2 text-blue-400" />
                          Check-in
                        </DropdownMenuItem>
                      )}
                      <DropdownMenuItem onClick={() => handleQrCode(r)}>
                        <QrCode className="w-4 h-4 mr-2" />
                        QR Code
                      </DropdownMenuItem>
                      {eventType === "seminar" && r.status === "checked_in" && (
                        <DropdownMenuItem onClick={() => handleCertificate(r)}>
                          <Award className="w-4 h-4 mr-2 text-sky-400" />
                          Certificado
                        </DropdownMenuItem>
                      )}
                      {eventType === "tournament" && (
                        <>
                          <DropdownMenuItem
                            onClick={() =>
                              setEditingData({
                                registrationId: r._id,
                                name,
                                competitionDivision: r.competitionDivision ?? "",
                                competitionWeightKg:
                                  r.competitionWeightKg !== undefined &&
                                  r.competitionWeightKg !== null
                                    ? String(r.competitionWeightKg)
                                    : "",
                                competitionHeightCm:
                                  r.competitionHeightCm !== undefined &&
                                  r.competitionHeightCm !== null
                                    ? String(r.competitionHeightCm)
                                    : "",
                                belt: r.belt ?? "",
                                team: r.team ?? "",
                                city: r.city ?? "",
                                birthDate: r.birthDate ?? r.student?.birthDate ?? "",
                              })
                            }
                          >
                            <Pencil className="w-4 h-4 mr-2 text-amber-300" />
                            Editar dados
                          </DropdownMenuItem>
                          <DropdownMenuItem
                            onClick={() =>
                              setPairPicker((prev) =>
                                !prev.aId
                                  ? { open: true, aId: r._id, bId: prev.bId }
                                  : prev.aId === r._id
                                    ? { open: true, aId: "", bId: prev.bId }
                                    : {
                                        open: true,
                                        aId: prev.aId,
                                        bId: r._id,
                                      },
                              )
                            }
                          >
                            <Swords className="w-4 h-4 mr-2 text-orange-300" />
                            Selecionar para card
                          </DropdownMenuItem>
                        </>
                      )}
                      {r.status === "cancelled" && (
                        <DropdownMenuItem
                          onClick={async () => {
                            if (!token) return;
                            try {
                              const result = await restoreRegistration({
                                token,
                                registrationId: r._id,
                              });
                              const statusLabel =
                                STATUS_META[result.status]?.label ?? result.status;
                              toast({
                                title: "Inscrição reativada",
                                description: `Status: ${statusLabel}`,
                              });
                            } catch (e: any) {
                              toast({
                                variant: "destructive",
                                title: "Erro",
                                description: e.message,
                              });
                            }
                          }}
                        >
                          <Undo2 className="w-4 h-4 mr-2 text-green-400" />
                          Reativar inscrição
                        </DropdownMenuItem>
                      )}
                      {r.status !== "cancelled" && (
                        <>
                          <DropdownMenuSeparator />
                          <DropdownMenuItem
                            className="text-red-400 focus:text-red-300"
                            onClick={async () => {
                              if (!token) return;
                              if (!confirm("Cancelar esta inscrição?")) return;
                              try {
                                await rejectRegistration({
                                  token,
                                  registrationId: r._id,
                                });
                                toast({ title: "Inscrição cancelada" });
                              } catch (e: any) {
                                toast({
                                  variant: "destructive",
                                  title: "Erro",
                                  description: e.message,
                                });
                              }
                            }}
                          >
                            <XCircle className="w-4 h-4 mr-2" />
                            Cancelar inscrição
                          </DropdownMenuItem>
                        </>
                      )}
                      <DropdownMenuSeparator />
                      <DropdownMenuItem
                        className="text-red-400 focus:text-red-300"
                        onClick={async () => {
                          if (!token) return;
                          if (
                            !confirm(
                              "Excluir esta inscrição definitivamente? Esta ação não pode ser desfeita.",
                            )
                          )
                            return;
                          try {
                            await deleteRegistration({
                              token,
                              registrationId: r._id,
                            });
                            toast({ title: "Inscrição excluída" });
                          } catch (e: any) {
                            toast({
                              variant: "destructive",
                              title: "Erro ao excluir",
                              description: e.message,
                            });
                          }
                        }}
                      >
                        <Trash2 className="w-4 h-4 mr-2" />
                        Excluir inscrição
                      </DropdownMenuItem>
                    </DropdownMenuContent>
                  </DropdownMenu>
                </div>
              </div>
            );
          })}
        </div>
      )}

      {showQR && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/70 backdrop-blur-sm p-6"
          onClick={() => setShowQR(null)}
        >
          <div
            className="bg-card rounded-2xl border border-card-border p-6 max-w-sm w-full text-center"
            onClick={(e) => e.stopPropagation()}
          >
            <h3 className="text-base font-bold mb-1">QR Code de check-in</h3>
            <p className="text-xs text-muted-foreground mb-4">{showQR.name}</p>
            <img src={showQR.dataUrl} alt="QR de check-in" className="mx-auto rounded-lg" />
            <div className="mt-4 flex gap-2 justify-center">
              <a href={showQR.dataUrl} download={`checkin-${showQR.name.replace(/\s+/g, "-")}.png`}>
                <Button size="sm" variant="outline">
                  <Download className="w-3.5 h-3.5 mr-1.5" /> Baixar
                </Button>
              </a>
            </div>
          </div>
        </div>
      )}

      {/* Mini dialog: atualizar foto do inscrito */}
      <Dialog open={!!editingPhoto} onOpenChange={(v) => !v && setEditingPhoto(null)}>
        <DialogContent className="max-w-md">
          <DialogHeader>
            <DialogTitle>Foto do inscrito</DialogTitle>
            <DialogDescription>{editingPhoto?.name}</DialogDescription>
          </DialogHeader>
          {editingPhoto && (
            <div className="space-y-3 py-2">
              <Label className="text-xs">Imagem</Label>
              <ImageUpload
                value={editingPhoto.storageId}
                onChange={(storageId) => setEditingPhoto({ ...editingPhoto, storageId })}
                aspectRatio="portrait"
                className="aspect-[3/4] w-full max-w-[220px] mx-auto"
              />
              <p className="text-[11px] text-muted-foreground text-center">
                Foto vertical (3:4) funciona melhor no card.
              </p>
            </div>
          )}
          <DialogFooter className="gap-2">
            {editingPhoto?.storageId && (
              <Button
                variant="ghost"
                className="text-red-400 hover:text-red-300"
                onClick={async () => {
                  if (!token || !editingPhoto) return;
                  try {
                    await updateRegistrationPhoto({
                      token,
                      registrationId: editingPhoto.registrationId,
                      photoStorageId: undefined,
                    });
                    toast({ title: "Foto removida" });
                    setEditingPhoto(null);
                  } catch (e: any) {
                    toast({
                      variant: "destructive",
                      title: "Erro",
                      description: e.message,
                    });
                  }
                }}
              >
                <Trash2 className="w-3.5 h-3.5 mr-1.5" />
                Remover
              </Button>
            )}
            <Button variant="outline" onClick={() => setEditingPhoto(null)}>
              Cancelar
            </Button>
            <Button
              onClick={async () => {
                if (!token || !editingPhoto) return;
                try {
                  await updateRegistrationPhoto({
                    token,
                    registrationId: editingPhoto.registrationId,
                    photoStorageId: (editingPhoto.storageId as Id<"_storage">) || undefined,
                  });
                  toast({ title: "Foto salva" });
                  setEditingPhoto(null);
                } catch (e: any) {
                  toast({
                    variant: "destructive",
                    title: "Erro",
                    description: e.message,
                  });
                }
              }}
            >
              Salvar
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      {/* Edição dos dados do inscrito (faixa/equipe/cidade/...) */}
      <Dialog open={!!editingData} onOpenChange={(v) => !v && setEditingData(null)}>
        <DialogContent className="max-w-lg">
          <DialogHeader>
            <DialogTitle>Editar dados do inscrito</DialogTitle>
            <DialogDescription>{editingData?.name}</DialogDescription>
          </DialogHeader>
          {editingData && (
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 py-2">
              <div className="sm:col-span-2">
                <Label htmlFor="ed-name" className="text-xs">
                  Nome
                </Label>
                <Input
                  id="ed-name"
                  value={editingData.name}
                  onChange={(e) => setEditingData({ ...editingData, name: e.target.value })}
                  placeholder="Nome do inscrito"
                />
              </div>
              <div>
                <Label htmlFor="ed-div" className="text-xs">
                  Categoria/Divisão
                </Label>
                <Input
                  id="ed-div"
                  value={editingData.competitionDivision}
                  onChange={(e) =>
                    setEditingData({
                      ...editingData,
                      competitionDivision: e.target.value,
                    })
                  }
                  placeholder="Ex.: Adulto azul"
                />
              </div>
              <div>
                <Label htmlFor="ed-weight" className="text-xs">
                  Peso (kg)
                </Label>
                <Input
                  id="ed-weight"
                  type="number"
                  step="0.1"
                  value={editingData.competitionWeightKg}
                  onChange={(e) =>
                    setEditingData({
                      ...editingData,
                      competitionWeightKg: e.target.value,
                    })
                  }
                  placeholder="Ex.: 76"
                />
              </div>
              <div>
                <Label htmlFor="ed-height" className="text-xs">
                  Altura (cm)
                </Label>
                <Input
                  id="ed-height"
                  type="number"
                  step="1"
                  min="1"
                  max="250"
                  value={editingData.competitionHeightCm}
                  onChange={(e) =>
                    setEditingData({
                      ...editingData,
                      competitionHeightCm: e.target.value,
                    })
                  }
                  placeholder="Ex.: 172"
                />
              </div>
              <div>
                <Label htmlFor="ed-belt" className="text-xs">
                  Faixa
                </Label>
                <Input
                  id="ed-belt"
                  value={editingData.belt}
                  onChange={(e) => setEditingData({ ...editingData, belt: e.target.value })}
                  placeholder="Ex.: Branca"
                />
              </div>
              <div>
                <Label htmlFor="ed-team" className="text-xs">
                  Equipe
                </Label>
                <Input
                  id="ed-team"
                  value={editingData.team}
                  onChange={(e) => setEditingData({ ...editingData, team: e.target.value })}
                  placeholder="Ex.: Team JR"
                />
              </div>
              <div>
                <Label htmlFor="ed-city" className="text-xs">
                  Cidade/UF
                </Label>
                <Input
                  id="ed-city"
                  value={editingData.city}
                  onChange={(e) => setEditingData({ ...editingData, city: e.target.value })}
                  placeholder="Ex.: Assú/RN"
                />
              </div>
              <div>
                <Label htmlFor="ed-birth" className="text-xs">
                  Data de nascimento
                </Label>
                <Input
                  id="ed-birth"
                  type="date"
                  value={editingData.birthDate}
                  onChange={(e) =>
                    setEditingData({
                      ...editingData,
                      birthDate: e.target.value,
                    })
                  }
                />
              </div>
            </div>
          )}
          <DialogFooter>
            <Button variant="outline" onClick={() => setEditingData(null)} disabled={isSavingData}>
              Cancelar
            </Button>
            <Button
              disabled={isSavingData}
              onClick={async () => {
                if (!token || !editingData) return;
                setIsSavingData(true);
                try {
                  const weight = editingData.competitionWeightKg.trim();
                  const height = editingData.competitionHeightCm.trim();
                  const name = editingData.name.trim();
                  if (name) {
                    await updateRegistrationName({
                      token,
                      registrationId: editingData.registrationId,
                      name,
                    });
                  }
                  await setCompetitionResult({
                    token,
                    registrationId: editingData.registrationId,
                    competitionDivision: editingData.competitionDivision.trim() || undefined,
                    competitionWeightKg: weight ? Number(weight) : undefined,
                    competitionHeightCm: height ? Number(height) : undefined,
                    belt: editingData.belt.trim() || undefined,
                    team: editingData.team.trim() || undefined,
                    city: editingData.city.trim() || undefined,
                    birthDate: editingData.birthDate.trim() || undefined,
                  });
                  toast({ title: "Dados atualizados" });
                  setEditingData(null);
                } catch (e: any) {
                  toast({
                    variant: "destructive",
                    title: "Erro",
                    description: e.message,
                  });
                } finally {
                  setIsSavingData(false);
                }
              }}
            >
              Salvar
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      {/* Seleção de par para gerar card avulso */}
      <Dialog
        open={pairPicker.open}
        onOpenChange={(v) => setPairPicker((prev) => ({ ...prev, open: v }))}
      >
        <DialogContent className="max-w-lg">
          <DialogHeader>
            <DialogTitle>Gerar card</DialogTitle>
            <DialogDescription>
              Escolha dois inscritos para montar o card no formato paisagem (1274×718).
            </DialogDescription>
          </DialogHeader>
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 py-2">
            <div>
              <Label htmlFor="pair-a" className="text-xs">
                Lutador A
              </Label>
              <select
                id="pair-a"
                value={pairPicker.aId}
                onChange={(e) => setPairPicker({ ...pairPicker, aId: e.target.value })}
                className="h-10 w-full rounded-md border border-card-border bg-card px-3 text-sm focus:outline-none focus:border-orange-500"
              >
                <option value="">Selecione…</option>
                {(registrations ?? []).map((r: any) => (
                  <option key={r._id} value={r._id} disabled={r._id === pairPicker.bId}>
                    {r.student?.name ?? r.guestName ?? "Convidado"}
                  </option>
                ))}
              </select>
            </div>
            <div>
              <Label htmlFor="pair-b" className="text-xs">
                Lutador B
              </Label>
              <select
                id="pair-b"
                value={pairPicker.bId}
                onChange={(e) => setPairPicker({ ...pairPicker, bId: e.target.value })}
                className="h-10 w-full rounded-md border border-card-border bg-card px-3 text-sm focus:outline-none focus:border-orange-500"
              >
                <option value="">Selecione…</option>
                {(registrations ?? []).map((r: any) => (
                  <option key={r._id} value={r._id} disabled={r._id === pairPicker.aId}>
                    {r.student?.name ?? r.guestName ?? "Convidado"}
                  </option>
                ))}
              </select>
            </div>
          </div>
          <DialogFooter className="gap-2">
            <Button
              variant="ghost"
              onClick={() => setPairPicker({ open: false, aId: "", bId: "" })}
            >
              Cancelar
            </Button>
            <Button
              disabled={!pairPicker.aId || !pairPicker.bId}
              onClick={() => {
                const a = (registrations ?? []).find((r: any) => r._id === pairPicker.aId);
                const b = (registrations ?? []).find((r: any) => r._id === pairPicker.bId);
                if (!a || !b) return;
                setLandscapeCardPair({ a, b });
                setPairPicker({ open: false, aId: "", bId: "" });
              }}
            >
              <Swords className="w-3.5 h-3.5 mr-1.5" />
              Gerar
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      {/* Modal do card */}
      {event && unidade && landscapeCardPair && (
        <Suspense fallback={<PageLoader />}>
          <FightCardLandscapeModal
            open={!!landscapeCardPair}
            onOpenChange={(v) => !v && setLandscapeCardPair(null)}
            registrationA={landscapeCardPair?.a ?? null}
            registrationB={landscapeCardPair?.b ?? null}
            event={{
              title: event.title,
              startsAt: event.startsAt,
              location: event.location ?? null,
              cardEdition: (event as { cardEdition?: string }).cardEdition ?? null,
            }}
            unidade={{
              name: unidade.name,
              logoUrl: (unidade as any).logoUrl || (unidade as any).logo || null,
            }}
            sponsors={(event as any).sponsors ?? []}
          />
        </Suspense>
      )}
    </div>
  );
}
