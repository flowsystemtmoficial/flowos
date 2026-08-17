import type { LegalSection } from "./types";
import { LEGAL_SUPPORT_EMAIL } from "./types";

export const termsSections: LegalSection[] = [
  {
    id: "acceptance",
    title: "1. Aceitação dos Termos",
    paragraphs: [
      "Estes Termos de Uso regulam o acesso e a utilização da plataforma FitFlow, disponível em fightflowtm.com.br e em subdomínios ou domínios personalizados vinculados a Centros de Treinamento (Unidades) parceiros.",
      "Ao criar uma conta, acessar o painel, realizar cadastro de aluno ou utilizar qualquer funcionalidade, você declara ter lido, compreendido e concordado integralmente com estes Termos e com a nossa Política de Privacidade.",
      "Se você não concordar com qualquer disposição, não utilize a plataforma. O uso continuado após alterações publicadas constitui aceitação das novas condições.",
    ],
  },
  {
    id: "eligibility",
    title: "2. Elegibilidade e Capacidade",
    paragraphs: [
      "O serviço destina-se a pessoas com capacidade civil para contratar. Menores de idade só devem utilizar a plataforma com cadastro e autorização de responsável legal, quando exigido pelo Unidade ou pela funcionalidade utilizada (por exemplo, biometria facial para presença).",
      "Administradores e instrutores representam o Unidade perante a plataforma e devem possuir autorização para vincular a academia e gerenciar dados de alunos.",
    ],
  },
  {
    id: "service",
    title: "3. Descrição do Serviço",
    paragraphs: [
      "O FitFlow é uma solução de gestão para academias e centros de treinamento de artes marciais. Entre as funcionalidades estão: cadastro e perfil de alunos e instrutores, planos e mensalidades, cobrança e acompanhamento de pagamentos, controle de presença (incluindo recursos de reconhecimento facial, quando habilitados pelo Unidade), landing pages, domínios personalizados, comunicação operacional e relatórios de gestão.",
      "O FitFlow atua como provedor de tecnologia. A relação comercial de matrícula, valores, regras de treino e políticas internas da academia é estabelecida diretamente entre o aluno (ou responsável) e o Unidade.",
    ],
  },
  {
    id: "account",
    title: "4. Cadastro, Conta e Segurança",
    paragraphs: [
      "Para utilizar recursos restritos, você deve fornecer informações verdadeiras, completas e atualizadas. Você é responsável por manter a confidencialidade de suas credenciais e por todas as atividades realizadas em sua conta.",
      "Notifique imediatamente o FitFlow ou o seu Unidade em caso de uso não autorizado, suspeita de violação de segurança ou perda de acesso. Reservamo-nos o direito de recusar cadastros, suspender ou encerrar contas que violem estes Termos ou apresentem risco à operação ou a terceiros.",
    ],
  },
  {
    id: "payments",
    title: "5. Planos, Pagamentos e Assinaturas",
    paragraphs: [
      "Mensalidades, taxas de matrícula e assinaturas de planos da plataforma podem ser processadas por meio de integrações de pagamento. O FitFlow facilita a transação técnica entre pagador e Unidade, sem substituir as obrigações comerciais da academia.",
      "Valores, vencimentos, multas, descontos, cancelamentos e reembolsos seguem as regras divulgadas pelo Unidade e pela legislação aplicável. Dúvidas sobre cobranças de mensalidade devem ser tratadas prioritariamente com a academia; o suporte da plataforma pode auxiliar em questões técnicas de pagamento.",
      "Assinaturas de recursos da plataforma (por exemplo, domínio personalizado ou planos FitFlow) renovam conforme condições exibidas no momento da contratação, salvo cancelamento dentro dos prazos informados na interface.",
    ],
  },
  {
    id: "conduct",
    title: "6. Uso Aceitável e Condutas Proibidas",
    paragraphs: [
      "Você concorda em utilizar o FitFlow apenas para fins lícitos, relacionados à gestão e à participação em atividades do Unidade. É vedado:",
    ],
    bullets: [
      "Violar leis, regulamentos ou direitos de terceiros;",
      "Enviar conteúdo ofensivo, discriminatório, fraudulento ou que viole propriedade intelectual;",
      "Tentar acessar áreas ou dados de outros Unidades, usuários ou sistemas sem autorização;",
      "Realizar engenharia reversa, scraping abusivo, ataques, interferência ou sobrecarga na infraestrutura;",
      "Utilizar a plataforma para spam, phishing ou qualquer forma de fraude financeira.",
    ],
  },
  {
    id: "user-content",
    title: "7. Conteúdo e Dados do Usuário",
    paragraphs: [
      "Você mantém a titularidade sobre os dados e conteúdos que inserir na plataforma (textos, imagens, informações de alunos sob sua gestão, etc.), concedendo ao FitFlow licença limitada para hospedar, processar e exibir esse material exclusivamente para operar o serviço.",
      "Administradores de Unidade são responsáveis pela base legal e pela qualidade dos dados de alunos que cadastrarem ou importarem, em conformidade com a LGPD e com a Política de Privacidade do FitFlow.",
      `Centros de Treinamento são responsáveis pelo conteúdo publicado em landing pages, imagens e demais materiais exibidos aos visitantes. Usuários que identificarem conteúdo inadequado, ofensivo ou que viole direitos de terceiros podem denunciar pelo e-mail ${LEGAL_SUPPORT_EMAIL} com o assunto "Denúncia de conteúdo", informando a URL ou o Unidade relacionado. O FitFlow poderá remover ou restringir conteúdo que viole estes Termos ou políticas aplicáveis das lojas de aplicativos.`,
    ],
  },
  {
    id: "ip",
    title: "8. Propriedade Intelectual",
    paragraphs: [
      "Marcas, logotipos, interface, software, documentação e demais elementos do FitFlow são de propriedade do FitFlow ou de seus licenciadores, protegidos por leis de propriedade intelectual. Nenhuma disposição destes Termos transfere ownership ou direito de uso além do necessário para o acesso contratado.",
      "É proibida a reprodução, distribuição ou criação de obras derivadas da plataforma sem autorização prévia e expressa.",
    ],
  },
  {
    id: "availability",
    title: "9. Disponibilidade e Limitação de Responsabilidade",
    paragraphs: [
      "Empregamos esforços razoáveis para manter o serviço disponível e seguro, porém não garantimos operação ininterrupta ou livre de erros. Manutenções programadas, falhas de terceiros (provedores de nuvem, pagamento, internet) ou eventos de força maior podem afetar temporariamente o acesso.",
      "Na máxima extensão permitida pela lei, o FitFlow não se responsabiliza por lucros cessantes, danos indiretos ou decisões de negócio tomadas com base em relatórios da plataforma. A responsabilidade total do FitFlow por danos diretamente comprovados e vinculados ao serviço limita-se, quando aplicável, ao valor pago pelo usuário ao FitFlow nos últimos doze meses pelo recurso que originou o dano.",
    ],
  },
  {
    id: "termination",
    title: "10. Suspensão e Rescisão",
    paragraphs: [
      "Você pode solicitar o encerramento de sua conta conforme orientações do painel ou do suporte. O Unidade pode desativar acessos de alunos e instrutores conforme suas políticas internas.",
      "O FitFlow pode suspender ou encerrar o acesso em caso de violação destes Termos, ordem judicial, risco à segurança ou inadimplência de assinaturas da plataforma, com comunicação quando razoável.",
    ],
  },
  {
    id: "changes",
    title: "11. Alterações dos Termos",
    paragraphs: [
      "Podemos atualizar estes Termos para refletir mudanças legais, novas funcionalidades ou ajustes operacionais. A data da última atualização será indicada no topo desta página. Alterações relevantes podem ser comunicadas por e-mail, aviso na plataforma ou outros meios adequados.",
    ],
  },
  {
    id: "law",
    title: "12. Lei Aplicável e Foro",
    paragraphs: [
      "Estes Termos são regidos pelas leis da República Federativa do Brasil. Fica eleito o foro da comarca do domicílio do consumidor, quando aplicável o Código de Defesa do Consumidor, ou outro foro competente previsto em lei, para dirimir controvérsias decorrentes deste instrumento.",
    ],
  },
  {
    id: "contact",
    title: "13. Contato",
    paragraphs: [
      `Dúvidas sobre estes Termos podem ser enviadas para ${LEGAL_SUPPORT_EMAIL}. Para assuntos específicos de matrícula, treinos ou cobrança da sua academia, contate também o administrador do seu Centro de Treinamento.`,
    ],
  },
];

export const termsFooterNote =
  "Estes Termos complementam, e não substituem, acordos entre você e o seu Centro de Treinamento.";
