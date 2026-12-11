import { normalizedText, formatClass } from './fitflow-public.js';

const days=['domingo','segunda-feira','terça-feira','quarta-feira','quinta-feira','sexta-feira','sábado'];
const patterns=[/\b(domingo|dom)\b/,/\b(segunda(?:-feira)?|seg)\b/,/\b(terca(?:-feira)?|ter)\b/,/\b(quarta(?:-feira)?|qua)\b/,/\b(quinta(?:-feira)?|qui)\b/,/\b(sexta(?:-feira)?|sex)\b/,/\b(sabado|sab)\b/];
export const scheduleRequest = text => /\b(horarios?|modalidades?|turmas?|aulas?|jiu|muay|boxe)\b/.test(normalizedText(text)) || normalizedText(text)==='1';
export const scheduleDayRequest = text => patterns.some(pattern=>pattern.test(normalizedText(text)));

export function scheduleTransition(previous, message, modalities) {
  const text=normalizedText(message);
  const state={...previous};
  if (text==='trocar dia') delete state.day;
  const modality=modalities.find(value=>text.includes(normalizedText(value)) || /jiu/.test(text) && /jiu/.test(normalizedText(value)));
  if (modality && modality!==state.modality) { state.modality=modality; delete state.day; }
  const requested=patterns.flatMap((pattern,index)=>pattern.test(text) ? [index] : []);
  if (requested.length===1) state.day=requested[0];
  if (!state.modality) return {state:{...state,step:'modality'},text:`Qual modalidade você quer consultar? 😊\n${modalities.length ? modalities.map(value=>`• *${value}*`).join('\n') : 'As modalidades ainda não foram cadastradas.'}`};
  if (requested.length>1) delete state.day;
  if (!Number.isInteger(state.day)) return {state:{...state,step:'day'},text:`Certo, *${state.modality}*! Qual dia da semana você prefere?\nPode escrever, por exemplo, *segunda-feira* ou *sábado*.`};
  return {state:{...state,step:'done'},catalog:true};
}

export function scheduleCatalog(state, classes) {
  const modality=normalizedText(state.modality);
  const selected=classes.filter(row=>normalizedText(row.name).includes(modality) && Array.isArray(row.days) && row.days.map(Number).includes(state.day) && (row.start_time || row.time));
  return `🥊 *${state.modality} — ${days[state.day]}*\n\n${selected.length ? selected.map(row=>`• ${formatClass({...row,days:[state.day],schedule:null})}`).join('\n') : 'Não encontrei horários cadastrados para essa modalidade nesse dia. Tente outra modalidade ou outro dia.'}\n\nQuer consultar outro dia? É só me dizer qual. Para voltar às opções, escreva *MENU*. Os horários cadastrados não confirmam reserva de vaga.`;
}
