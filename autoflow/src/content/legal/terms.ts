import type { LegalSection } from "./types";
import { LEGAL_SUPPORT_EMAIL } from "./types";

export const termsSections: LegalSection[] = [
  {
    id: "acceptance",
    title: "1. Aceitação dos Termos",
    paragraphs: [
      "Estes Termos de Uso regulam o acesso e a utilização da plataforma AutoFlow, disponível em corretorlink.com.br e em subdomínios ou domínios personalizados vinculados a imobiliárias e corretores parceiros.",
      "Ao criar uma conta, acessar o painel ou utilizar qualquer funcionalidade, você declara ter lido, compreendido e concordado integralmente com estes Termos e com a nossa Política de Privacidade.",
      "Se você não concordar com qualquer disposição, não utilize a plataforma. O uso continuado após alterações publicadas constitui aceitação das novas condições.",
    ],
  },
  {
    id: "eligibility",
    title: "2. Elegibilidade e Capacidade",
    paragraphs: [
      "O serviço destina-se a pessoas com capacidade civil para contratar. Menores de idade só devem utilizar recursos de cliente com cadastro e autorização de responsável legal, quando exigido pela imobiliária.",
      "Gestores e corretores representam a imobiliária perante a plataforma e devem possuir autorização para vincular a empresa e gerenciar dados de clientes, imóveis e leads.",
    ],
  },
  {
    id: "service",
    title: "3. Descrição do Serviço",
    paragraphs: [
      "O AutoFlowé um CRM e portal para imobiliárias e corretores. Entre as funcionalidades estão: cadastro de imóveis, gestão de clientes e leads, funil de vendas, agendamento de visitas, site público com captura de leads, convite de corretores, domínios personalizados e relatórios de gestão.",
      "O AutoFlow atua como provedor de tecnologia. A relação comercial de compra, venda, locação, valores e condições de negócio é estabelecida diretamente entre cliente e imobiliária ou corretor.",
    ],
  },
  {
    id: "account",
    title: "4. Cadastro, Conta e Segurança",
    paragraphs: [
      "Para utilizar recursos restritos, você deve fornecer informações verdadeiras, completas e atualizadas. Você é responsável por manter a confidencialidade de suas credenciais e por todas as atividades realizadas em sua conta.",
      `Notifique imediatamente o AutoFlow ou a sua imobiliária em caso de uso não autorizado, suspeita de violação de segurança ou perda de acesso. Reservamo-nos o direito de recusar cadastros, suspender ou encerrar contas que violem estes Termos ou apresentem risco à operação ou a terceiros.`,
    ],
  },
  {
    id: "payments",
    title: "5. Planos, Pagamentos e Assinaturas",
    paragraphs: [
      "Assinaturas da plataforma e serviços adicionais (como domínio personalizado) podem ser processadas por meio de integrações de pagamento (como Stripe). O Corretor 4.0 facilita a transação técnica, sem substituir obrigações comerciais entre as partes do negócio imobiliário.",
      "Valores, vencimentos, cancelamentos e reembolsos de assinaturas da plataforma seguem as condições exibidas no momento da contratação e a legislação aplicável.",
    ],
  },
  {
    id: "conduct",
    title: "6. Uso Aceitável e Condutas Proibidas",
    paragraphs: [
      "Você concorda em utilizar o Corretor 4.0 apenas para fins lícitos, relacionados à gestão imobiliária e atendimento a clientes. É vedado:",
    ],
    bullets: [
      "Violar leis, regulamentos ou direitos de terceiros;",
      "Publicar anúncios falsos, enganosos ou sem autorização do proprietário;",
      "Tentar acessar áreas ou dados de outras imobiliárias, usuários ou sistemas sem autorização;",
      "Realizar engenharia reversa, scraping abusivo, ataques ou sobrecarga na infraestrutura;",
      "Utilizar a plataforma para spam, phishing ou fraude.",
    ],
  },
  {
    id: "user-content",
    title: "7. Conteúdo e Dados do Usuário",
    paragraphs: [
      "Você mantém a titularidade sobre os dados e conteúdos que inserir na plataforma (textos, fotos de imóveis, dados de clientes sob sua gestão, etc.), concedendo ao Corretor 4.0 licença limitada para hospedar, processar e exibir esse material exclusivamente para operar o serviço.",
      "Administradores de imobiliária são responsáveis pela base legal e pela qualidade dos dados de clientes que cadastrarem ou importarem, em conformidade com a LGPD e com a Política de Privacidade do AutoFlow",
    ],
  },
  {
    id: "ip",
    title: "8. Propriedade Intelectual",
    paragraphs: [
      "Marcas, logotipos, interface, software, documentação e demais elementos do Corretor 4.0 são de propriedade do Corretor 4.0 ou de seus licenciadores. Nenhuma disposição destes Termos transfere direito de uso além do necessário para o acesso contratado.",
      "É proibida a reprodução, distribuição ou criação de obras derivadas da plataforma sem autorização prévia e expressa.",
    ],
  },
  {
    id: "availability",
    title: "9. Disponibilidade e Limitação de Responsabilidade",
    paragraphs: [
      "Empregamos esforços razoáveis para manter a plataforma disponível, mas não garantimos operação ininterrupta ou livre de erros. Manutenções, atualizações e fatores externos podem causar indisponibilidade temporária.",
      "O Corretor 4.0 não se responsabiliza por decisões de investimento, negociação ou contratos imobiliários concluídos fora ou com base parcial em informações da plataforma. A responsabilidade total do Corretor 4.0 por danos diretamente comprovados e vinculados ao serviço limita-se, quando aplicável, ao valor pago pelo usuário nos últimos doze meses pelo recurso que originou o dano.",
    ],
  },
  {
    id: "termination",
    title: "10. Suspensão e Encerramento",
    paragraphs: [
      "Você pode encerrar o uso a qualquer momento, observadas obrigações pendentes e políticas de retenção de dados.",
      "O Corretor 4.0 pode suspender ou encerrar o acesso em caso de violação destes Termos, ordem judicial, risco à segurança ou inadimplência de assinaturas da plataforma, com comunicação quando razoável.",
    ],
  },
  {
    id: "changes",
    title: "11. Alterações e Contato",
    paragraphs: [
      "Podemos atualizar estes Termos periodicamente. Alterações relevantes serão comunicadas por meio da plataforma ou por e-mail quando apropriado.",
      `Dúvidas sobre estes Termos podem ser enviadas para ${LEGAL_SUPPORT_EMAIL}.`,
    ],
  },
];

export const termsFooterNote =
  "Em caso de dúvidas sobre estes Termos, entre em contato pelo e-mail de suporte indicado na plataforma.";
