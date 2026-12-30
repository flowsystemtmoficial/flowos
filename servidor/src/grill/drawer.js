// Gaveta do caixa: só dinheiro vivo entra no saldo. Pix e cartão aparecem na conferência por forma.

const cents = (value) => Math.round(value * 100) / 100;

/** Sem tipo nem nome (vendas antigas do balcão) conta como dinheiro. */
export function isCashPayment({ paymentType, paymentMethodName } = {}) {
  const type = String(paymentType ?? '').trim().toLowerCase();
  if (type) return type === 'cash';
  const name = String(paymentMethodName ?? '').trim().toLowerCase();
  return !name || name === 'dinheiro';
}

/** Parte em dinheiro de uma venda. `payments`: linhas da venda dividida (camelCase ou colunas do banco). */
export function cashPortion(sale, payments = []) {
  if (payments.length > 0) {
    return cents(payments
      .filter((p) => !(p.isOnCredit ?? p.is_on_credit) && isCashPayment({
        paymentType: p.paymentType ?? p.payment_type,
        paymentMethodName: p.paymentMethodName ?? p.payment_method_name,
      }))
      .reduce((sum, p) => sum + Number(p.amount), 0));
  }
  if (sale.isOnCredit ?? sale.is_on_credit) return 0;
  const cash = isCashPayment({
    paymentType: sale.paymentType ?? sale.payment_type,
    paymentMethodName: sale.paymentMethodName ?? sale.payment_method_name,
  });
  return cash ? cents(Number(sale.total) || 0) : 0;
}
