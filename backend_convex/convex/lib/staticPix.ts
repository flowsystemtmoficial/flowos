import { v } from "convex/values";
import { buildPixCopiaECola, parsePixEmvAmount, pixEmvAmountMatchesPlan } from "./pixEmv";

export type StaticPixFields = {
  pixCopiaECola?: string;
  pixKey?: string;
  pixRecipientName?: string;
  pixRecipientCpf?: string;
  pixBank?: string;
  pixIdentifier?: string;
  pixCity?: string;
};

/** @deprecated Use StaticPixFields */
export type StaticPixPlanFields = StaticPixFields & {
  amount?: number;
  type?: "monthly" | "daily";
};

export type StaticPixResult = {
  pixQrCode?: string;
  pixKey?: string;
  pixRecipientName?: string;
  pixRecipientCpf?: string;
  pixBank?: string;
  pixIdentifier?: string;
  pixError?: string;
  hasStaticPix: boolean;
  isDynamicPix?: boolean;
};

const STATIC_PIX_NOT_CONFIGURED = "Configure o Pix em Financeiro → Banco.";

const STATIC_PIX_EMV_PLAN_MISMATCH =
  "O valor do Pix não corresponde ao plano. Ajuste em Financeiro → Banco.";

const STATIC_PIX_AMOUNT_MISMATCH =
  "O valor da cobrança difere do Pix configurado. Ajuste o desconto ou o Pix do plano em Financeiro → Banco.";

function trimPixField(value?: string): string | undefined {
  const t = value?.trim();
  return t ? t : undefined;
}

export function trimStaticPixFields(fields: StaticPixFields): StaticPixFields {
  return {
    pixCopiaECola: trimPixField(fields.pixCopiaECola),
    pixKey: trimPixField(fields.pixKey),
    pixRecipientName: trimPixField(fields.pixRecipientName),
    pixRecipientCpf: trimPixField(fields.pixRecipientCpf),
    pixBank: trimPixField(fields.pixBank),
    pixIdentifier: trimPixField(fields.pixIdentifier),
    pixCity: trimPixField(fields.pixCity),
  };
}

export function pickStaticPixFromCt(ct: StaticPixFields | null | undefined): StaticPixFields {
  if (!ct) return {};
  return trimStaticPixFields(ct);
}

export function hasDynamicPixConfig(ct: StaticPixFields | null | undefined): boolean {
  return Boolean(trimPixField(ct?.pixKey));
}

export function hasAnyPixConfig(
  plan: StaticPixFields | null | undefined,
  ct: StaticPixFields | null | undefined,
): boolean {
  const trimmedCt = trimStaticPixFields(ct ?? {});
  const trimmedPlan = trimStaticPixFields(plan ?? {});
  return (
    hasDynamicPixConfig(trimmedCt) || Boolean(trimmedPlan.pixCopiaECola ?? trimmedCt.pixCopiaECola)
  );
}

function mergePixMetadata(
  plan: StaticPixFields | null | undefined,
  ct: StaticPixFields | null | undefined,
): StaticPixFields {
  const trimmedCt = trimStaticPixFields(ct ?? {});
  const trimmedPlan = trimStaticPixFields(plan ?? {});
  return {
    pixCopiaECola: trimmedPlan.pixCopiaECola ?? trimmedCt.pixCopiaECola,
    pixKey: trimmedPlan.pixKey ?? trimmedCt.pixKey,
    pixRecipientName: trimmedPlan.pixRecipientName ?? trimmedCt.pixRecipientName,
    pixRecipientCpf: trimmedPlan.pixRecipientCpf ?? trimmedCt.pixRecipientCpf,
    pixBank: trimmedPlan.pixBank ?? trimmedCt.pixBank,
    pixIdentifier: trimmedPlan.pixIdentifier ?? trimmedCt.pixIdentifier,
    pixCity: trimmedPlan.pixCity ?? trimmedCt.pixCity,
  };
}

