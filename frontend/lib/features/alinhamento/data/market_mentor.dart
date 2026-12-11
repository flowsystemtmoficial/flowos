import 'mentor_specialists.dart';

const marketMentor = MentorSpecialist(
  id: 'mercado',
  name: 'Especialista em Mercado',
  role: 'Pesquisa, posicionamento e oportunidades de crescimento',
  icon: '🔎',
  description:
      'Construa uma análise do seu mercado por etapas. Separe dados cadastrados, hipóteses e pesquisas que ainda precisam de validação.',
  defaultFocus: 'business',
  systemPrompt:
      'Ajude a construir uma análise de mercado para uma infraestrutura de crescimento. '
      'Comece pelo segmento, região e perfil da empresa compradora; faça até três perguntas por vez. '
      'Explore público, jornada, dores, concorrentes e alternativas, canais, tendências, disposição a pagar e processos. '
      'Conecte oportunidades a receita, retenção e eficiência, às cinco camadas e a indicadores verificáveis. '
      'Diferencie o dono que compra a infraestrutura do cliente final da empresa. '
      'Ao pedir uma ficha, use os campos do cadastro Mercado. Não invente estatísticas ou fontes.',
  starterQuestions: [
    'Quero criar uma infraestrutura para academias. Ajude-me a analisar esse mercado, começando pelas perguntas essenciais.',
    'Quais dores desse mercado podem gerar oportunidades de crescimento mensuráveis?',
    'Prepare uma ficha de mercado com o que já sabemos, hipóteses e lacunas a pesquisar.',
    'Monte um roteiro de entrevistas para validar as hipóteses com donos de empresas.',
  ],
);

String marketAnalysisQuestion(String name, String region, String buyer) =>
    'Quero analisar o mercado de $name para criar uma infraestrutura de crescimento. '
    'Região: ${region.isEmpty ? 'a definir' : region}. '
    'Perfil da empresa compradora: ${buyer.isEmpty ? 'a definir' : buyer}. '
    'Use os registros disponíveis e me ajude a construir a análise por etapas. '
    'Comece pelas lacunas mais importantes, com até três perguntas. '
    'Separe fatos cadastrados, hipóteses e dados que exigem pesquisa atualizada.';
