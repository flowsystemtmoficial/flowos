import test from 'node:test';
import assert from 'node:assert/strict';
import {
  buildDeliverySearch,
  canTransitionDeliveryStatus,
  normalizeDeliveryCreate,
  normalizeDeliveryScope,
  normalizeDeliveryStatus,
  normalizeDeliveryType,
  resolveDeliveryPayment,
  buildCustomerHistoryFilter,
  DEFAULT_SALES_CHANNELS,
  normalizeSalesChannelName,
  saleModalityFor,
  statusesForScope,
} from '../src/grill/delivery_rules.js';

const COMANDA = '3f8a1c52-9d4e-4b7a-8c11-2a6f0d9e5b34';

test('tipo e escopo ausentes usam o padrão dos apps antigos', () => {
  assert.equal(normalizeDeliveryType(undefined), 'delivery');
  assert.equal(normalizeDeliveryType(' Balcao '), 'balcao');
  assert.equal(normalizeDeliveryScope(undefined), 'ativos');
  assert.equal(normalizeDeliveryScope('Cancelados'), 'cancelados');
});

test('tipo, escopo e status desconhecidos são recusados', () => {
  assert.throws(() => normalizeDeliveryType('drive-thru'));
  assert.throws(() => normalizeDeliveryScope('todos'));
  assert.throws(() => normalizeDeliveryStatus('voando'));
  assert.throws(() => normalizeDeliveryStatus(undefined));
});

test('escopos mapeiam para os statuses certos', () => {
  assert.deepEqual(statusesForScope('ativos'), ['preparando', 'pronto', 'saiu']);
  assert.deepEqual(statusesForScope('entregues'), ['entregue']);
  assert.deepEqual(statusesForScope('cancelados'), ['cancelado']);
  assert.deepEqual(statusesForScope(undefined), ['preparando', 'pronto', 'saiu']);
});

test('transições: avança, pula etapa e volta; final não muda', () => {
  assert.equal(canTransitionDeliveryStatus('preparando', 'pronto'), true);
  assert.equal(canTransitionDeliveryStatus('preparando', 'entregue'), true);
  assert.equal(canTransitionDeliveryStatus('saiu', 'pronto'), true);
  assert.equal(canTransitionDeliveryStatus('pronto', 'cancelado'), true);
  assert.equal(canTransitionDeliveryStatus('entregue', 'cancelado'), false);
  assert.equal(canTransitionDeliveryStatus('cancelado', 'preparando'), false);
  // reenvio da mesma mudança é idempotente, mesmo em status final
  assert.equal(canTransitionDeliveryStatus('entregue', 'entregue'), true);
});

test('status legado desconhecido no banco não trava o pedido', () => {
  assert.equal(canTransitionDeliveryStatus('pendente', 'preparando'), true);
  assert.throws(() => canTransitionDeliveryStatus('preparando', 'pendente'));
});

test('modalidade da venda segue o tipo do pedido', () => {
  assert.equal(saleModalityFor('delivery'), 'delivery');
  assert.equal(saleModalityFor('balcao'), 'balcao');
  assert.equal(saleModalityFor('ficha'), 'comanda');
  assert.equal(saleModalityFor(undefined), 'delivery');
});

test('busca: vazia vira null; número, telefone e texto geram os parâmetros certos', () => {
  assert.equal(buildDeliverySearch('   '), null);
  assert.equal(buildDeliverySearch(undefined), null);

  assert.deepEqual(buildDeliverySearch('1218'), { text: '%1218%', digits: '%1218%', number: 1218 });
  assert.deepEqual(buildDeliverySearch('(88) 99999-1234'), {
    text: '%(88) 99999-1234%',
    digits: '%88999991234%',
    number: null,
  });
  assert.deepEqual(buildDeliverySearch('Ana'), { text: '%Ana%', digits: null, number: null });
});

test('busca: curinga do LIKE digitado pelo usuário é escapado', () => {
  assert.equal(buildDeliverySearch('50%_x').text, '%50\\%\\_x%');
});

test('busca: termo gigante é cortado', () => {
  assert.equal(buildDeliverySearch('a'.repeat(500)).text.length, 80 + 2);
});

