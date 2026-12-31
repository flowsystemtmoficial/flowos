// Regras puras do pagamento parcial/dividido de mesa (GrillFlow). Sem banco: fácil de testar.

const EPS = 0.009;

export function roundMoney(value) {
  const n = Number(value);
  if (!Number.isFinite(n)) return 0;
  return Math.round((n + Number.EPSILON) * 100) / 100;
}

/** Divide `total` em `parts` parcelas em centavos; a última absorve a sobra do arredondamento. */
export function splitAmount(total, parts) {
  const n = Math.floor(Number(parts));
  if (!Number.isFinite(n) || n < 1 || n > 99) throw new Error('Informe de 1 a 99 partes.');
  const cents = Math.round(roundMoney(total) * 100);
  const base = Math.floor(cents / n);
  const out = Array.from({ length: n }, () => base);
  out[n - 1] += cents - base * n;
  return out.map((c) => c / 100);
}

export function sumPayments(payments) {
  return roundMoney((payments || []).reduce((s, p) => s + roundMoney(p.amount), 0));
}

/** total = itens + serviço/acréscimo − desconto; saldo = total − pago (nunca negativo). */
export function computeTableBalance({ subtotal, serviceFee = 0, discount = 0, payments = [] }) {
  const total = Math.max(0, roundMoney(roundMoney(subtotal) + roundMoney(serviceFee) - roundMoney(discount)));
  const paid = sumPayments(payments);
  const balance = Math.max(0, roundMoney(total - paid));
  return { total, paid, balance };
}

/** Normaliza o pagamento parcial vindo do app. Lança Error com mensagem em pt-BR se inválido. */
export function normalizeTablePayment(args = {}) {
  const amount = roundMoney(args.amount);
  if (!(amount > 0)) throw new Error('Informe um valor maior que zero.');

  const name = String(args.paymentMethodName || '').trim();
  const type = String(args.paymentType || '').trim();
  if (!name && !type && !args.paymentMethodId) throw new Error('Escolha a forma de pagamento.');

  const allocations = Array.isArray(args.allocations)
    ? args.allocations
        .map((a) => ({
          lineId: a?.lineId ? String(a.lineId) : null,
          name: a?.name ? String(a.name).slice(0, 200) : null,
          amount: roundMoney(a?.amount),
        }))
        .filter((a) => a.amount > 0)
        .slice(0, 200)
    : [];

  const customerId = String(args.customerId || '').trim();

  return {
    ...(customerId && { customerId }),
    paymentMethodId: args.paymentMethodId || null,
    paymentMethodName: name || null,
    paymentType: type || null,
    isOnCredit: Boolean(args.isOnCredit) || type === 'credit_account',
    amount,
    allocations,
  };
}

/** O pagamento parcial nunca pode passar do saldo (não existe troco no registro parcial). */
export function assertPaymentFitsBalance(amount, balance) {
  if (roundMoney(amount) > roundMoney(balance) + EPS) {
    throw new Error(`Valor maior que o saldo da mesa (R$ ${roundMoney(balance).toFixed(2).replace('.', ',')}).`);
  }
}

/**
 * Monta a lista de pagamentos da venda no fechamento.
 * - sem parciais: um pagamento único com o total (comportamento antigo);
 * - com parciais: parciais + pagamento final do saldo restante (exigido se saldo > 0).
 */
export function settleTableClose({ subtotal, serviceFee = 0, discount = 0, partials = [], finalPayment = null }) {
  const { total, paid } = computeTableBalance({ subtotal, serviceFee, discount, payments: partials });
  const asPayment = (p, amount) => ({
    ...(p.customerId && { customerId: p.customerId }),
    ...(p.createdBy && { createdBy: p.createdBy }),
    paymentMethodId: p.paymentMethodId || null,
    paymentMethodName: p.paymentMethodName || null,
    paymentType: p.paymentType || null,
    isOnCredit: Boolean(p.isOnCredit) || p.paymentType === 'credit_account',
    amount: roundMoney(amount),
  });

  const hasFinal = Boolean(
    finalPayment && (finalPayment.paymentMethodId || finalPayment.paymentMethodName || finalPayment.paymentType)
  );

  if (partials.length === 0) {
    return { total, payments: [asPayment(hasFinal ? finalPayment : {}, total)], remaining: total };
  }

  if (paid > total + EPS) {
    throw new Error('Os pagamentos registrados passam do total da conta. Remova ou ajuste um pagamento.');
  }

  const payments = partials.map((p) => asPayment(p, p.amount));
  const remaining = roundMoney(total - paid);
  if (remaining > EPS) {
    if (!hasFinal) {
      throw new Error(`Saldo restante de R$ ${remaining.toFixed(2).replace('.', ',')}. Registre o pagamento antes de fechar.`);
    }
    payments.push(asPayment(finalPayment, remaining));
  }
  return { total, payments, remaining };
}

/**
 * O PDV informa quanto viu pago ao fechar. Se outro caixa incluiu ou removeu um pagamento,
 * o fechamento é recusado em vez de encerrar a mesa sem venda. Clientes antigos não enviam o valor.
 */
export function assertExpectedPaid({ expectedPaid, partials = [], total, finalPayment = null }) {
  if (expectedPaid == null) return;
  if (Math.abs(sumPayments(partials) - roundMoney(expectedPaid)) > EPS) {
    throw new Error('Os pagamentos da mesa mudaram. Volte e abra o fechamento de novo.');
  }
  const type = finalPayment?.paymentType;
  const pays = Boolean(
    finalPayment && type !== 'courtesy' && (finalPayment.paymentMethodId || finalPayment.paymentMethodName || type)
  );
  // Sem pagamento algum só fecha conta zerada (cortesia).
  if (partials.length === 0 && !pays && roundMoney(total) > EPS) {
    throw new Error(`Saldo restante de R$ ${roundMoney(total).toFixed(2).replace('.', ',')}. Registre o pagamento antes de fechar.`);
  }
}

/** Quem já autorizou este mesmo desconto num pagamento parcial da mesa (ou null). */
export function approvedDiscount(partials, discount) {
  const value = roundMoney(discount);
  if (!(value > 0)) return null;
  const row = [...(partials || [])].reverse()
    .find((p) => p.discountBy && Math.abs(roundMoney(p.discount) - value) <= EPS);
  return row ? { by: row.discountBy, reason: row.discountReason || null } : null;
}

/** Rótulo da venda no resumo: forma única ou "Múltiplos". */
export function salePaymentLabel(payments) {
  if (!payments || payments.length === 0) return { name: null, type: null, id: null };
  if (payments.length === 1) {
    const p = payments[0];
    return { name: p.paymentMethodName, type: p.paymentType, id: p.paymentMethodId };
  }
  const first = payments[0];
  const same = payments.every(
    (p) => p.paymentMethodName === first.paymentMethodName && p.paymentType === first.paymentType
  );
  return same
    ? { name: first.paymentMethodName, type: first.paymentType, id: first.paymentMethodId }
    : { name: 'Múltiplos', type: 'multiple', id: null };
}
