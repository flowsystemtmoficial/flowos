"use client";

// ChefGrowth › Região: entra no começo dos prompts de IA da Gestão.
// O app Flutter tem o bloco dele em alinhamento/data/regiao.dart.
import { useQuery } from "@tanstack/react-query";
import { query } from "@/lib/imob-app/api";

export type Cidade = { nome: string; horas: number };
export type Regiao = { cidade?: string; estado?: string; horasDeslocamento?: number; observacoes?: string; cidades?: Cidade[] };

/** Vazio enquanto nada foi preenchido. */
export function regionBlock(r: Regiao) {
  const lugar = [r.cidade, r.estado].filter(Boolean).join(", ");
  const horas = Number(r.horasDeslocamento) || 0;
  const obs = r.observacoes ?? "";
  const cidades = (r.cidades ?? [])
    .filter((c) => !horas || c.horas <= horas)
    .map((c) => `${c.nome} (${String(c.horas).replace(".", ",")} h)`);
  if (!lugar && !horas && !obs && !cidades.length) return "";
  return [
    '=== MINHA REGIÃO (vale acima de qualquer região ou "Brasil" citado abaixo) ===',
    lugar && `Estou em: ${lugar}.`,
    horas > 0 && `Atendo presencialmente a até ${String(horas).replace(".", ",")} h de distância.`,
    cidades.length > 0 && `Cidades no meu alcance: ${cidades.join(", ")}.`,
    obs,
    "Recorte a pesquisa nesta região (minha cidade e o alcance presencial): nichos, dores, personas, concorrentes, preços e quantidades são daqui.",
    'Dado nacional ou estadual é só referência: estime a parte da região, marque como "estimativa" e diga o cálculo.',
    "Não invente concorrente nem número local; se não achar, avise. Mantenha o formato de resposta pedido.",
  ].filter(Boolean).join("\n") + "\n\n";
}

export const useRegion = () => useQuery({ queryKey: ["regiao"], queryFn: () => query<Regiao>("alinhamento:getRegiao") });

/** "" sem região preenchida ou se ela não carregar. */
export function useRegionBlock() {
  const { data } = useRegion();
  return data ? regionBlock(data) : "";
}
