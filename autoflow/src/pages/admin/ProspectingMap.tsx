import React, { useState, useMemo, useEffect } from "react";
import { useQuery, useMutation } from "convex/react";
import { api } from "@convex/_generated/api";
import { useAdminAuth } from "@/hooks/use-admin-auth";
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Button } from "@/components/ui/button";
import { Badge } from "@/components/ui/badge";
import { useToast } from "@/hooks/use-toast";
import { cn } from "@/lib/utils";
import { 
  Search, MapPin, CheckCircle2, Clock, 
  Target, TrendingUp, Filter
} from "lucide-react";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";

const CEARA_CITIES = [
  "Abaiara", "Acarape", "Acaraú", "Acopiara", "Aiuaba", "Alcântaras", "Altaneira", "Alto Santo",
  "Amontada", "Antonina do Norte", "Apuiarés", "Aquiraz", "Aracati", "Aracoiaba", "Ararendá", "Araripe",
  "Aratuba", "Arneiroz", "Assaré", "Aurora", "Baixio", "Banabuiú", "Barbalha", "Barreira",
  "Barro", "Barroquinha", "Baturité", "Beberibe", "Bela Cruz", "Boa Viagem", "Brejo Santo", "Camocim",
  "Campos Sales", "Canindé", "Capistrano", "Caridade", "Cariré", "Caririaçu", "Cariús", "Carnaubal",
  "Cascavel", "Catarina", "Catunda", "Caucaia", "Cedro", "Chaval", "Choró", "Chorozinho",
  "Coreaú", "Crateús", "Crato", "Croatá", "Cruz", "Deputado Irapuan Pinheiro", "Ereré", "Eusébio",
  "Farias Brito", "Forquilha", "Fortaleza", "Fortim", "Frecheirinha", "General Sampaio", "Graça", "Granja",
  "Granjeiro", "Groaíras", "Guaiúba", "Guaraciaba do Norte", "Guaramiranga", "Hidrolândia", "Horizonte", "Ibaretama",
  "Ibiapina", "Ibicuitinga", "Icapuí", "Icó", "Iguatu", "Independência", "Ipaporanga", "Ipaumirim",
  "Ipu", "Ipueiras", "Iracema", "Irauçuba", "Itaiçaba", "Itaitinga", "Itapajé", "Itapipoca",
  "Itapiúna", "Itarema", "Itatira", "Jaguaretama", "Jaguaribara", "Jaguaribe", "Jaguaruana", "Jardim",
  "Jati", "Jijoca de Jericoacoara", "Juazeiro do Norte", "Jucás", "Lavras da Mangabeira", "Limoeiro do Norte", "Madalena", "Maracanaú",
  "Maranguape", "Marco", "Martinópole", "Massapê", "Mauriti", "Meruoca", "Milagres", "Milhã",
  "Miraíma", "Missão Velha", "Mombaça", "Monsenhor Tabosa", "Morada Nova", "Moraújo", "Morrinhos", "Mucambo",
  "Mulungu", "Nova Olinda", "Nova Russas", "Novo Oriente", "Ocara", "Orós", "Pacajus", "Pacatuba",
  "Pacoti", "Pacujá", "Palhano", "Palmácia", "Paracuru", "Paraipaba", "Parambu", "Paramoti",
  "Pedra Branca", "Penaforte", "Pentecoste", "Pereiro", "Pindoretama", "Piquet Carneiro", "Pires Ferreira", "Poranga",
  "Porteiras", "Potengi", "Potiretama", "Quiterianópolis", "Quixadá", "Quixelô", "Quixeramobim", "Quixeré",
  "Redenção", "Reriutaba", "Russas", "Saboeiro", "Salitre", "Santa Quitéria", "Santana do Acaraú", "Santana do Cariri",
  "São Benedito", "São Gonçalo do Amarante", "São João do Jaguaribe", "São Luís do Curu", "Senador Pompeu", "Senador Sá", "Sobral", "Solonópole",
  "Tabuleiro do Norte", "Tamboril", "Tarrafas", "Tauá", "Tejuçuoca", "Tianguá", "Trairi", "Tururu",
  "Ubajara", "Umari", "Umirim", "Uruburetama", "Uruoca", "Varjota", "Várzea Alegre", "Viçosa do Ceará"
];

