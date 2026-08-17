import { FightFlowLogo } from "@/components/FightFlowLogo";
import { useState } from "react";
import { useQuery } from "convex/react";
import { api } from "@convex/_generated/api";
import { Building2, Globe, Loader2, Search } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";
import type { SavedMobileCt } from "@/lib/mobile-ct-storage";

type CtSearchResult = {
  _id: string;
  name: string;
  subdomain: string;
  customDomain?: string;
};

type MobileCtPickerProps = {
  onSelect: (unidade: SavedMobileCt) => Promise<void>;
  intent?: string | null;
};

function normalizeInput(raw: string): SavedMobileCt | null {
  const value = raw.trim().toLowerCase();
  if (!value) return null;

  const withoutProtocol = value.replace(/^https?:\/\//, "").replace(/\/.*$/, "");
  if (withoutProtocol.includes(".")) {
    return { subdomain: withoutProtocol, isCustom: true };
  }

  if (!/^[a-z0-9-]{2,}$/.test(withoutProtocol)) {
    return null;
  }

  return { subdomain: withoutProtocol, isCustom: false };
}

function ctSearchResultToSaved(unidade: CtSearchResult): SavedMobileCt {
  const customDomain = unidade.customDomain?.trim();
  if (customDomain) {
    return { subdomain: customDomain.toLowerCase(), isCustom: true };
  }
  return { subdomain: unidade.subdomain, isCustom: false };
}

export default function MobileCtPicker({ onSelect, intent }: MobileCtPickerProps) {
  const isRegistration = intent === "criar-conta";

  const [domainInput, setDomainInput] = useState("");
  const [nameSearch, setNameSearch] = useState("");
  const [pending, setPending] = useState<SavedMobileCt | null>(null);
  const [selectedFromName, setSelectedFromName] = useState<CtSearchResult | null>(null);
  const [isSaving, setIsSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const lookup = pending
    ? {
        domain: pending.subdomain,
        isCustom: pending.isCustom,
        minimal: true as const,
      }
    : "skip";

  const ctPreview = useQuery(api.cts.getByDomain, lookup);
  const nameResults = useQuery(
    api.cts.searchByName,
    nameSearch.trim().length >= 3 ? { name: nameSearch } : "skip",
  );

  const handleDomainSearch = () => {
    setError(null);
    setSelectedFromName(null);
    const normalized = normalizeInput(domainInput);
    if (!normalized) {
      setError("Informe o código da academia (ex.: meuct) ou domínio completo.");
      setPending(null);
      return;
    }
    setPending(normalized);
  };

  const handleSelectFromName = (unidade: CtSearchResult) => {
    setError(null);
    setSelectedFromName(unidade);
    setPending(ctSearchResultToSaved(unidade));
  };

  const handleConfirm = async () => {
    if (!pending || !ctPreview) return;

    setIsSaving(true);
    try {
      await onSelect(pending);
    } finally {
      setIsSaving(false);
    }
  };

  const isSearching = pending !== null && ctPreview === undefined;
  const notFound = pending !== null && ctPreview === null;
  const canConfirm = Boolean(ctPreview && pending);

  const confirmLabel = isSaving
    ? "Aguarde..."
    : isRegistration
      ? "Continuar para matrícula"
      : "Continuar";

  return (
    <div className="flex min-h-screen flex-col items-center justify-center bg-[#050505] px-6 py-10">
      <div className="mb-8 text-center">
        <FightFlowLogo className="mx-auto mb-4 h-16" />
        <h1 className="text-2xl font-bold text-white">FitFlow</h1>
        <p className="mt-2 text-sm text-white/60">
          {isRegistration
            ? "Em qual academia você quer se cadastrar?"
            : "Informe sua academia para continuar"}
        </p>
      </div>

      <Card className="w-full max-w-md border-white/10 bg-card/90 backdrop-blur">
        <CardHeader>
          <CardTitle className="flex items-center gap-2 text-lg">
            <Building2 className="h-5 w-5 text-orange-500" />
            {isRegistration ? "Escolher academia" : "Selecionar academia"}
          </CardTitle>
          <CardDescription>
            Busque pelo nome ou informe o código/domínio da academia.
          </CardDescription>
        </CardHeader>
        <CardContent className="space-y-4">
          <Tabs defaultValue="name" className="w-full">
            <TabsList className="grid w-full grid-cols-2">
              <TabsTrigger value="name">Por nome</TabsTrigger>
              <TabsTrigger value="domain">Código / domínio</TabsTrigger>
            </TabsList>

            <TabsContent value="name" className="mt-4 space-y-3">
              <div className="relative">
                <Search className="absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
                <Input
                  value={nameSearch}
                  onChange={(e) => {
                    setNameSearch(e.target.value);
                    setSelectedFromName(null);
                    setPending(null);
                    setError(null);
                  }}
                  placeholder="Nome da academia..."
                  className="pl-9"
                  autoCapitalize="words"
                />
              </div>

              {nameSearch.length > 0 && nameSearch.length < 3 && (
                <p className="text-xs text-muted-foreground">
                  Digite pelo menos 3 letras para buscar.
                </p>
              )}

              {nameSearch.length >= 3 && nameResults === undefined && (
                <div className="flex items-center justify-center gap-2 py-4 text-muted-foreground">
                  <Loader2 className="h-4 w-4 animate-spin" />
                  Buscando...
                </div>
              )}

              {nameSearch.length >= 3 && nameResults?.length === 0 && (
                <p className="text-sm text-red-400">Nenhuma academia encontrada com esse nome.</p>
              )}

              {nameResults && nameResults.length > 0 && (
                <div className="max-h-48 space-y-1 overflow-y-auto rounded-lg border border-white/10 bg-black/20 p-1">
                  {nameResults.map((unidade) => (
                    <button
                      key={unidade._id}
                      type="button"
                      onClick={() => handleSelectFromName(unidade)}
                      className={`flex w-full items-center gap-3 rounded-lg p-3 text-left transition-colors ${
                        selectedFromName?._id === unidade._id
                          ? "bg-orange-500/20 ring-1 ring-orange-500/40"
                          : "hover:bg-white/5"
                      }`}
                    >
                      <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg bg-orange-500/20">
                        <Building2 className="h-5 w-5 text-orange-500" />
                      </div>
                      <div className="min-w-0">
                        <p className="truncate font-semibold text-white">{unidade.name}</p>
                        <p className="truncate text-xs text-white/50">
                          {unidade.customDomain || `${unidade.subdomain}.fightflowtm.com.br`}
                        </p>
                      </div>
                    </button>
                  ))}
                </div>
              )}
            </TabsContent>

            <TabsContent value="domain" className="mt-4 space-y-3">
              <div className="flex gap-2">
                <div className="relative flex-1">
                  <Globe className="absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
                  <Input
                    value={domainInput}
                    onChange={(e) => {
                      setDomainInput(e.target.value);
                      setPending(null);
                      setSelectedFromName(null);
                      setError(null);
                    }}
                    onKeyDown={(e) => e.key === "Enter" && handleDomainSearch()}
                    placeholder="meuct ou academia.com.br"
                    className="pl-9"
                    autoCapitalize="none"
                    autoCorrect="off"
                  />
                </div>
                <Button type="button" onClick={handleDomainSearch} variant="secondary">
                  <Search className="h-4 w-4" />
                </Button>
              </div>

              {isSearching && (
                <div className="flex items-center justify-center gap-2 py-4 text-muted-foreground">
                  <Loader2 className="h-5 w-5 animate-spin" />
                  Buscando academia...
                </div>
              )}

              {notFound && (
                <p className="text-sm text-red-400">
                  Academia não encontrada. Verifique o código ou domínio informado.
                </p>
              )}
            </TabsContent>
          </Tabs>

          {error && <p className="text-sm text-red-400">{error}</p>}

          {canConfirm && ctPreview && pending && (
            <div className="space-y-4 rounded-lg border border-white/10 bg-black/30 p-4">
              <div className="flex items-center gap-3">
                {ctPreview.logoUrl || ctPreview.logo ? (
                  <img
                    src={ctPreview.logoUrl || ctPreview.logo || ""}
                    alt=""
                    className="h-12 w-12 rounded-lg object-contain"
                  />
                ) : (
                  <div className="flex h-12 w-12 items-center justify-center rounded-lg bg-orange-500/20">
                    <Building2 className="h-6 w-6 text-orange-500" />
                  </div>
                )}
                <div>
                  <p className="font-semibold text-white">{ctPreview.name}</p>
                  <p className="text-xs text-white/50">
                    {pending.isCustom
                      ? pending.subdomain
                      : `${pending.subdomain}.fightflowtm.com.br`}
                  </p>
                </div>
              </div>
              <Button className="w-full" onClick={() => void handleConfirm()} disabled={isSaving}>
                {isSaving ? (
                  <>
                    <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                    Aguarde...
                  </>
                ) : (
                  confirmLabel
                )}
              </Button>
            </div>
          )}
        </CardContent>
      </Card>
    </div>
  );
}
