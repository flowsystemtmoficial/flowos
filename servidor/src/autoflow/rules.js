// Regras de negócio do AutoFlow (funções puras, sem banco).
// Datas são sempre strings 'AAAA-MM-DD'; meses, 'AAAA-MM'.
// Status de parcela no banco: pending | overdue | paid | cancelled.

export function ruleError(message, statusCode = 400) {
  const err = new Error(message);
  err.statusCode = statusCode;
  return err;
}

export function todayBrazil(now = new Date()) {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: 'America/Sao_Paulo', year: 'numeric', month: '2-digit', day: '2-digit',
  }).format(now);
}

export function isIsoDate(value) {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(String(value || ''))) return false;
  const d = new Date(`${value}T00:00:00Z`);
  return !Number.isNaN(d.getTime()) && d.toISOString().slice(0, 10) === value;
}

export const roundMoney = (value) => Math.round(value * 100) / 100;

// Soma meses mantendo o dia; se o mês não tiver o dia (31/01 + 1), usa o último.
export function addMonths(isoDate, months) {
  const [year, month, day] = isoDate.split('-').map(Number);
  const lastDay = new Date(Date.UTC(year, month + months, 0)).getUTCDate();
  return new Date(Date.UTC(year, month - 1 + months, Math.min(day, lastDay))).toISOString().slice(0, 10);
}

export function shiftMonth(monthKey, delta) {
  return addMonths(`${monthKey}-01`, delta).slice(0, 7);
}

const MONTH_LABELS = ['Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun', 'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez'];
export const monthLabel = (monthKey) => MONTH_LABELS[Number(monthKey.slice(5, 7)) - 1];

export const installmentLabel = (number) => (number === 0 ? 'Entrada' : `Parcela ${number}`);

export function deriveStatus(installment, today) {
  if (installment.status === 'paid' || installment.status === 'cancelled') return installment.status;
  return installment.dueDate < today ? 'overdue' : 'pending';
}

export function buildInstallmentDrafts({ totalAmount, downPayment = 0, installmentCount, firstDueDate, saleDate, installmentAmounts }) {
  if (!(totalAmount > 0)) throw ruleError('Valor total deve ser maior que zero.');
  if (downPayment < 0) throw ruleError('Entrada não pode ser negativa.');
  if (downPayment > totalAmount) throw ruleError('Entrada não pode ser maior que o valor total.');
  if (!Number.isInteger(installmentCount) || installmentCount < 0 || installmentCount > 360) {
    throw ruleError('Número de parcelas inválido.');
  }
  const remaining = roundMoney(totalAmount - downPayment);
  if (installmentCount === 0 && remaining > 0) {
    throw ruleError('Informe o número de parcelas ou registre a entrada como valor total.');
  }
  if (installmentCount > 0 && !isIsoDate(firstDueDate)) throw ruleError('Vencimento da 1ª parcela inválido.');

  const drafts = [];
  if (downPayment > 0) drafts.push({ installmentNumber: 0, dueDate: saleDate, expectedAmount: downPayment });

  let amounts = installmentAmounts;
  if (amounts) {
    if (amounts.length !== installmentCount) throw ruleError('Quantidade de valores de parcela não confere.');
    if (amounts.some((a) => !(a > 0))) throw ruleError('Cada parcela deve ter valor maior que zero.');
    if (Math.abs(amounts.reduce((s, a) => s + a, 0) - remaining) > 0.01) {
      throw ruleError('A soma das parcelas deve ser igual ao saldo restante.');
    }
  } else if (installmentCount > 0) {
    const base = Math.floor((remaining / installmentCount) * 100) / 100;
    amounts = Array.from({ length: installmentCount }, (_, i) =>
      i === installmentCount - 1 ? roundMoney(remaining - base * (installmentCount - 1)) : base);
  }

  for (let i = 0; i < installmentCount; i++) {
    drafts.push({ installmentNumber: i + 1, dueDate: addMonths(firstDueDate, i), expectedAmount: amounts[i] });
  }
  if (drafts.length === 0) throw ruleError('Não foi possível gerar parcelas para esta venda.');
  return drafts;
}