test('criar delivery calcula subtotal, taxa e total', () => {
  const o = normalizeDeliveryCreate({
    customerName: ' Ana ',
    address: 'Rua A, 10',
    customerPhone: '88999991234',
    items: [{ nome: 'X-Bacon', preco: 20.5, qtd: 2 }, { nome: 'Suco', preco: 6, qtd: 1 }],
    deliveryFee: 5,
  });
  assert.equal(o.orderType, 'delivery');
  assert.equal(o.customerName, 'Ana');
  assert.equal(o.subtotal, 47);
  assert.equal(o.deliveryFee, 5);
  assert.equal(o.total, 52);
});

test('acréscimo e desconto entram no total e a observação de entrega é guardada', () => {
  const o = normalizeDeliveryCreate({
    customerName: 'Ana',
    address: 'Rua A',
    items: [{ nome: 'X-Bacon', preco: 50, qtd: 2 }],
    deliveryFee: 8,
    surcharge: 2.5,
    discount: 10,
    deliveryNotes: '  Portão azul  ',
  });
  assert.equal(o.surcharge, 2.5);
  assert.equal(o.discount, 10);
  assert.equal(o.total, 100.5);
  assert.equal(o.deliveryNotes, 'Portão azul');
  assert.throws(() => normalizeDeliveryCreate({
    customerName: 'Ana', address: 'Rua A', items: [{ nome: 'A', preco: 10, qtd: 1 }], discount: 11,
  }), /desconto/i);
  assert.throws(() => normalizeDeliveryCreate({
    customerName: 'Ana', address: 'Rua A', items: [{ nome: 'A', preco: 10, qtd: 1 }], surcharge: -1,
  }));
  assert.throws(() => normalizeDeliveryCreate({
    customerName: 'Ana', address: 'Rua A', items: [{ nome: 'A', preco: 10, qtd: 1 }],
    discount: 5, changeFor: 4,
  }), /troco/i);
});

test('delivery exige cliente e endereço', () => {
  assert.throws(() => normalizeDeliveryCreate({ address: 'Rua A' }), /cliente/i);
  assert.throws(() => normalizeDeliveryCreate({ customerName: 'Ana' }), /endereço/i);
});

test('balcão aceita venda sem cliente, sem endereço e ignora taxa de entrega', () => {
  const o = normalizeDeliveryCreate({
    orderType: 'balcao',
    address: 'ignorado',
    deliveryFee: 9,
    items: [{ nome: 'Água', preco: 4, qtd: 1 }],
  });
  assert.equal(o.customerName, 'Balcão');
  assert.equal(o.address, null);
  assert.equal(o.deliveryFee, 0);
  assert.equal(o.total, 4);
});

test('ficha exige comanda válida', () => {
  assert.throws(() => normalizeDeliveryCreate({ orderType: 'ficha' }), /ficha/i);
  assert.throws(() => normalizeDeliveryCreate({ orderType: 'ficha', comandaId: 'abc' }), /inválida/i);
  const o = normalizeDeliveryCreate({ orderType: 'ficha', comandaId: COMANDA, items: [] });
  assert.equal(o.comandaId, COMANDA);
  assert.equal(o.total, 0);
});

test('itens e taxa inválidos são recusados', () => {
  const base = { customerName: 'Ana', address: 'Rua A' };
  assert.throws(() => normalizeDeliveryCreate({ ...base, items: 'x' }));
  assert.throws(() => normalizeDeliveryCreate({ ...base, items: [{ preco: -1, qtd: 1 }] }));
  assert.throws(() => normalizeDeliveryCreate({ ...base, items: [{ preco: 1, qtd: 0 }] }));
  assert.throws(() => normalizeDeliveryCreate({ ...base, deliveryFee: -3 }));
  assert.throws(() => normalizeDeliveryCreate({ ...base, deliveryFee: 'abc' }));
});

test('payload do app Flutter (sem orderType, itens e taxa) continua válido', () => {
  const o = normalizeDeliveryCreate({
    localOrderId: 'x',
    customerName: 'Bia',
    customerPhone: '88',
    address: 'Rua B',
    items: [{ id: 'i1', nome: 'Pizza', preco: 40, qtd: 1 }],
    deliveryFee: 0,
  });
  assert.equal(o.orderType, 'delivery');
  assert.equal(o.total, 40);
});

