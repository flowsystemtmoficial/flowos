import { useState, useEffect, useCallback } from "react";
import { useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import type { Id } from "@convex/_generated/dataModel";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  User,
  Mail,
  ShieldCheck,
  Building2,
  Plug,
  ImageIcon,
  Trash2,
} from "lucide-react";
import { Separator } from "@/components/ui/separator";
import { Link } from "wouter";
import { useAuth } from "@/hooks/use-auth";
import { useMyCTWithLanding } from "@/hooks/use-my-ct-landing";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Badge } from "@/components/ui/badge";
import { cn } from "@/lib/utils";
import { ImageUpload } from "@/components/admin/ImageUpload";
import { useAutoSave } from "@/hooks/use-auto-save";
import { AutoSaveStatus } from "@/components/AutoSaveStatus";
import { Button } from "@/components/ui/button";
import { settingsRoutes } from "@/lib/settingsRoutes";

export function ProfileSection() {
  const { user, token } = useAuth();
  const myCT = useMyCTWithLanding();

  const updateProfile = useMutation(api.auth.updateProfile);
  const updateAvatar = useMutation(api.auth.updateAvatar);
  const updateCT = useMutation(api.cts.updateCT);

  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  const [ctName, setCtName] = useState("");
  const [logo, setLogo] = useState("");
  const [description, setDescription] = useState("");
  const [pilotEnabled, setPilotEnabled] = useState(true);
  const [pilotDurationDays, setPilotDurationDays] = useState(30);
  const [dashboardBannerImage, setDashboardBannerImage] = useState("");

  useEffect(() => {
    if (user) {
      setName(user.name);
      setEmail(user.email);
    }
  }, [user]);

  useEffect(() => {
    if (myCT) {
      setCtName(myCT.name);
      setLogo(myCT.logo || "");
      setDescription(myCT.description || "");
      setPilotEnabled(myCT.pilotEnabled ?? true);
      setPilotDurationDays(myCT.pilotDurationDays ?? 30);
      setDashboardBannerImage(
        myCT.dashboardBanner?.backgroundImageId ??
          myCT.dashboardBanner?.backgroundImage ??
          "",
      );
    }
  }, [myCT]);

  const isAdmin = user?.role === "admin";
  const autoSaveEnabled = !!user && !!token && (!isAdmin || !!myCT);

  const onSave = useCallback(
    async (values: {
      name: string;
      email: string;
      ctName: string;
      dashboardBannerImage: string;
      logo: string;
    }) => {
      if (!token) return;

      await updateProfile({ token, name: values.name, email: values.email });

      if (isAdmin && myCT) {
        await updateCT({
          token,
          name: values.ctName,
          ownerName: values.name,
          logo: values.logo,
          description,
          email: values.email,
          pilotEnabled,
          pilotDurationDays,
          dashboardBanner: values.dashboardBannerImage
            ? {
                backgroundImageId: values.dashboardBannerImage as Id<"_storage">,
                backgroundImage: values.dashboardBannerImage,
              }
            : {
                backgroundImage: undefined,
                backgroundImageId: undefined,
              },
        });

        if (values.logo) {
          await updateAvatar({ token, storageId: values.logo });
        }
      }
    },
    [
      token,
      isAdmin,
      myCT,
      updateProfile,
      updateCT,
      description,
      pilotEnabled,
      pilotDurationDays,
      updateAvatar,
    ],
  );

  const { saveStatus, triggerSave } = useAutoSave({
    values: { name, email, ctName, dashboardBannerImage, logo },
    onSave,
    enabled: autoSaveEnabled,
    validate: (values) => !!values.name.trim() && !!values.email.trim(),
    resetKey: `${user?._id ?? ""}-${myCT?._id ?? ""}`,
  });

  const inputClass =
    "h-10 bg-card border-card-border text-foreground placeholder:text-muted-foreground focus-visible:ring-primary/30";

  const profileCardClass =
    "bg-card border-card-border rounded-2xl shadow-card card-accent-top overflow-hidden";

  return (
    <div className="space-y-6">
      <div className="flex flex-col lg:flex-row lg:items-start justify-between gap-4">
        <div className="flex flex-wrap gap-2">
          <Badge variant="outline" className="bg-card border-card-border font-medium">
            <ShieldCheck className="w-3 h-3 mr-1.5 text-primary" />
            {isAdmin ? "Administrador" : "Usuário"}
          </Badge>
          {isAdmin && myCT && (
            <Badge variant="outline" className="bg-card border-card-border font-medium">
              <Building2 className="w-3 h-3 mr-1.5 text-primary" />
              {myCT.name}
            </Badge>
          )}
        </div>
        <AutoSaveStatus status={saveStatus} />
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 w-full">
        <div className="lg:col-span-4 space-y-6">
          <Card className={cn(profileCardClass, "card-hover-glow")}>
            <CardContent className="pt-8 pb-6 flex flex-col items-center text-center">
              <div className="w-32 h-32 mb-6">
                <ImageUpload
                  value={logo}
                  onChange={(newLogo) => {
                    setLogo(newLogo);
                    triggerSave({ logo: newLogo });
                  }}
                  className="w-full h-full rounded-full border-4 border-primary/20 ring-4 ring-black/20"
                  aspectRatio="square"
                />
              </div>

              <h2 className="text-xl font-bold text-foreground">{user?.name}</h2>
              <p className="text-sm text-muted-foreground mb-4">{user?.email}</p>

              <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-primary/10 border border-primary/20 text-primary text-xs font-bold uppercase tracking-wider">
                <ShieldCheck className="w-3 h-3" />
                {isAdmin ? "Administrador" : "Usuário"}
              </div>
            </CardContent>
            <Separator className="bg-card-border" />
            <CardContent className="py-4 space-y-3">
              <div className="flex items-center justify-between text-xs text-muted-foreground">
                <span>Membro desde</span>
                <span className="text-foreground font-medium">
                  {user?.createdAt ? new Date(user.createdAt).toLocaleDateString("pt-BR") : "-"}
                </span>
              </div>
            </CardContent>
          </Card>
        </div>

        <div className="lg:col-span-8 space-y-8">
          <Card className={profileCardClass}>
            <CardHeader className="flex flex-col sm:flex-row sm:items-start justify-between gap-4 space-y-0 pb-4">
              <div className="space-y-1">
                <CardTitle className="text-foreground flex items-center gap-2 text-lg">
                  <div className="p-1.5 rounded-lg bg-primary/10 border border-primary/20">
                    <User className="w-4 h-4 text-primary" />
                  </div>
                  Informações gerais
                </CardTitle>
                <CardDescription className="text-muted-foreground text-sm">
                  Gerencie seus dados pessoais e as informações da sua academia.
                </CardDescription>
              </div>
            </CardHeader>
            <CardContent className="space-y-8">
              <div className="space-y-4 rounded-xl border border-card-border bg-muted/10 p-4 sm:p-5">
                <h3 className="text-xs font-black text-foreground uppercase tracking-wider flex items-center gap-2">
                  <User className="w-3.5 h-3.5 text-primary" />
                  Dados pessoais
                </h3>
                <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                  <div className="grid gap-2">
                    <Label htmlFor="name" className="text-muted-foreground">
                      Nome Completo
                    </Label>
                    <div className="relative">
                      <User className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-[#6A7180]" />
                      <Input
                        id="name"
                        value={name}
                        onChange={(e) => setName(e.target.value)}
                        className={cn(inputClass, "pl-10")}
                        placeholder="Seu nome"
                      />
                    </div>
                  </div>
                  <div className="grid gap-2">
                    <Label htmlFor="email" className="text-muted-foreground">
                      E-mail de Acesso
                    </Label>
                    <div className="relative">
                      <Mail className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-[#6A7180]" />
                      <Input
                        id="email"
                        type="email"
                        value={email}
                        onChange={(e) => setEmail(e.target.value)}
                        className={cn(inputClass, "pl-10")}
                        placeholder="seu@email.com"
                      />
                    </div>
                  </div>
                  {isAdmin && (
                    <div className="grid gap-2 md:col-span-2">
                      <Label htmlFor="ctName" className="text-muted-foreground">
                        Nome do seu negocio
                      </Label>
                      <div className="relative">
                        <Building2 className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-[#6A7180]" />
                        <Input
                          id="ctName"
                          value={ctName}
                          onChange={(e) => setCtName(e.target.value)}
                          className={cn(inputClass, "pl-10")}
                          placeholder="Ex: Garagem Motocar"
                        />
                      </div>
                    </div>
                  )}

                  {isAdmin && (
                    <div className="grid gap-2 md:col-span-2">
                      <Label className="text-muted-foreground flex items-center gap-2">
                        <ImageIcon className="w-3.5 h-3.5" />
                        Imagem de fundo do Resumo
                      </Label>
                      <p className="text-xs text-muted-foreground -mt-1">
                        Aparece no banner da página inicial do painel.
                      </p>
                      <div className="flex flex-col sm:flex-row gap-3 sm:items-start">
                        <div className="w-full sm:max-w-md h-36">
                          <ImageUpload
                            value={dashboardBannerImage}
                            onChange={setDashboardBannerImage}
                            aspectRatio="video"
                            className="h-full"
                          />
                        </div>
                        {dashboardBannerImage ? (
                          <Button
                            type="button"
                            variant="outline"
                            size="sm"
                            className="h-9 border-card-border shrink-0"
                            onClick={() => setDashboardBannerImage("")}
                          >
                            <Trash2 className="w-4 h-4 mr-2" />
                            Remover imagem
                          </Button>
                        ) : null}
                      </div>
                    </div>
                  )}
                </div>
              </div>

              {isAdmin && (
                <>
                  <Separator className="bg-card-border" />

                  <div className="rounded-xl border border-card-border bg-muted/10 p-4 sm:p-5">
                    <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
                      <div className="space-y-1">
                        <h3 className="text-xs font-black text-foreground uppercase tracking-wider flex items-center gap-2">
                          <Plug className="w-3.5 h-3.5 text-primary" />
                          Pagamentos Pix
                        </h3>
                        <p className="text-sm text-muted-foreground">
                          Configure a Infinity Pay em Integrações para gerar Pix automático nas
                          parcelas.
                        </p>
                      </div>
                      <Button
                        variant="outline"
                        className="h-10 border-card-border shrink-0"
                        asChild
                      >
                        <Link href={settingsRoutes.integracoes}>
                          Abrir integrações
                          <Plug className="w-4 h-4 ml-2" />
                        </Link>
                      </Button>
                    </div>
                  </div>
                </>
              )}
            </CardContent>
          </Card>
        </div>
      </div>
    </div>
  );
}