function tryBuildDynamicPix(ct: StaticPixFields, expectedAmount: number): string | undefined {
  const pixKey = trimPixField(ct.pixKey);
  if (!pixKey || expectedAmount <= 0) return undefined;

  try {
    return buildPixCopiaECola({
      key: pixKey,
      merchantName: trimPixField(ct.pixRecipientName) ?? "RECEBEDOR",
      merchantCity: trimPixField(ct.pixCity),
      amount: expectedAmount,
      txid: trimPixField(ct.pixIdentifier),
    });
  } catch {
    return undefined;
  }
}

export function resolveStaticPix(
  plan: StaticPixPlanFields | null | undefined,
  ct: StaticPixFields | null | undefined,
  expectedAmount: number,
  options?: { notConfiguredMessage?: string },
): StaticPixResult {
  const trimmedCt = trimStaticPixFields(ct ?? {});
  const merged = mergePixMetadata(plan, ct);
  const dynamicCopia = tryBuildDynamicPix(trimmedCt, expectedAmount);
  const isDynamicPix = Boolean(dynamicCopia);
  const legacyCopia = trimPixField(merged.pixCopiaECola);
  const pixCopiaECola = dynamicCopia ?? legacyCopia;
  const hasStaticPix = Boolean(pixCopiaECola);
  let pixError: string | undefined;

  if (hasStaticPix) {
    if (!isDynamicPix) {
      const planCopia = trimPixField(plan?.pixCopiaECola);
      if (planCopia && plan?.amount !== undefined) {
        const emvAmount = parsePixEmvAmount(planCopia);
        if (emvAmount !== null && !pixEmvAmountMatchesPlan(emvAmount, plan.amount)) {
          pixError = STATIC_PIX_EMV_PLAN_MISMATCH;
        }
      }
      if (!pixError && Math.abs(expectedAmount - (plan?.amount ?? expectedAmount)) >= 0.01) {
        pixError = STATIC_PIX_AMOUNT_MISMATCH;
      }
    }
  } else if (plan && plan.type !== "daily") {
    pixError = options?.notConfiguredMessage ?? STATIC_PIX_NOT_CONFIGURED;
  } else if (!plan) {
    pixError = "Plano não encontrado para gerar Pix estático.";
  }

  return {
    pixQrCode: hasStaticPix ? pixCopiaECola : undefined,
    pixKey: hasStaticPix ? merged.pixKey : undefined,
    pixRecipientName: hasStaticPix ? merged.pixRecipientName : undefined,
    pixRecipientCpf: hasStaticPix ? merged.pixRecipientCpf : undefined,
    pixBank: hasStaticPix ? merged.pixBank : undefined,
    pixIdentifier: hasStaticPix ? merged.pixIdentifier : undefined,
    pixError,
    hasStaticPix,
    isDynamicPix: isDynamicPix || undefined,
  };
}

/** @deprecated Use resolveStaticPix */
export function buildStaticPixFromPlan(
  plan: StaticPixPlanFields | null | undefined,
  expectedAmount: number,
  options?: { notConfiguredMessage?: string },
): StaticPixResult {
  return resolveStaticPix(plan, null, expectedAmount, options);
}

export const staticPixFieldsValidator = {
  pixCopiaECola: v.optional(v.string()),
  pixKey: v.optional(v.string()),
  pixRecipientName: v.optional(v.string()),
  pixRecipientCpf: v.optional(v.string()),
  pixBank: v.optional(v.string()),
  pixIdentifier: v.optional(v.string()),
  pixCity: v.optional(v.string()),
};

export const staticPixResultValidator = {
  pixQrCode: v.optional(v.string()),
  pixKey: v.optional(v.string()),
  pixRecipientName: v.optional(v.string()),
  pixRecipientCpf: v.optional(v.string()),
  pixBank: v.optional(v.string()),
  pixIdentifier: v.optional(v.string()),
  pixError: v.optional(v.string()),
  hasStaticPix: v.boolean(),
  isDynamicPix: v.optional(v.boolean()),
};
