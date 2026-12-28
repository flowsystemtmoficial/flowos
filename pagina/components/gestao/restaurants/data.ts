"use client";

// Restaurantes GrillFlow vistos pelo admin: os clientes do ChefGrowth (`grill:admin*`).
import { useQuery } from "@tanstack/react-query";
import { query } from "@/lib/imob-app/api";

export type Restaurant = {
  slug: string; nome: string; appName?: string | null; criadoEm?: string | null; plano?: string | null; mensalidade?: number;
  suspenso?: boolean; pagamento?: string; acessoAte?: string | null; vendas30d?: number; receita30d?: number; ticketMedio?: number;
  ultimaVenda?: string | null; pdvVistoEm?: string | null; itensCardapioAtivos?: number; clientesAtivos?: number;
  whatsapp?: string | null; city?: string | null; serie30d?: number[]; vendasAnteriores30d?: number; receitaAnterior30d?: number;
};

export type RestaurantDetail = Restaurant & {
  status: string; logoUrl: string; loginVideoUrl: string; primaryColor: string; secondaryColor: string; whatsapp: string; city: string;
  loginEmail: string | null; planEnum: string; tablePrice: number;
  billing: { monthlyFee: number | null; setupFee: number | null; billingDay: number | null; notes: string; paymentOverride: string | null };
  planOptions: { key: string; value: string; price: number }[];
};

export const SITUATION: Record<string, { label: string; color: string }> = {
  em_dia: { label: "Em dia", color: "#10B981" },
  atrasado: { label: "Atrasado", color: "#EF4444" },
  teste: { label: "Em teste", color: "#A78BFA" },
  expirado: { label: "Teste vencido", color: "#94A3B8" },
};

export const PLAN_NAMES: Record<string, string> = { basic: "Básico", premium: "Premium" };

export const day = (v?: string | null) => (v ? new Date(v).toLocaleDateString("pt-BR") : "—");

export const useRestaurants = () =>
  useQuery({
    queryKey: ["grill:restaurants"],
    queryFn: async () => (await query<{ restaurantes?: Restaurant[] }>("grill:adminListRestaurants"))?.restaurantes ?? [],
    refetchInterval: 30_000,
  });

export const useRestaurant = (slug: string) =>
  useQuery({ queryKey: ["grill:restaurant", slug], queryFn: () => query<RestaurantDetail>("grill:adminGetRestaurant", { slug }) });
