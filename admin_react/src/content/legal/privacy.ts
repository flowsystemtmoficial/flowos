import type { LegalSection } from "./types";
import {
  LEGAL_ACCOUNT_DELETION_EMAIL_SUBJECT,
  LEGAL_ACCOUNT_DELETION_URL,
  LEGAL_SUPPORT_EMAIL,
} from "./types";

export const privacySections: LegalSection[] = [
  {
    id: "intro",
    title: "1. Introdução",
    paragraphs: [
      "Esta Política de Privacidade descreve como o FitFlow trata dados pessoais de usuários da plataforma (administradores de Unidade, instrutores, alunos e visitantes), em conformidade com a Lei Geral de Proteção de Dados (LGPD — Lei nº 13.709/2018).",
      "Ao utilizar o FitFlow, você também pode estar sujeito às práticas de privacidade do seu Centro de Treinamento (Unidade), que utiliza a plataforma para gerir a relação com alunos.",
    ],
  },
  {
    id: "controller",
    title: "2. Controlador e Papéis no Tratamento",
    paragraphs: [
      "Para os dados tratados na operação da plataforma FitFlow, o controlador é o FitFlow, acessível pelo domínio fightflowtm.com.br.",
      "Cada Unidade é responsável pelos dados de seus alunos e colaboradores inseridos na plataforma para fins de matrícula, cobrança, presença e comunicação. Nesses casos, o Unidade atua como controlador em relação ao aluno, e o FitFlow atua como operador de tecnologia, processando dados conforme instruções do Unidade e desta política.",
    ],
  },
  {
    id: "data-collected",
    title: "3. Dados que Coletamos",
    paragraphs: ["Podemos tratar, conforme o perfil de uso:"],
    bullets: [
      "Dados de identificação e contato: nome, e-mail, telefone, data de nascimento, documento quando solicitado pelo Unidade;",
      "Dados de conta: credenciais, perfil, papel (administrador, instrutor, aluno), vínculo com o Unidade;",
      "Dados financeiros e contratuais: planos, mensalidades, histórico de pagamentos, status de inadimplência;",
      "Dados de presença e operação: registros de aula, check-in, e dados biométricos faciais quando o Unidade habilitar reconhecimento facial para controle de presença;",
      "Dados de navegação e técnicos: endereço IP, logs de acesso, identificadores de dispositivo, cookies e métricas de uso para segurança e melhoria do serviço;",
      "Conteúdo enviado pelo Unidade: textos e imagens de landing page, domínio personalizado e comunicações configuradas na plataforma.",
    ],
  },
  {
    id: "purposes",
    title: "4. Finalidades e Bases Legais",
    paragraphs: [
      "Tratamos dados pessoais para as finalidades abaixo, com base nas hipóteses legais da LGPD:",
    ],
    bullets: [
      "Execução de contrato e procedimentos preliminares: cadastro, autenticação, gestão de matrícula, mensalidades e funcionalidades contratadas;",
      "Cumprimento de obrigação legal ou regulatória: registros exigidos por lei, resposta a autoridades;",
      "Legítimo interesse: segurança da plataforma, prevenção a fraudes, melhoria de produto e suporte, com balanceamento de direitos;",
      "Consentimento: quando necessário, por exemplo para recursos opcionais de biometria facial ou comunicações de marketing, com possibilidade de revogação;",
      "Exercício regular de direitos: defesa em processos judiciais, administrativos ou arbitrais.",
    ],
  },
  {
    id: "sharing",
    title: "5. Compartilhamento de Dados",
    paragraphs: [
      "Não vendemos dados pessoais. O compartilhamento ocorre apenas quando necessário para a operação do serviço:",
    ],
    bullets: [
      "Com o Unidade ao qual você está vinculado (dados de alunos e instrutores daquela academia);",
      "Com processadores de pagamento para transações autorizadas;",
      "Com provedores de infraestrutura e hospedagem (servidores em datacenter brasileiro, conforme nossa arquitetura), sob contratos que exigem proteção adequada;",
      "Com ferramentas de comunicação, analytics ou suporte, limitadas ao estritamente necessário;",
      "Mediante ordem judicial, requisição de autoridade competente ou para proteger direitos, segurança e integridade da plataforma.",
    ],
  },
  {
    id: "cookies",
    title: "6. Cookies e Tecnologias Similares",
    paragraphs: [
      "Utilizamos cookies e tecnologias equivalentes para manter sessões autenticadas, lembrar preferências, medir desempenho e reforçar segurança. Você pode gerenciar cookies no navegador; a desativação de cookies essenciais pode impedir o funcionamento de partes da plataforma.",
    ],
  },
  {
    id: "retention",
    title: "7. Retenção e Eliminação",
    paragraphs: [
      "Mantemos dados pelo tempo necessário para cumprir as finalidades descritas, obrigações legais, exercício de direitos e resolução de disputas. Após o encerramento da conta ou solicitação válida de exclusão, aplicamos eliminação, anonimização ou bloqueio, salvo quando a lei exigir conservação por prazo superior.",
      "Backups podem reter cópias por período limitado antes da sobrescrita automática, sempre com controles de segurança.",
    ],
  },
  {
    id: "rights",
    title: "8. Direitos do Titular (LGPD)",
    paragraphs: ["Nos termos da LGPD, você pode solicitar, mediante requisição ao canal abaixo:"],
    bullets: [
      "Confirmação da existência de tratamento e acesso aos dados;",
      "Correção de dados incompletos, inexatos ou desatualizados;",
      "Anonimização, bloqueio ou eliminação de dados desnecessários ou tratados em desconformidade;",
      "Portabilidade a outro fornecedor, quando aplicável;",
      "Eliminação dos dados tratados com base no consentimento, observadas as exceções legais;",
      "Informação sobre compartilhamentos e sobre a possibilidade de não fornecer consentimento;",
      "Revogação do consentimento e oposição a tratamentos baseados em legítimo interesse, quando cabível.",
    ],
  },
  {
    id: "security",
    title: "9. Segurança da Informação",
    paragraphs: [
      "Adotamos medidas técnicas e organizacionais compatíveis com o risco do tratamento, incluindo criptografia em trânsito, controles de acesso, monitoramento e backups regulares em ambiente de datacenter brasileiro.",
      "Nenhum sistema é absolutamente invulnerável. Em caso de incidente de segurança com risco relevante aos titulares, adotaremos medidas de mitigação e comunicação conforme a LGPD.",
    ],
  },
  {
    id: "minors",
    title: "10. Crianças e Adolescentes",
    paragraphs: [
      "Quando o cadastro envolver menores de idade, o Unidade e o FitFlow podem exigir informações ou autorização do responsável legal, especialmente para tratamentos sensíveis como biometria facial para presença.",
      "Responsáveis devem supervisionar o uso da plataforma por menores e podem exercer direitos LGPD em nome do titular, conforme a lei.",
    ],
  },
  {
    id: "international",
    title: "11. Transferência Internacional",
    paragraphs: [
      "Priorizamos processamento em território nacional. Se algum subprocessador realizar transferência internacional de dados, exigimos salvaguardas contratuais e mecanismos reconhecidos pela legislação aplicável.",
    ],
  },
  {
    id: "changes",
    title: "12. Alterações desta Política",
    paragraphs: [
      "Podemos atualizar esta Política para refletir mudanças legais, tecnológicas ou operacionais. A data da última atualização constará no topo da página. Recomendamos revisão periódica; alterações relevantes poderão ser comunicadas por e-mail ou aviso na plataforma.",
    ],
  },
  {
    id: "exclusao",
    title: "13. Exclusão de Conta e Dados",
    paragraphs: [
      `Você pode solicitar a exclusão da sua conta FitFlow e dos dados pessoais associados enviando e-mail para ${LEGAL_SUPPORT_EMAIL} com o assunto "${LEGAL_ACCOUNT_DELETION_EMAIL_SUBJECT}". Informe o e-mail cadastrado e, se aplicável, o nome do Unidade ao qual está vinculado.`,
      "Também é possível iniciar a solicitação em Configurações → Segurança no app ou web, que direciona para esta seção e para o canal de suporte.",
      `Esta página está disponível em: ${LEGAL_ACCOUNT_DELETION_URL}`,
    ],
    bullets: [
      "Dados excluídos ou anonimizados: perfil de conta, credenciais de acesso, tokens de sessão, preferências do app e demais dados pessoais não sujeitos a retenção legal;",
      "Dados que podem ser mantidos por prazo limitado: registros exigidos por lei (fiscal, contábil ou regulatório), logs de segurança e backups sobrescritos automaticamente;",
      "Dados tratados pelo seu Unidade (matrícula, mensalidades, presença, biometria facial): devem ser solicitados também ao administrador da academia, que atua como controlador em relação a esses dados;",
      "Prazo de resposta: até 15 dias úteis após confirmação da identidade do titular, conforme a LGPD.",
    ],
  },
  {
    id: "contact",
    title: "14. Canal de Privacidade",
    paragraphs: [
      `Para exercer direitos ou esclarecer dúvidas sobre privacidade, envie mensagem para ${LEGAL_SUPPORT_EMAIL} com assunto "Privacidade / LGPD". Para dados tratados no contexto da sua academia, você também pode contatar o administrador do seu Unidade.`,
      "Responderemos em prazo razoável, conforme a LGPD.",
    ],
  },
];

export const privacyFooterNote =
  "Para a versão completa das regras de utilização da plataforma, consulte também os Termos de Uso.";
