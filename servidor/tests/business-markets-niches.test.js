import test from 'node:test';
import assert from 'node:assert/strict';
import { createMarketService, countMarketNiches, marketFields } from '../src/business/market-service.js';

test('countMarketNiches conta nichos estruturados em JSON ou fallback textual', () => {
  assert.equal(countMarketNiches(null), 0);
  assert.equal(countMarketNiches({}), 0);
  assert.equal(countMarketNiches({ niches: 'Clínicas, Estúdios, Farmácias' }), 3);
  const structured = JSON.stringify([
    { id: 'n1', name: 'Clínicas Odontológicas' },
    { id: 'n2', name: 'Estúdios de Pilates' },
    { id: 'n3', name: '' },
  ]);
  assert.equal(countMarketNiches({ niches_json: structured, niches: 'Apenas 1' }), 2);
});

test('marketService salva contexto do setor, cadeia de valor (Atrai a Fideliza) e nichos estruturados', async () => {
  const savedRows = [];
  const fakePool = {
    connect: async () => ({
      query: async (sql, params) => {
        if (sql.startsWith('INSERT INTO aln_business_markets')) {
          const row = {
            id: '11111111-1111-4111-8111-111111111111',
            owner_email: params[0],
            name: params[1],
            details: JSON.parse(params[2]),
            status: params[3],
            revision: 1,
          };
          savedRows.push(row);
          return { rows: [row] };
        }
        return { rows: [] };
      },
      release: () => {},
    }),
    query: async (sql) => {
      if (sql.includes('FROM aln_business_markets')) return { rows: savedRows };
      return { rows: [] };
    },
  };

  const service = createMarketService(fakePool);
  assert.ok(marketFields.sector_context_json >= 20000);
  assert.ok(marketFields.value_chain_json >= 20000);
  assert.ok(marketFields.niches_json >= 100000);

  const sectorContext = [
    { value: '+500 mil', label: 'clínicas e consultórios' },
    { value: '+70 mil', label: 'estúdios e academias' },
    { value: '+90 mil', label: 'farmácias no Brasil' },
    { value: '30%', label: 'de no-show médio na agenda' },
  ];
  const valueChain = {
    atrai: ['Anúncio local', 'SEO de bairro', 'Conteúdo de autoridade'],
    captura: ['WhatsApp', 'Formulário', 'Agenda online'],
    converte: ['Qualificação por IA', 'Encaixe inteligente', 'Confirmação ativa'],
    entrega: ['Pré-consulta guiada', 'Prontuário organizado', 'Pós-atendimento'],
    fideliza: ['Protocolo de retorno', 'Recall automático', 'Programa de recorrência'],
  };
  const niches = [
    {
      id: 'niche-1',
      name: 'Clínicas e Consultórios',
      description: 'Atendimento particular e convênios com agenda recorrente',
      opportunity: {
        thesis: 'Converter leads pagos mais rápido e reduzir o no-show na agenda.',
        value_losses: [
          {
            title: 'Demora no WhatsApp',
            business_effect: 'Leads esfriam e fecham com concorrente',
            ai_investigation: 'Triagem imediata e resposta 24/7 no WhatsApp',
          },
        ],
        stakeholders: [
          { role: 'Sócio / Diretor Clínico', perception: 'Ver agenda cheia e menor ociosidade' },
        ],
      },
      solution: {
        operation_steps: [
          { code: '01', title: 'CONTEXTO', description: 'Recebe o paciente com histórico' },
          { code: '02', title: 'QUALIFICAÇÃO', description: 'Entende a especialidade e urgência' },
          { code: '03', title: 'PRÓXIMO PASSO', description: 'Propõe horário e confirma' },
          { code: '04', title: 'ACOMPANHAMENTO', description: 'Lembrete anti no-show ativo' },
          { code: '05', title: 'CONTINUIDADE', description: 'Recall automático de retorno' },
        ],
        start_with_cut: 'Qualificação e confirmação ativa de consultas no WhatsApp',
        track_result: 'Taxa de comparecimento e agendamentos convertidos por semana',
        first_conversation_questions: [
          'Quantos pacientes chamam no WhatsApp por semana e quantos agendam?',
          'Qual é a taxa média de faltas (no-show) hoje na clínica?',
        ],
      },
      account: {
        monthly_opportunities: 300,
        conversion_improvement_percent: 5,
        contribution_margin_per_sale: 600,
        implementation_description: 'Mapear o processo, conectar os canais e colocar o fluxo em operação.',
        recurrence_description: 'Acompanhar o resultado, manter integrações e melhorar a operação.',
      },
    },
  ];

  const created = await service.save('gabriel@fgaos.com.br', {
    revision: 0,
    name: 'Saúde e Bem-Estar',
    status: 'ativo',
    details: {
      description: 'Ecossistema de clínicas, estúdios e saúde recorrente.',
      sector_context_json: sectorContext,
      value_chain_json: valueChain,
      niches_json: niches,
    },
  });

  assert.equal(created.name, 'Saúde e Bem-Estar');
  const listed = await service.list('gabriel@fgaos.com.br');
  assert.equal(listed.markets.length, 1);
  assert.equal(listed.markets[0].niche_count, 1);
  assert.deepEqual(JSON.parse(listed.markets[0].details.sector_context_json), sectorContext);
  assert.deepEqual(JSON.parse(listed.markets[0].details.value_chain_json), valueChain);
  assert.deepEqual(JSON.parse(listed.markets[0].details.niches_json), niches);
});
