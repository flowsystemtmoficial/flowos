const anterior = (dia) => new Date(Date.parse(dia) - 86400000).toISOString().slice(0, 10);
const semana = (dia) => (new Date(`${dia}T12:00:00Z`).getUTCDay() + 6) % 7;

export function alertaRetomada(habito, dias, hoje) {
  if (!habito.diaria || habito.ativo === false || dias.includes(hoje)) return null;
  const fixos = habito.dias_fixos ? new Set(habito.dias_fixos.split(',').map(Number)) : null;
  const criacao = habito.created_at
    ? new Date(habito.created_at).toISOString().slice(0, 10) : hoje;
  const feitos = new Set(dias);
  if (!fixos && habito.frequencia_semanal && habito.frequencia_semanal < 7) {
    const inicioSemana = new Date(Date.parse(hoje) - semana(hoje) * 86400000).toISOString().slice(0, 10);
    const ultimaSemana = new Date(Date.parse(inicioSemana) - 7 * 86400000).toISOString().slice(0, 10);
    const atual = dias.filter(d => d >= inicioSemana && d <= hoje).length;
    const passada = dias.filter(d => d >= ultimaSemana && d < inicioSemana).length;
    if (criacao > ultimaSemana || passada >= habito.frequencia_semanal || atual >= habito.frequencia_semanal) return null;
    return 'A meta da semana passada ficou pendente. Retome nesta semana com seu plano mínimo.';
  }
  if (fixos && !fixos.has(semana(hoje))) return null;
  let dia = anterior(hoje);
  for (let i = 0; i < 7 && fixos && !fixos.has(semana(dia)); i++) dia = anterior(dia);
  if (dia < criacao || feitos.has(dia)) return null;
  return habito.mau_habito
    ? 'O último dia previsto ficou sem registro de dia limpo. Retome hoje com sua estratégia de defesa.'
    : 'O último dia previsto ficou sem registro. Não falhe duas vezes: retome hoje, mesmo com a versão mini.';
}