// Mudar o vencimento de uma parcela arrasta as seguintes em aberto, mês a mês.
export function buildDueDateCascade({ target, newDueDate, installments, today }) {
  if (!isIsoDate(newDueDate)) throw ruleError('Data de vencimento inválida.');
  if (target.status === 'cancelled') throw ruleError('Não é possível editar esta parcela.');
  if (target.installmentNumber === 0) {
    return { updates: [{ id: target.id, dueDate: newDueDate, status: target.status }], updateFirstDueDate: false };
  }
  const updates = [];
  if (target.status === 'paid') updates.push({ id: target.id, dueDate: newDueDate, status: 'paid' });
  for (const item of installments) {
    if (item.installmentNumber < target.installmentNumber) continue;
    if (item.status === 'paid' || item.status === 'cancelled') continue;
    const dueDate = addMonths(newDueDate, item.installmentNumber - target.installmentNumber);
    updates.push({ id: item.id, dueDate, status: deriveStatus({ status: 'pending', dueDate }, today) });
  }
  if (updates.length === 0) throw ruleError('Nenhuma parcela elegível para atualização.');
  return { updates, updateFirstDueDate: target.installmentNumber === 1 };
}

export function saleSummary(installments, today) {
  const active = installments.filter((i) => i.status !== 'cancelled');
  const totalExpected = roundMoney(active.reduce((s, i) => s + i.expectedAmount, 0));
  const totalPaid = roundMoney(active.reduce((s, i) => s + (i.status === 'paid' ? i.paidAmount : 0), 0));
  const open = active.filter((i) => i.status !== 'paid');
  return {
    totalExpected,
    totalPaid,
    balance: roundMoney(totalExpected - totalPaid),
    pendingCount: open.length,
    overdueCount: open.filter((i) => deriveStatus(i, today) === 'overdue').length,
    progressPercent: totalExpected > 0 ? Math.round((totalPaid / totalExpected) * 100) : 0,
  };
}

export function vehicleFinance({ status, salePrice }, totalCost) {
  if (status !== 'sold' || salePrice == null) return { totalCost, profit: null, marginPercent: null };
  const profit = roundMoney(salePrice - totalCost);
  return { totalCost, profit, marginPercent: salePrice > 0 ? Math.round((profit / salePrice) * 10000) / 100 : null };
}

// Painel da visão geral. vehicles: { status, salePrice, fipeValue, saleDate, totalCost }.
export function dashboardStats(vehicles, today) {
  const current = today.slice(0, 7);
  const history = Array.from({ length: 12 }, (_, i) => {
    const month = shiftMonth(current, i - 11);
    return { month, label: monthLabel(month), profit: 0, soldCount: 0, isCurrent: month === current };
  });
  const byMonth = new Map(history.map((row) => [row.month, row]));
  const stats = { inStock: 0, sold: 0, totalInvested: 0, totalProfit: 0, stockCost: 0, stockFipe: 0 };

  for (const vehicle of vehicles) {
    stats.totalInvested += vehicle.totalCost;
    if (vehicle.status !== 'sold') {
      stats.inStock += 1;
      stats.stockCost += vehicle.totalCost;
      stats.stockFipe += vehicle.fipeValue || 0;
      continue;
    }
    stats.sold += 1;
    const { profit } = vehicleFinance(vehicle, vehicle.totalCost);
    if (profit == null) continue;
    stats.totalProfit += profit;
    const row = byMonth.get(String(vehicle.saleDate || '').slice(0, 7));
    if (row) { row.profit = roundMoney(row.profit + profit); row.soldCount += 1; }
  }
  for (const key of ['totalInvested', 'totalProfit', 'stockCost', 'stockFipe']) stats[key] = roundMoney(stats[key]);
  return { ...stats, monthlyProfit: { history, totalInPeriod: roundMoney(history.reduce((s, r) => s + r.profit, 0)) } };
}

// installments: { status, dueDate, expectedAmount, paidAmount, paidDate }.
export function paymentStats(installments, today) {
  const month = today.slice(0, 7);
  const active = installments.filter((i) => i.status !== 'cancelled');
  const sum = (list, key) => roundMoney(list.reduce((s, i) => s + i[key], 0));
  const overdue = active.filter((i) => deriveStatus(i, today) === 'overdue');
  const due = active.filter((i) => i.status !== 'paid' && i.dueDate.startsWith(month));
  const received = active.filter((i) => i.status === 'paid' && i.paidDate?.startsWith(month));
  return {
    overdueCount: overdue.length,
    overdueAmount: sum(overdue, 'expectedAmount'),
    dueThisMonth: sum(due, 'expectedAmount'),
    dueThisMonthCount: due.length,
    received: sum(received, 'paidAmount'),
    receivedCount: received.length,
  };
}