export default function ProspectingMap() {
  const { toast } = useToast();
  // Token de sessão admin vindo do login (nunca uma senha fixa no código).
  const { adminPassword: adminSessionToken } = useAdminAuth();
  const adminPassword = adminSessionToken ?? "";

  // State
  const [searchTerm, setSearchTerm] = useState("");
  const [statusFilter, setStatusFilter] = useState<string>("all");

  // Queries
  const cities = useQuery(api.crm.listCities, adminSessionToken ? { adminPassword } : "skip");
  
  // Mutations
  const seedCities = useMutation(api.crm.seedCities);
  const updateStatus = useMutation(api.crm.updateCityStatus);

  // Auto-seed if empty
  useEffect(() => {
    if (adminSessionToken && cities && cities.length === 0) {
      seedCities({ adminPassword, cities: CEARA_CITIES });
    }
  }, [cities]);

  // Handlers
  const handleToggleStatus = async (cityId: any, currentStatus: string) => {
    let nextStatus: "pending" | "in_progress" | "completed" = "pending";
    if (currentStatus === "pending") nextStatus = "in_progress";
    else if (currentStatus === "in_progress") nextStatus = "completed";
    else nextStatus = "pending";

    try {
      await updateStatus({ adminPassword, id: cityId, status: nextStatus });
    } catch (error: any) {
      toast({ variant: "destructive", title: "Erro", description: error.message });
    }
  };

  // Filtered Cities
  const filteredCities = useMemo(() => {
    if (!cities) return [];
    return cities.filter((city) => {
      const matchesSearch = city.name.toLowerCase().includes(searchTerm.toLowerCase());
      const matchesStatus = statusFilter === "all" || city.status === statusFilter;
      return matchesSearch && matchesStatus;
    });
  }, [cities, searchTerm, statusFilter]);

  // Metrics
  const stats = useMemo(() => {
    if (!cities) return { total: 0, pending: 0, inProgress: 0, completed: 0, percent: 0 };
    const total = cities.length;
    const pending = cities.filter(c => c.status === "pending").length;
    const inProgress = cities.filter(c => c.status === "in_progress").length;
    const completed = cities.filter(c => c.status === "completed").length;
    const percent = total > 0 ? ((completed + inProgress * 0.5) / total) * 100 : 0;
    return { total, pending, inProgress, completed, percent };
  }, [cities]);

  return (
    <div className="p-6 space-y-8 animate-in fade-in duration-500">
      <div className="max-w-7xl mx-auto space-y-8">
        <div className="flex justify-between items-center">
          <div>
            <h1 className="text-3xl font-bold tracking-tight">Mapa de Prospecção</h1>
            <p className="text-muted-foreground">Acompanhe a cobertura de mercado por município.</p>
          </div>
          <div className="flex items-center gap-4">
            <div className="text-right hidden md:block">
              <p className="text-sm text-muted-foreground">Cobertura Total</p>
              <p className="text-2xl font-bold text-blue-500">{stats.percent.toFixed(1)}%</p>
            </div>
            <div className="w-32 h-2 bg-muted rounded-full overflow-hidden hidden md:block">
              <div 
                className="h-full bg-blue-500 transition-all duration-1000" 
                style={{ width: `${stats.percent}%` }}
              />
            </div>
          </div>
        </div>

        {/* Stats Cards */}
        <div className="grid grid-cols-1 md:grid-cols-4 gap-4">
          <Card className="backdrop-blur-sm">
            <CardContent className="p-6 flex items-center gap-4">
              <div className="p-3 rounded-xl bg-blue-600/10 text-blue-500">
                <MapPin className="h-6 w-6" />
              </div>
              <div>
                <p className="text-sm text-muted-foreground">Municípios</p>
                <p className="text-2xl font-bold">{stats.total}</p>
              </div>
            </CardContent>
          </Card>
          <Card className="backdrop-blur-sm">
            <CardContent className="p-6 flex items-center gap-4">
              <div className="p-3 rounded-xl bg-yellow-600/10 text-yellow-500">
                <Clock className="h-6 w-6" />
              </div>
              <div>
                <p className="text-sm text-muted-foreground">Em Aberto</p>
                <p className="text-2xl font-bold">{stats.pending}</p>
              </div>
            </CardContent>
          </Card>
          <Card className="backdrop-blur-sm">
            <CardContent className="p-6 flex items-center gap-4">
              <div className="p-3 rounded-xl bg-blue-600/10 text-blue-400">
                <TrendingUp className="h-6 w-6" />
              </div>
              <div>
                <p className="text-sm text-muted-foreground">Iniciados</p>
                <p className="text-2xl font-bold">{stats.inProgress}</p>
              </div>
            </CardContent>
          </Card>
          <Card className="backdrop-blur-sm">
            <CardContent className="p-6 flex items-center gap-4">
              <div className="p-3 rounded-xl bg-emerald-600/10 text-emerald-500">
                <CheckCircle2 className="h-6 w-6" />
              </div>
              <div>
                <p className="text-sm text-muted-foreground">Concluídos</p>
                <p className="text-2xl font-bold">{stats.completed}</p>
              </div>
            </CardContent>
          </Card>
        </div>

        {/* Toolbar */}
        <Card className="backdrop-blur-sm">
          <CardContent className="p-4 flex flex-col md:flex-row gap-4 items-center justify-between">
            <div className="relative w-full md:w-96">
              <Search className="absolute left-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
              <Input 
                placeholder="Buscar município..." 
                className="pl-10 bg-background border-border"
                value={searchTerm}
                onChange={(e) => setSearchTerm(e.target.value)}
              />
            </div>
            <div className="flex items-center gap-2 w-full md:w-auto">
              <Filter className="h-4 w-4 text-muted-foreground" />
              <Select value={statusFilter} onValueChange={setStatusFilter}>
                <SelectTrigger className="w-full md:w-[200px] bg-background border-border">
                  <SelectValue placeholder="Filtrar por Status" />
                </SelectTrigger>
                <SelectContent className="bg-card border-border">
                  <SelectItem value="all">Todos os Municípios</SelectItem>
                  <SelectItem value="pending">Não Iniciados</SelectItem>
                  <SelectItem value="in_progress">Em Prospecção</SelectItem>
                  <SelectItem value="completed">Concluídos</SelectItem>
                </SelectContent>
              </Select>
            </div>
          </CardContent>
        </Card>

        {/* Cities Grid */}
        <div className="grid grid-cols-2 sm:grid-cols-3 md:grid-cols-4 lg:grid-cols-6 gap-3">
          {filteredCities.map((city) => (
            <button
              key={city._id}
              onClick={() => handleToggleStatus(city._id, city.status)}
              className={cn(
                "group relative p-3 rounded-xl border transition-all duration-200 text-left",
                city.status === "completed" 
                  ? "bg-emerald-500/10 border-emerald-500/30 hover:border-emerald-500/50" 
                  : city.status === "in_progress"
                  ? "bg-blue-600/10 border-blue-600/30 hover:border-blue-600/50"
                  : "bg-muted/20 border-border hover:border-muted-foreground/30"
              )}
            >
              <div className="flex flex-col gap-1">
                <span className={cn(
                  "text-sm font-medium transition-colors",
                  city.status === "completed" ? "text-emerald-500 line-through opacity-70" : "text-card-foreground"
                )}>
                  {city.name}
                </span>
                <div className="flex items-center justify-between">
                  <span className="text-[10px] text-muted-foreground uppercase font-bold tracking-wider">
                    {city.status === "completed" ? "OK" : city.status === "in_progress" ? "Prosp." : "Pendente"}
                  </span>
                  {city.status === "completed" && <CheckCircle2 className="h-3 w-3 text-emerald-500" />}
                  {city.status === "in_progress" && <Clock className="h-3 w-3 text-blue-400 animate-pulse" />}
                </div>
              </div>
            </button>
          ))}
        </div>

        {filteredCities.length === 0 && (
          <div className="py-20 text-center text-slate-500 italic">
            Nenhum município encontrado para os filtros selecionados.
          </div>
        )}
      </div>
    </div>
  );
}
