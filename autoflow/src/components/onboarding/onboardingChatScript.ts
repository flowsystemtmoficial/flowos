import type { Id } from "@convex/_generated/dataModel";
import type { OnboardingStepId } from "./onboardingConstants";
import type { QuickReply } from "@/components/chat/ChatQuickReplies";

export type ChatInputMode = "chips" | "text" | "none";

export type OnboardingChatStepConfig = {
  id: OnboardingStepId;
  introMessages: string[];
  inputMode: ChatInputMode;
  chipOptions?: QuickReply[];
};

export const ONBOARDING_CHAT_STEPS: OnboardingChatStepConfig[] = [
  {
    id: "welcome",
    introMessages: [
      "Olá! Sou o assistente do AutoFlow.",
      "Em poucas mensagens vamos deixar sua operação pronta: cadastro de veículos, custos e acompanhamento de lucro.",
      "Leva cerca de 2 minutos. Pronto para começar?",
    ],
    inputMode: "chips",
    chipOptions: [{ id: "start", label: "Vamos lá!" }],
  },
  {
    id: "first_vehicle",
    introMessages: [
      "Ótimo! Agora vamos cadastrar seu primeiro veículo.",
      "Vou fazer algumas perguntas rápidas — você responde por aqui mesmo.",
    ],
    inputMode: "none",
  },
];

export function getStepConfig(stepId: OnboardingStepId): OnboardingChatStepConfig {
  const found = ONBOARDING_CHAT_STEPS.find((s) => s.id === stepId);
  if (!found) throw new Error(`Passo desconhecido: ${stepId}`);
  return found;
}

export type VehicleDraft = {
  vehicleType?: "moto" | "carro";
  name?: string;
  plateOrChassis?: string;
  sourceType?: "fornecedor" | "leilao";
  sourceName?: string;
  fipeValue?: number;
  salePrice?: number;
  fipeBrandCode?: string;
  fipeModelCode?: string;
  fipeYearCode?: string;
  fipeBrandName?: string;
  fipeModelName?: string;
  fipeYearLabel?: string;
  photoStorageId?: Id<"_storage">;
  photoUploadedByUser?: boolean;
};

export type VehicleQuestionField =
  | keyof VehicleDraft
  | "confirm"
  | "fipeBrand"
  | "fipeModel"
  | "fipeYear";

export type VehicleOnboardingQuestion = {
  id: string;
  field: VehicleQuestionField;
  message: string;
  inputMode: "chips" | "text" | "photo";
  chipOptions?: QuickReply[];
  optional?: boolean;
  placeholder?: string;
};

export const VEHICLE_ONBOARDING_QUESTIONS: VehicleOnboardingQuestion[] = [
  {
    id: "vehicleType",
    field: "vehicleType",
    message: "É moto ou carro?",
    inputMode: "chips",
    chipOptions: [
      { id: "moto", label: "Moto" },
      { id: "carro", label: "Carro" },
    ],
  },
  {
    id: "fipeBrand",
    field: "fipeBrand",
    message: "Agora vamos consultar a Tabela FIPE. Qual a marca do veículo?",
    inputMode: "text",
    placeholder: "Ex.: Honda, Fiat, Chevrolet...",
  },
  {
    id: "fipeModel",
    field: "fipeModel",
    message: "Qual o modelo?",
    inputMode: "text",
    placeholder: "Ex.: Civic, CG 160...",
  },
  {
    id: "fipeYear",
    field: "fipeYear",
    message: "Qual o ano?",
    inputMode: "text",
    placeholder: "Ex.: 2020",
  },
  {
    id: "name",
    field: "name",
    message: "Confirme ou edite o nome do veículo no sistema:",
    inputMode: "text",
    placeholder: "Ex.: CG 160 Fan, Civic 2020...",
  },
  {
    id: "plateOrChassis",
    field: "plateOrChassis",
    message: "Qual a placa ou chassi?",
    inputMode: "text",
    placeholder: "ABC1D23 ou número do chassi",
  },
  {
    id: "sourceType",
    field: "sourceType",
    message: "De onde veio esse veículo?",
    inputMode: "chips",
    chipOptions: [
      { id: "leilao", label: "Leilão" },
      { id: "fornecedor", label: "Fornecedor" },
    ],
  },
  {
    id: "sourceName",
    field: "sourceName",
    message: "Qual o nome do leilão ou fornecedor?",
    inputMode: "text",
    placeholder: "Ex.: Leilão Nacional, João Veículos...",
  },
  {
    id: "salePrice",
    field: "salePrice",
    message: "Qual o preço de venda pretendido? (opcional)",
    inputMode: "text",
    optional: true,
    placeholder: "Ex.: 15.000",
    chipOptions: [{ id: "skip", label: "Pular" }],
  },
  {
    id: "photo",
    field: "photoStorageId",
    message: "Quer enviar uma foto do veículo? (opcional)",
    inputMode: "photo",
    optional: true,
    chipOptions: [{ id: "skip", label: "Pular" }],
  },
  {
    id: "confirm",
    field: "confirm",
    message: "",
    inputMode: "chips",
    chipOptions: [
      { id: "confirm", label: "Confirmar cadastro" },
      { id: "restart", label: "Recomeçar" },
    ],
  },
];

