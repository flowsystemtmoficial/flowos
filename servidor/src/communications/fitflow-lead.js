import { normalizedText, requestedPeriod } from './fitflow-public.js';

export const leadTransition = (previous, message, modalities, {autonomous=false}={}) => {
  const text=normalizedText(message);
  const state={...previous};
  const modality=modalities.find(item => text.includes(normalizedText(item)) || (normalizedText(item).includes('jiu') && /jiu/.test(text)));
  if (modality) state.modality=modality;
  if (/crianca|infantil|filh|juvenil/.test(text)) state.audience='criança/juvenil';
  else if (/adulto|adulta|para mim/.test(text)) state.audience='adulto';
  const period=requestedPeriod(text);
  if (period) state.period=period;
  if (!state.modality) return {state:{...state,step:'modality'},text:`Sou a Lia, assistente virtual do CT. 😊 Vamos encontrar uma turma para você. Qual modalidade te interessa?\n${modalities.join(' · ') || 'As modalidades ainda não foram cadastradas.'}`};
  if (!state.audience) return {state:{...state,step:'audience'},text:'O treino é para um adulto ou para uma criança/juvenil?'};
  if (!state.period) return {state:{...state,step:'period'},text:'Qual período fica melhor: manhã, tarde ou noite?'};
  if (previous.step !== 'confirm' || ['modality','audience','period'].some(key=>state[key] !== previous[key])) return {state:{...state,step:'confirm'},catalog:true,text:autonomous ? 'Essas são as turmas cadastradas para o seu interesse. Quer que eu registre sua preferência? Responda *SIM* ou *NÃO*. Isso não reserva uma vaga.' : 'Essas são as opções cadastradas para o seu interesse. Quer que eu deixe seu pedido de aula com a equipe? Responda *SIM* ou *NÃO*. A equipe confirma disponibilidade e condições da aula.'};
  if (/^(sim|quero|pode|ok|confirmo)[.!\s]*$/.test(text)) return {state:{...state,step:'done'},handoff:true,text:autonomous ? 'Registrei sua preferência! 😊 Posso te mostrar os planos e enviar o aplicativo para continuar. Escreva *2* para planos ou *APP* para baixar. Seu interesse foi registrado, sem reserva de vaga.' : 'Pronto! Deixei seu interesse com a equipe. 💬 Eles vão confirmar a turma e as condições da aula com você. Ainda não é um agendamento confirmado. Enquanto aguarda, você pode escrever *MENU*.'};
  if (/^(nao|agora nao)[.!\s]*$/.test(text)) return {state:{...state,step:'done'},resolved:true,text:'Tudo bem! Quando quiser continuar, escreva *quero começar a treinar*. Posso ajudar com mais alguma dúvida?'};
  return {state,text:autonomous ? 'Quer registrar essa preferência? Responda *SIM* ou *NÃO*, ou escreva *MENU*.' : 'Quer que a equipe entre em contato para confirmar sua aula? Responda *SIM* ou *NÃO*, ou escreva *MENU* para voltar.'};
};
export const leadSummary = state => `Interesse em aula: ${state.modality || 'modalidade a confirmar'}; público: ${state.audience || 'a confirmar'}; período: ${state.period || 'a confirmar'}. Disponibilidade e condições ainda precisam de confirmação da equipe.`;
