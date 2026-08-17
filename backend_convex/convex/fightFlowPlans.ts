/**
 * fightFlowPlans.ts
 * ─────────────────────────────────────────────────────────────────────────────
 * Módulo de Gestão de Planos de Assinatura do FightFlow.
 * Gerenciado internamente pelo painel FlowSystem (CEO).
 *
 * ⚡ Otimização de leituras (Convex Free Tier):
 *   - Todas as queries usam índices — sem full scan (.collect() em tabela grande)
 *   - Nenhuma sub-query ou join
 *   - Projeção explícita dos campos necessários (evita trazer dados desnecessários)
 * ─────────────────────────────────────────────────────────────────────────────
 */

import { v } from "convex/values";
import { query, mutation } from "./_generated/server";

// ─────────────────────────────────────────────────────────────────────────────
// QUERY: getPlans
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Retorna todos os planos cadastrados, ordenados do mais recente para o mais antigo.
 *
 * Leitura otimizada:
 *  - Usa o índice "by_dataCriacao" → custo = N leituras (N = nº de planos)
 *  - Volume esperado: < 20 planos — custo mínimo e previsível
 *  - Sem joins, sem sub-queries
 */
export const getPlans = query({
  args: {},
  handler: async (ctx) => {
    const plans = await ctx.db
      .query("fightFlowPlans")
      .withIndex("by_dataCriacao")
      .order("desc")
      .collect();

    // Projeção explícita — retorna apenas o que o frontend precisa
    return plans.map((p) => ({
      _id: p._id,
      nome: p.nome,
      precoMensal: p.precoMensal,
      maxAlunos: p.maxAlunos,
      isAtivo: p.isAtivo,
      dataCriacao: p.dataCriacao,
    }));
  },
});

// ─────────────────────────────────────────────────────────────────────────────
// MUTATION: createPlan
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Cadastra um novo plano de assinatura.
 * O plano é criado como ativo por padrão (isAtivo: true).
 */
export const createPlan = mutation({
  args: {
    nome: v.string(),
    precoMensal: v.number(),
    maxAlunos: v.number(),
  },
  handler: async (ctx, args) => {
    // Validações de negócio
    const nomeTrimmed = args.nome.trim();
    if (nomeTrimmed.length < 2) {
      throw new Error("O nome do plano deve ter pelo menos 2 caracteres.");
    }
    if (args.precoMensal < 0) {
      throw new Error("O preço mensal não pode ser negativo.");
    }
    if (args.maxAlunos < 1) {
      throw new Error("O limite de alunos deve ser de pelo menos 1.");
    }

    const planId = await ctx.db.insert("fightFlowPlans", {
      nome: nomeTrimmed,
      precoMensal: args.precoMensal,
      maxAlunos: args.maxAlunos,
      isAtivo: true,
      dataCriacao: Date.now(),
    });

    return { success: true, planId };
  },
});

// ─────────────────────────────────────────────────────────────────────────────
// MUTATION: updatePlan
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Atualiza os dados de um plano existente.
 * Apenas os campos fornecidos são alterados (patch parcial).
 */
export const updatePlan = mutation({
  args: {
    planId: v.id("fightFlowPlans"),
    nome: v.optional(v.string()),
    precoMensal: v.optional(v.number()),
    maxAlunos: v.optional(v.number()),
  },
  handler: async (ctx, args) => {
    const existing = await ctx.db.get(args.planId);
    if (!existing) {
      throw new Error("Plano não encontrado.");
    }

    const patch: Partial<{
      nome: string;
      precoMensal: number;
      maxAlunos: number;
    }> = {};

    if (args.nome !== undefined) {
      const nomeTrimmed = args.nome.trim();
      if (nomeTrimmed.length < 2) {
        throw new Error("O nome do plano deve ter pelo menos 2 caracteres.");
      }
      patch.nome = nomeTrimmed;
    }
    if (args.precoMensal !== undefined) {
      if (args.precoMensal < 0) {
        throw new Error("O preço mensal não pode ser negativo.");
      }
      patch.precoMensal = args.precoMensal;
    }
    if (args.maxAlunos !== undefined) {
      if (args.maxAlunos < 1) {
        throw new Error("O limite de alunos deve ser de pelo menos 1.");
      }
      patch.maxAlunos = args.maxAlunos;
    }

    if (Object.keys(patch).length === 0) {
      return { success: true, message: "Nenhum campo para atualizar." };
    }

    await ctx.db.patch(args.planId, patch);
    return { success: true };
  },
});

// ─────────────────────────────────────────────────────────────────────────────
// MUTATION: togglePlanStatus
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Alterna o status de ativo/inativo de um plano com um único patch.
 * Opera diretamente pelo ID — sem leitura prévia desnecessária quando
 * o novo valor já é passado explicitamente pelo cliente.
 *
 * Usado pelo Switch nativo do Flutter para ligar/desligar a oferta
 * de um plano com um toque.
 */
export const togglePlanStatus = mutation({
  args: {
    planId: v.id("fightFlowPlans"),
    isAtivo: v.boolean(),
  },
  handler: async (ctx, args) => {
    const existing = await ctx.db.get(args.planId);
    if (!existing) {
      throw new Error("Plano não encontrado.");
    }

    await ctx.db.patch(args.planId, { isAtivo: args.isAtivo });
    return { success: true, isAtivo: args.isAtivo };
  },
});
