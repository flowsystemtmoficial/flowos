import { PIX_ADMIN_EXPIRATION_DAYS, PIX_EXPIRATION_MINUTES } from "@/lib/pixConstants";

export const INTER_RECURRING_HINT =
  "No Inter (e em outros bancos), desative pagamento recorrente ou agendamento na tela de revisão — use Pix imediato / pagar agora.";

export const PIX_BANK_REJECTION_HINT =
  'Se o banco exibir PIXPP02 ou "conta destino não pode receber", o QR foi gerado corretamente — ' +
  "o problema está na chave Pix configurada no plano ou na forma de pagamento no app do banco.";

export function getPixExpirationHint(longLived?: boolean): string {
  if (longLived) {
    return `Este QR Code vale por até ${PIX_ADMIN_EXPIRATION_DAYS} dias, mas o pagamento deve ser feito na hora no app do banco.`;
  }
  return `Pague em até ${PIX_EXPIRATION_MINUTES} minutos após gerar o QR Code.`;
}

export const PIX_HOW_TO_PAY_STEPS = [
  "Pague na hora — não agende nem marque como pagamento recorrente no app do banco.",
  "Use Pix imediato (QR Code ou copia e cola), não transferência agendada.",
  "Se expirar ou falhar, gere um novo QR Code aqui e tente de novo.",
] as const;

export const PIX_ADMIN_TROUBLESHOOT_CHECKLIST = [
  "Configure o Pix copia e cola em cada plano (Planos → editar plano).",
  "Confira se a chave Pix e o valor do plano batem com a mensalidade cobrada.",
  "Teste pagamento imediato de R$ 1 — sem recorrente/agendado no banco pagador.",
  "Se só um banco falhar (ex.: Inter), teste outro banco com o mesmo QR.",
  "Se todos os bancos falharem, verifique a chave Pix com o banco emissor.",
] as const;