test('forma de pagamento e troco escolhidos no lançamento são normalizados', () => {
  const base = { customerName: 'Ana', address: 'Rua A', items: [{ nome: 'X', preco: 40, qtd: 1 }], deliveryFee: 5 };
  const o = normalizeDeliveryCreate({ ...base, paymentMethodId: ' pm1 ', paymentMethodName: 'Dinheiro', paymentType: 'cash', changeFor: 50 });
  assert.equal(o.paymentMethodId, 'pm1');
  assert.equal(o.paymentMethodName, 'Dinheiro');
  assert.equal(o.paymentType, 'cash');
  assert.equal(o.changeFor, 50);
  const semPagamento = normalizeDeliveryCreate(base);
  assert.equal(semPagamento.paymentMethodId, null);
  assert.equal(semPagamento.changeFor, null);
});

test('troco menor que o total ou inválido é recusado', () => {
  const base = { customerName: 'Ana', address: 'Rua A', items: [{ nome: 'X', preco: 40, qtd: 1 }], deliveryFee: 5 };
  assert.throws(() => normalizeDeliveryCreate({ ...base, changeFor: 44 }), /troco/i);
  assert.throws(() => normalizeDeliveryCreate({ ...base, changeFor: -1 }));
  assert.equal(normalizeDeliveryCreate({ ...base, changeFor: 45 }).changeFor, 45);
  assert.equal(normalizeDeliveryCreate({ ...base, changeFor: '' }).changeFor, null);
});

test('resolveDeliveryPayment: a chamada vence, senão vale o gravado no pedido', () => {
  const order = { payment_method_id: 'pm1', payment_method_name: 'Pix', payment_type: 'pix' };
  assert.deepEqual(resolveDeliveryPayment(order, {}), { paymentMethodId: 'pm1', paymentMethodName: 'Pix', paymentType: 'pix' });
  assert.equal(resolveDeliveryPayment(order, { paymentMethodName: 'Dinheiro', paymentType: 'cash' }).paymentMethodName, 'Dinheiro');
  assert.deepEqual(resolveDeliveryPayment({}, {}), { paymentMethodId: null, paymentMethodName: null, paymentType: null });
});

test('histórico do cliente: exige id ou telefone e limita a quantidade', () => {
  assert.equal(buildCustomerHistoryFilter({}), null);
  assert.equal(buildCustomerHistoryFilter({ phone: '123' }), null);
  assert.deepEqual(buildCustomerHistoryFilter({ customerId: ' c1 ' }), { customerId: 'c1', digits: null, limit: 10 });
  assert.deepEqual(buildCustomerHistoryFilter({ phone: '(88) 99610-5846', limit: 500 }), { customerId: null, digits: '88996105846', limit: 20 });
  assert.equal(buildCustomerHistoryFilter({ customerId: 'c1', limit: 3 }).limit, 3);
});

test('canais de venda: nome normalizado e padrões sem duplicados', () => {
  assert.equal(normalizeSalesChannelName('  Uber   Eats '), 'Uber Eats');
  assert.throws(() => normalizeSalesChannelName('   '), /nome do canal/);
  assert.throws(() => normalizeSalesChannelName('x'.repeat(61)), /até 60/);
  const lower = DEFAULT_SALES_CHANNELS.map((n) => n.toLowerCase());
  assert.equal(new Set(lower).size, lower.length);
  assert.ok(DEFAULT_SALES_CHANNELS.includes('Via telefone'));
});

test('criação aceita canal de venda e número do pedido externo, com tamanhos limitados', () => {
  const base = { orderType: 'balcao', items: [{ nome: 'X', preco: 10, qtd: 1 }] };
  const order = normalizeDeliveryCreate({ ...base, salesChannelId: 'abc', salesChannelName: ' Rappi ', externalOrderNumber: ' 1234 ' });
  assert.equal(order.salesChannelId, 'abc');
  assert.equal(order.salesChannelName, 'Rappi');
  assert.equal(order.externalOrderNumber, '1234');
  const none = normalizeDeliveryCreate(base);
  assert.equal(none.salesChannelName, null);
  assert.equal(normalizeDeliveryCreate({ ...base, externalOrderNumber: '9'.repeat(100) }).externalOrderNumber.length, 40);
});