// A receber nos próximos 12 meses; o que já venceu entra no mês atual.
export function receivablesProjection(installments, today) {
  const current = today.slice(0, 7);
  const history = Array.from({ length: 12 }, (_, i) => {
    const month = shiftMonth(current, i);
    return { month, label: monthLabel(month), amount: 0, count: 0, isCurrent: i === 0 };
  });
  const byMonth = new Map(history.map((row) => [row.month, row]));
  for (const item of installments) {
    if (item.status === 'cancelled' || item.status === 'paid') continue;
    const due = item.dueDate.slice(0, 7);
    const row = byMonth.get(due < current ? current : due);
    if (!row) continue;
    row.amount = roundMoney(row.amount + item.expectedAmount);
    row.count += 1;
  }
  return { history, totalInPeriod: roundMoney(history.reduce((s, r) => s + r.amount, 0)) };
}

// Entradas = parcelas pagas; saídas = custos lançados. costs: { amount, createdDate }.
export function cashFlowReport(installments, costs, today) {
  const current = today.slice(0, 7);
  const history = Array.from({ length: 12 }, (_, i) => {
    const month = shiftMonth(current, i - 11);
    return { month, label: monthLabel(month), inflows: 0, outflows: 0, net: 0, isCurrent: month === current };
  });
  const byMonth = new Map(history.map((row) => [row.month, row]));
  for (const item of installments) {
    const row = item.status === 'paid' && byMonth.get(String(item.paidDate || '').slice(0, 7));
    if (row) row.inflows = roundMoney(row.inflows + item.paidAmount);
  }
  for (const cost of costs) {
    const row = byMonth.get(cost.createdDate.slice(0, 7));
    if (row) row.outflows = roundMoney(row.outflows + cost.amount);
  }
  for (const row of history) row.net = roundMoney(row.inflows - row.outflows);
  const total = (key) => roundMoney(history.reduce((s, r) => s + r[key], 0));
  return { history, totalInflows: total('inflows'), totalOutflows: total('outflows'), totalNet: total('net') };
}

const AGING_BUCKETS = [
  { id: '1-30', label: '1–30 dias', max: 30 },
  { id: '31-60', label: '31–60 dias', max: 60 },
  { id: '61-90', label: '61–90 dias', max: 90 },
  { id: '90+', label: '90+ dias', max: Infinity },
];

export const daysBetween = (from, to) => Math.round((Date.parse(to) - Date.parse(from)) / 86400000);

export function agingReport(installments, today, limit = 50) {
  const overdue = installments
    .filter((i) => deriveStatus(i, today) === 'overdue')
    .map((i) => {
      const daysOverdue = daysBetween(i.dueDate, today);
      return { ...i, status: 'overdue', daysOverdue, bucketId: AGING_BUCKETS.find((b) => daysOverdue <= b.max).id };
    })
    .sort((a, b) => b.daysOverdue - a.daysOverdue);
  const buckets = AGING_BUCKETS.map(({ id, label }) => {
    const rows = overdue.filter((i) => i.bucketId === id);
    return { id, label, count: rows.length, totalAmount: roundMoney(rows.reduce((s, i) => s + i.expectedAmount, 0)) };
  });
  return {
    buckets,
    installments: overdue.slice(0, limit),
    totalOverdue: roundMoney(overdue.reduce((s, i) => s + i.expectedAmount, 0)),
    totalCount: overdue.length,
  };
}

export function whatsappUrl(phone, message) {
  let digits = String(phone || '').replace(/\D/g, '');
  if (digits.length === 10 || digits.length === 11) digits = `55${digits}`;
  if (digits.length < 12) throw ruleError('Telefone inválido para WhatsApp.');
  return `https://wa.me/${digits}${message ? `?text=${encodeURIComponent(message)}` : ''}`;
}

export const formatBrl = (amount) => amount.toLocaleString('pt-BR', { style: 'currency', currency: 'BRL' });
export const formatDatePtBr = (iso) => String(iso || '').split('-').reverse().join('/');

export function chargeMessage({ clientName, installmentNumber, amount, dueDate, checkoutUrl, vehicleName }) {
  const vehicle = vehicleName ? `\nVeículo: ${vehicleName}` : '';
  const link = checkoutUrl ? `\n\nPague com Pix ou cartão pelo link:\n${checkoutUrl}` : '';
  return `Olá, ${clientName}!\n\nLembrete de pagamento: ${installmentLabel(installmentNumber)} no valor de ${formatBrl(amount)}, `
    + `com vencimento em ${formatDatePtBr(dueDate)}.${vehicle}${link}\n\nQualquer dúvida, estou à disposição.`;
}
