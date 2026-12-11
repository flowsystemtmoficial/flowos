import type { LegalSection } from "./types";
import { LEGAL_SUPPORT_EMAIL } from "./types";

export const privacySections: LegalSection[] = [
  {
    id: "intro",
    title: "1. Introdução",
    paragraphs: [
      "Esta Política de Privacidade descreve como o AutoFlow trata dados pessoais de usuários da plataforma (administradores de imobiliária, corretores, clientes e visitantes), em conformidade com a Lei Geral de Proteção de Dados (LGPD — Lei nº 13.709/2018).",
      "Ao utilizar o AutoFlow, você também pode estar sujeito às práticas de privacidade da imobiliária que utiliza a plataforma para gerir a relação com clientes e leads.",
    ],
  },
  {
    id: "controller",
    title: "2. Controlador e Operador",
    paragraphs: [
      "Para os dados tratados na operação da plataforma AutoFlow, o controlador é o AutoFlow, acessível pelo domínio autoflow.com.br.",
      "Cada imobiliária é responsável pelos dados de seus clientes, corretores e leads inseridos na plataforma para fins de atendimento, visitas e negociação. Nesses casos, a imobiliária atua como controladora em relação ao cliente, e o AutoFlow atua como operador de tecnologia, processando dados conforme instruções da imobiliária e desta política.",
    ],
  },
  {
    id: "data-collected",
    title: "3. Dados que Coletamos",
    paragraphs: [
      "Podemos tratar, conforme a funcionalidade utilizada:",
    ],
    bullets: [
      "Dados de cadastro: nome, e-mail, telefone, CRECI (quando informado), foto de perfil;",
      "Dados de imóveis: endereço, características, fotos, valores e descrições;",
      "Dados de clientes e leads: contato, preferências, histórico de interações e visitas;",
      "Dados de uso: logs, IP, dispositivo, páginas acessadas e eventos de produto;",
      "Dados de pagamento de assinatura da plataforma: processados por provedores externos; não armazenamos dados completos de cartão.",
    ],
  },
  {
    id: "purposes",
    title: "4. Finalidades do Tratamento",
    paragraphs: [
      "Utilizamos dados pessoais para autenticar usuários, operar o CRM imobiliário, publicar imóveis no site da imobiliária, captar e distribuir leads, agendar visitas, enviar comunicações operacionais, melhorar a plataforma, cumprir obrigações legais e prevenir fraudes.",
    ],
  },
  {
    id: "legal-bases",
    title: "5. Bases Legais",
    paragraphs: [
      "O tratamento pode se fundamentar em execução de contrato, legítimo interesse (com balanceamento de direitos), cumprimento de obrigação legal, consentimento quando exigido (por exemplo, comunicações de marketing) ou exercício regular de direitos.",
    ],
  },
  {
    id: "sharing",
    title: "6. Compartilhamento",
    paragraphs: [
      "Podemos compartilhar dados com provedores de infraestrutura, e-mail, pagamentos e analytics, sempre com contratos e medidas de segurança adequadas. Dados de leads podem ser visíveis à imobiliária e corretores autorizados vinculados ao atendimento.",
      "Não vendemos dados pessoais. Compartilhamentos adicionais ocorrem apenas com base legal, ordem judicial ou consentimento.",
    ],
  },
  {
    id: "retention",
    title: "7. Retenção e Segurança",
    paragraphs: [
      "Mantemos dados pelo tempo necessário às finalidades descritas, inclusive para defesa de direitos e cumprimento legal. Aplicamos medidas técnicas e organizacionais para proteger informações contra acesso não autorizado, perda ou alteração.",
    ],
  },
  {
    id: "rights",
    title: "8. Direitos do Titular",
    paragraphs: [
      "Nos termos da LGPD, você pode solicitar confirmação de tratamento, acesso, correção, anonimização, portabilidade, eliminação quando cabível, informação sobre compartilhamentos e revogação de consentimento.",
      `Solicitações podem ser enviadas para ${LEGAL_SUPPORT_EMAIL}. Clientes de imobiliárias também podem contatar diretamente a imobiliária responsável pelo cadastro.`,
    ],
  },
  {
    id: "minors",
    title: "9. Crianças e Adolescentes",
    paragraphs: [
      "A plataforma não se destina a crianças. Quando o cadastro envolver menores, a imobiliária e o AutoFlow podem exigir informações ou autorização do responsável legal.",
    ],
  },
  {
    id: "changes",
    title: "10. Alterações",
    paragraphs: [
      "Esta política pode ser atualizada. A data da última revisão consta no rodapé da página. Recomendamos revisão periódica.",
      `Contato do encarregado ou canal de privacidade: ${LEGAL_SUPPORT_EMAIL}.`,
    ],
  },
];

export const privacyFooterNote =
  "Para exercer seus direitos sob a LGPD ou esclarecer dúvidas sobre privacidade, utilize o canal de suporte da plataforma.";
