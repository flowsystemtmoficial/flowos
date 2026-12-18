// Portfólio do ecossistema FlowOS para o Jarvis travado numa Infraestrutura de IA.
// A infra só enxerga a própria camada de dados; sem isso ele não sabe que o Gabriel já tem, por exemplo,
// um PDV (GrillFlow) e trata "oferecer um PDV" como "construir um PDV do zero".
// Conteúdo estático e SEM dados de clientes. Fontes: docs/PRODUCT-MAP.md e docs/produtos/grillflow/grillflow-oferta-atual.md.
// Preços e lacunas podem envelhecer: o texto manda o Jarvis tratá-los como "a confirmar" quando decisivos.
export const ECOSYSTEM_PORTFOLIO_SOURCE = 'triforce:portfolio_ecossistema';

export const ecosystemPortfolio = () => ({
    uso: 'Catálogo dos produtos que o dono já opera. Use para propor pacotes, integrações e cross-sell entre produtos e para não sugerir construir algo que já existe. NÃO são dados da infraestrutura em análise nem de clientes dela.',
    produtos: [
        {
            nome: 'GrillFlow / Gestão Chef',
            segmento: 'Restaurantes, churrascarias e hamburguerias',
            oQueFaz: 'PDV completo: mesas e comandas, caixa (abertura, sangria, conferência por forma de pagamento), balcão, delivery, cardápio, equipe, financeiro, retaguarda e impressão térmica. Cliente desktop Windows (WPF) com banco local offline e sincronização, mais app Flutter.',
            preco: 'Plano Básico R$ 70,00/mês, único plano vendido (valor a confirmar no billing).',
            lacunasAConfirmar: ['emissão fiscal NFC-e/SAT', 'TEF/maquininha integrada', 'integração iFood', 'KDS (tela de cozinha)', 'WhatsApp automático'],
            appDaInfra: 'O GrillFlow é o app/operação da infraestrutura Growth Restaurante: os restaurantes clientes dela são as organizações GrillFlow e a operação real (MRR, pagamento, vendas) vem em "operacaoProduto" da camada da infra.',
            observacao: 'Fiscal (NFC-e) tende a ser o bloqueio de venda para restaurante: confirmar roadmap antes de prometer ao cliente.',
        },
        { nome: 'Agenda OS / BarberFlow', segmento: 'Barbearias', oQueFaz: 'Agenda, serviços e gestão de barbearias (white-label).' },
        { nome: 'FitFlow', segmento: 'Academias e artes marciais', oQueFaz: 'Gestão de alunos, planos e cobrança para academias e CTs.' },
        { nome: 'AutoFlow', segmento: 'Revenda de veículos', oQueFaz: 'Gestão de estoque, clientes e vendas de agências de veículos.' },
        { nome: 'Sentinela GPS', segmento: 'Rastreamento veicular', oQueFaz: 'Rastreamento e bloqueio de veículos com cobrança de clientes.' },
        { nome: 'CorretorLink / ImobGrowth', segmento: 'Imobiliário', oQueFaz: 'Site e gestão de imóveis e leads para corretores; ImobGrowth é a infraestrutura white-label com app no ar.' },
        { nome: 'BioFlow', segmento: 'Presença digital', oQueFaz: 'Bio sites com blocos (WhatsApp, Pix, avaliação) e plaquinhas NFC.' },
        { nome: 'Triforce', segmento: 'Gestão do próprio dono', oQueFaz: 'Planejamento de vida e negócios, financeiro, Segundo Cérebro e o Jarvis.' },
    ],
});

export const ecosystemPortfolioRecord = () => ({
    source: ECOSYSTEM_PORTFOLIO_SOURCE,
    label: 'Portfólio do ecossistema FlowOS (o que cada produto faz; sem dados de clientes)',
    route: '/alinhamento/operacao',
    data: ecosystemPortfolio(),
});
