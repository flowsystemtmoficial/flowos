import { normalizedText } from './fitflow-public.js';

export const autonomousReply = (_channel,message) => {
  const text=normalizedText(message.body);
  if (message.kind==='audio') return 'Ainda não consigo ouvir áudios. Pode escrever sua mensagem? 😊 Continuo por aqui para ajudar com horários, planos, aplicativo e mensalidades.';
  if (message.kind==='attachment') return 'Se esse arquivo é um comprovante, escreva *mensalidade* primeiro e informe seu nome completo. Depois, envie o comprovante novamente para vinculá-lo à cobrança.';
  if (/desconto|negoci|reembolso|cancelar plano|contesta/.test(text)) return 'Posso consultar as mensalidades cadastradas e ajudar a pagar pelo Pix. Alterações de valores, cancelamentos e reembolsos precisam ser feitos pelo administrador no sistema; eu não consigo aprová-los por mensagem. Para consultar sua mensalidade, escreva *5*.';
  if (/ja paguei|comprovante/.test(text)) return 'Para consultar a mensalidade ou enviar o comprovante, escreva *5*. Vou pedir seu nome completo e verificar o cadastro. O pagamento é confirmado pelo financeiro.';
  if (/atendente|humano|recepcao|^4$/.test(text)) return 'Eu sou a Lia, assistente virtual do CT, e o atendimento por aqui é automático. 😊 Posso ajudar com modalidades, horários, planos, aplicativo e mensalidades. O que você precisa?';
  return 'Não consegui entender essa mensagem. Pode explicar de outro jeito? 😊 Posso consultar *horários*, *planos*, enviar o *APP* ou ajudar com sua *mensalidade*. Escreva *MENU* para ver as opções.';
};