const VEHICLE_TYPE_LABELS: Record<"moto" | "carro", string> = {
  moto: "Moto",
  carro: "Carro",
};

const SOURCE_TYPE_LABELS: Record<"fornecedor" | "leilao", string> = {
  leilao: "Leilão",
  fornecedor: "Fornecedor",
};

export function formatBrlDisplay(value: number | undefined): string {
  if (value === undefined || !Number.isFinite(value)) return "—";
  return value.toLocaleString("pt-BR", { style: "currency", currency: "BRL" });
}

export function buildFipeAnswerLabel(draft: VehicleDraft): string {
  const parts = [
    draft.fipeBrandName,
    draft.fipeModelName,
    draft.fipeYearLabel,
  ].filter(Boolean);
  const label = parts.join(" · ");
  return draft.fipeValue !== undefined
    ? `${label} · ${formatBrlDisplay(draft.fipeValue)}`
    : label || "FIPE consultada";
}

function formatPhotoSummary(draft: VehicleDraft): string {
  if (!draft.photoStorageId) return "Sem foto";
  if (draft.photoUploadedByUser) return "Enviada";
  return "Referência do catálogo";
}

export function buildVehicleSummary(draft: VehicleDraft): string {
  const fipeLine =
    draft.fipeBrandName && draft.fipeModelName
      ? `FIPE: ${draft.fipeBrandName} ${draft.fipeModelName}${draft.fipeYearLabel ? ` · ${draft.fipeYearLabel}` : ""} · ${formatBrlDisplay(draft.fipeValue)}`
      : `FIPE: ${formatBrlDisplay(draft.fipeValue)}`;

  const lines = [
    `Tipo: ${draft.vehicleType ? VEHICLE_TYPE_LABELS[draft.vehicleType] : "—"}`,
    fipeLine,
    `Nome: ${draft.name ?? "—"}`,
    `Placa/chassi: ${draft.plateOrChassis ?? "—"}`,
    `Origem: ${draft.sourceType ? SOURCE_TYPE_LABELS[draft.sourceType] : "—"} · ${draft.sourceName ?? "—"}`,
    `Preço de venda: ${formatBrlDisplay(draft.salePrice)}`,
    `Foto: ${formatPhotoSummary(draft)}`,
  ];
  return lines.join("\n");
}

export function formatUserSummary(
  stepId: OnboardingStepId,
  data: {
    chipLabel?: string;
    vehicleDraft?: VehicleDraft;
  },
): string {
  switch (stepId) {
    case "welcome":
      return data.chipLabel ?? "Vamos lá!";
    case "first_vehicle":
      return data.chipLabel ?? "Resposta registrada.";
    default:
      return "Ok";
  }
}

export function formatVehicleAnswerLabel(
  field: VehicleQuestionField,
  value: string,
  draft: VehicleDraft,
): string {
  if (field === "vehicleType") {
    return value === "moto" ? "Moto" : value === "carro" ? "Carro" : value;
  }
  if (field === "sourceType") {
    return value === "leilao" ? "Leilão" : value === "fornecedor" ? "Fornecedor" : value;
  }
  if (field === "fipeBrand") {
    return draft.fipeBrandName ?? value;
  }
  if (field === "fipeModel") {
    return draft.fipeModelName ?? value;
  }
  if (field === "fipeYear") {
    return draft.fipeYearLabel ?? value;
  }
  if (field === "salePrice") {
    if (value === "skip" || value === "Pular") return "Pular";
    const num = draft.salePrice;
    return num !== undefined ? formatBrlDisplay(num) : value;
  }
  if (field === "photoStorageId") {
    if (value === "skip" || value === "Pular") return "Pular";
    if (value === "continue") {
      return draft.photoUploadedByUser ? "Foto enviada" : "Continuar com referência";
    }
    return "Foto enviada";
  }
  if (field === "confirm") {
    return value === "confirm" ? "Confirmar cadastro" : "Recomeçar";
  }
  return value;
}
