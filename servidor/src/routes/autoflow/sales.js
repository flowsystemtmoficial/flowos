// Clientes, vendas e parcelas.
import { autoPool } from '../../db_auto.js';
import {
  buildInstallmentDrafts, buildDueDateCascade, deriveStatus, saleSummary, todayBrazil, isIsoDate, roundMoney, installmentLabel,
} from '../../autoflow/rules.js';
import {
  autoRow, adminOf, findOwned, buildSet, page, pageArgs, withTx, ruleError,
} from './helpers.js';
import { listInstallments, installmentRow, saleRow } from './queries_common.js';

const CLIENT_NOT_FOUND = 'Cliente não encontrado.';
const VEHICLE_NOT_FOUND = 'Veículo não encontrado.';
const SALE_NOT_FOUND = 'Contrato não encontrado.';
const INSTALLMENT_NOT_FOUND = 'Parcela não encontrada.';
const CLIENT_COLUMNS = { name: 'name', email: 'email', phone: 'phone', cpf: 'cpf', notes: 'notes', type: 'type' };
const CLIENT_TYPES = ['buyer', 'seller', 'tenant', 'landlord'];
const PAYMENT_METHODS = ['pix', 'credit_card', 'debit_card', 'cash', 'bank_transfer', 'other'];

const SALE_SELECT = `SELECT s.*, c.name AS client_name, c.phone AS client_phone,
    v.name AS vehicle_name, v.plate_or_chassis AS vehicle_plate
  FROM auto_vehicle_sales s
  JOIN auto_clients c ON c.id = s.client_id
  LEFT JOIN auto_vehicles v ON v.id = s.vehicle_id`;

async function withSummaries(req, agencyId, sales) {
  if (sales.length === 0) return [];
  const rows = await listInstallments(agencyId, 'i.sale_id = ANY($2)', [sales.map((s) => s.id)]);
  const today = todayBrazil();
  const mapped = rows.map(installmentRow(req, today));
  return sales.map((sale) => saleRow(sale, saleSummary(mapped.filter((i) => i.saleId === sale.id), today)));
}

async function insertClient(db, agencyId, args) {
  const name = String(args.name || '').trim();
  if (!name) throw ruleError('Nome do cliente é obrigatório.');
  const res = await db.query(
    `INSERT INTO auto_clients (agency_id, name, email, phone, cpf, notes, type) VALUES ($1,$2,$3,$4,$5,$6,$7) RETURNING *`,
    [agencyId, name, args.email || null, args.phone || null, args.cpf || null, args.notes || null,
      CLIENT_TYPES.includes(args.type) ? args.type : 'buyer']
  );
  return res.rows[0];
}

export async function refreshSaleCompletion(db, saleId) {
  const res = await db.query(
    "SELECT status FROM auto_vehicle_installments WHERE sale_id = $1 AND status <> 'cancelled'",
    [saleId]
  );
  const hasOpen = res.rows.some((r) => r.status !== 'paid');
  const status = res.rows.length > 0 && !hasOpen ? 'completed' : hasOpen ? 'active' : null;
  if (!status) return;
  await db.query(
    "UPDATE auto_vehicle_sales SET status = $1, updated_at = NOW() WHERE id = $2 AND status <> 'cancelled' AND status <> $1",
    [status, saleId]
  );
}

const toInstallment = (row) => ({
  id: row.id,
  installmentNumber: row.installment_number,
  dueDate: row.due_date,
  expectedAmount: row.expected_amount,
  paidAmount: row.paid_amount,
  status: row.status,
});

async function insertInstallment(db, sale, draft, today) {
  await db.query(
    `INSERT INTO auto_vehicle_installments (sale_id, agency_id, vehicle_id, client_id, installment_number, due_date, expected_amount, status)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`,
    [sale.id, sale.agency_id, sale.vehicle_id, sale.client_id, draft.installmentNumber, draft.dueDate,
      draft.expectedAmount, deriveStatus({ status: 'pending', dueDate: draft.dueDate }, today)]
  );
}

async function assertNoActiveSale(db, vehicleId, exceptSaleId = null) {
  const res = await db.query(
    "SELECT id FROM auto_vehicle_sales WHERE vehicle_id = $1 AND status = 'active' AND ($2::uuid IS NULL OR id <> $2)",
    [vehicleId, exceptSaleId]
  );
  if (res.rows.length > 0) throw ruleError('Este veículo já possui uma venda ativa.');
}

export const salesQueries = {
  'clients:list': async (req) => {
    const agencyId = await adminOf(req);
    const res = await autoPool.query('SELECT * FROM auto_clients WHERE agency_id = $1 ORDER BY name ASC', [agencyId]);
    return res.rows.map(autoRow);
  },

  'clients:get': async (req, args) => {
    const agencyId = await adminOf(req);
    return autoRow(await findOwned(autoPool, 'auto_clients', args.id, agencyId, CLIENT_NOT_FOUND));
  },

  'autoflow:clients': async (req, args) => {
    const agencyId = await adminOf(req);
    const { limit, offset } = pageArgs(args);
    const params = [agencyId, todayBrazil()];
    let search = '';
    if (args?.search) {
      params.push(`%${String(args.search).replace(/[\\%_]/g, '\\$&')}%`);
      search = ' AND (c.name ILIKE $3 OR c.email ILIKE $3 OR c.phone ILIKE $3)';
    }
    params.push(limit + 1, offset);
    const res = await autoPool.query(
      `SELECT c.*, EXISTS (
          SELECT 1 FROM auto_vehicle_installments i
          WHERE i.client_id = c.id AND i.status IN ('pending', 'overdue') AND i.due_date < $2::date
        ) AS has_overdue
       FROM auto_clients c WHERE c.agency_id = $1${search}
       ORDER BY c.name, c.id LIMIT $${params.length - 1} OFFSET $${params.length}`,
      params
    );
    return page(res.rows.map(autoRow), limit);
  },

  'autoflow:client': async (req, args) => {
    const agencyId = await adminOf(req);
    const client = await findOwned(autoPool, 'auto_clients', args.id, agencyId, CLIENT_NOT_FOUND);
    const today = todayBrazil();
    const installments = (await listInstallments(agencyId, 'i.client_id = $2', [client.id], 'ORDER BY i.due_date, i.installment_number'))
      .map(installmentRow(req, today))
      .filter((i) => i.status !== 'cancelled');
    const sales = await autoPool.query(
      `${SALE_SELECT} WHERE s.client_id = $1 AND s.agency_id = $2 AND s.status <> 'cancelled' ORDER BY s.created_at DESC`,
      [client.id, agencyId]
    );
    return {
      client: autoRow(client),
      summary: saleSummary(installments, today),
      sales: await withSummaries(req, agencyId, sales.rows),
      installments,
    };
  },

  'vehicleSales:list': async (req) => {
    const agencyId = await adminOf(req);
    const res = await autoPool.query(`${SALE_SELECT} WHERE s.agency_id = $1 ORDER BY s.created_at DESC`, [agencyId]);
    return withSummaries(req, agencyId, res.rows);
  },

  'vehicleSales:get': async (req, args) => {
    const agencyId = await adminOf(req);
    return autoRow(await findOwned(autoPool, 'auto_vehicle_sales', args.id, agencyId, SALE_NOT_FOUND));
  },

  'autoflow:sales': async (req, args) => {
    const agencyId = await adminOf(req);
    const { limit, offset } = pageArgs(args);
    const status = ['active', 'completed', 'cancelled'].includes(args?.status) ? args.status : null;
    const res = await autoPool.query(
      `${SALE_SELECT} WHERE s.agency_id = $1 AND ($2::text IS NULL OR s.status = $2)
       ORDER BY s.created_at DESC, s.id LIMIT $3 OFFSET $4`,
      [agencyId, status, limit + 1, offset]
    );
    const result = page(res.rows, limit);
    return { ...result, items: await withSummaries(req, agencyId, result.items) };
  },

  'vehicleInstallments:listBySale': async (req, args) => {
    const agencyId = await adminOf(req);
    const rows = await listInstallments(agencyId, 'i.sale_id = $2', [args.saleId]);
    return rows.map(installmentRow(req, todayBrazil()));
  },

  'vehicleInstallments:list': async (req, args) => {
    const agencyId = await adminOf(req);
    const rows = await listInstallments(agencyId, 'TRUE', [], 'ORDER BY i.due_date');
    const mapped = rows.map(installmentRow(req, todayBrazil()));
    return args?.status ? mapped.filter((i) => i.status === args.status) : mapped;
  },

  // Financeiro > Parcelas. status: pending | overdue | paid; dueMonth: AAAA-MM.
  'autoflow:installments': async (req, args) => {
    const agencyId = await adminOf(req);
    const { limit, offset } = pageArgs(args);
    const today = todayBrazil();
    const params = [];
    const conditions = ["i.status <> 'cancelled'"];
    const add = (value) => { params.push(value); return `$${params.length + 1}`; };
    if (args?.status === 'paid') conditions.push("i.status = 'paid'");
    if (args?.status === 'pending') conditions.push(`i.status <> 'paid' AND i.due_date >= ${add(today)}::date`);
    if (args?.status === 'overdue') conditions.push(`i.status <> 'paid' AND i.due_date < ${add(today)}::date`);
    if (/^\d{4}-\d{2}$/.test(args?.dueMonth || '')) conditions.push(`to_char(i.due_date, 'YYYY-MM') = ${add(args.dueMonth)}`);
    const limitParam = add(limit + 1);
    const offsetParam = add(offset);
    const rows = await listInstallments(agencyId, conditions.join(' AND '), params,
      `ORDER BY i.due_date DESC, i.id LIMIT ${limitParam} OFFSET ${offsetParam}`);
    return page(rows.map(installmentRow(req, today)), limit);
  },
};

export const salesMutations = {
  'clients:create': async (req, args) => {
    const agencyId = await adminOf(req);
    return autoRow(await insertClient(autoPool, agencyId, args));
  },

  'clients:update': async (req, args) => {
    const agencyId = await adminOf(req);
    if (args.name !== undefined && !String(args.name).trim()) throw ruleError('Nome do cliente é obrigatório.');
    if (args.type !== undefined && !CLIENT_TYPES.includes(args.type)) throw ruleError('Tipo de cliente inválido.');
    const { sets, params } = buildSet(args, CLIENT_COLUMNS);
    if (sets.length === 0) return { updated: false };
    params.push(args.id, agencyId);
    const res = await autoPool.query(
      `UPDATE auto_clients SET ${sets.join(', ')}, updated_at = NOW()
       WHERE id = $${params.length - 1} AND agency_id = $${params.length} RETURNING *`,
      params
    );
    return autoRow(res.rows[0]);
  },

  // Exclui o cliente com contratos, parcelas e cobranças; libera os veículos.
  'clients:remove': async (req, args) => {
    const agencyId = await adminOf(req);
    await withTx(async (db) => {
      await findOwned(db, 'auto_clients', args.id, agencyId, CLIENT_NOT_FOUND, true);
      await db.query(
        `UPDATE auto_vehicles v SET status = 'stock', sale_price = NULL, sale_date = NULL, updated_at = NOW()
         WHERE v.agency_id = $2
           AND v.id IN (SELECT vehicle_id FROM auto_vehicle_sales WHERE client_id = $1 AND status <> 'cancelled')
           AND NOT EXISTS (SELECT 1 FROM auto_vehicle_sales o
                           WHERE o.vehicle_id = v.id AND o.client_id <> $1 AND o.status <> 'cancelled')`,
        [args.id, agencyId]
      );
      await db.query('DELETE FROM auto_vehicle_sales WHERE client_id = $1 AND agency_id = $2', [args.id, agencyId]);
      await db.query('DELETE FROM auto_clients WHERE id = $1 AND agency_id = $2', [args.id, agencyId]);
    });
    return { removed: true };
  },

  'vehicleSales:create': async (req, args) => {
    const agencyId = await adminOf(req);
    const today = todayBrazil();
    const saleDate = isIsoDate(args.saleDate) ? args.saleDate : today;
    const totalAmount = Number(args.totalAmount);
    const downPayment = Number(args.downPayment || 0);
    const installmentCount = Number(args.installmentCount ?? 1);
    const drafts = buildInstallmentDrafts({
      totalAmount,
      downPayment,
      installmentCount,
      firstDueDate: args.firstDueDate,
      saleDate,
      installmentAmounts: args.installmentAmounts?.map(Number),
    });

    const sale = await withTx(async (db) => {
      await findOwned(db, 'auto_vehicles', args.vehicleId, agencyId, VEHICLE_NOT_FOUND, true);
      await assertNoActiveSale(db, args.vehicleId);
      const client = args.clientId
        ? await findOwned(db, 'auto_clients', args.clientId, agencyId, CLIENT_NOT_FOUND)
        : await insertClient(db, agencyId, args.newClient || {});
      const res = await db.query(
        `INSERT INTO auto_vehicle_sales (agency_id, vehicle_id, client_id, total_amount, down_payment, installment_count, first_due_date, notes, sale_date)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9) RETURNING *`,
        [agencyId, args.vehicleId, client.id, totalAmount, downPayment, installmentCount,
          args.firstDueDate || saleDate, args.notes || null, saleDate]
      );
      for (const draft of drafts) await insertInstallment(db, res.rows[0], draft, today);
      if (args.markVehicleSold !== false) {
        await db.query(
          "UPDATE auto_vehicles SET status = 'sold', sale_price = $1, sale_date = $2, updated_at = NOW() WHERE id = $3",
          [totalAmount, saleDate, args.vehicleId]
        );
      }
      return res.rows[0];
    });
    return autoRow(sale);
  },

  'vehicleSales:cancel': async (req, args) => {
    const agencyId = await adminOf(req);
    await withTx(async (db) => {
      const sale = await findOwned(db, 'auto_vehicle_sales', args.id, agencyId, SALE_NOT_FOUND, true);
      await db.query("UPDATE auto_vehicle_sales SET status = 'cancelled', updated_at = NOW() WHERE id = $1", [sale.id]);
      await db.query(
        "UPDATE auto_vehicle_installments SET status = 'cancelled', updated_at = NOW() WHERE sale_id = $1 AND status IN ('pending', 'overdue')",
        [sale.id]
      );
      await db.query(
        "UPDATE auto_vehicles SET status = 'stock', sale_price = NULL, sale_date = NULL, updated_at = NOW() WHERE id = $1",
        [sale.vehicle_id]
      );
    });
    return { cancelled: true };
  },

  // Renegocia o total, a entrada e as parcelas em aberto. Parcelas pagas não mudam.
  'autoflow:saleTerms': async (req, args) => {
    const agencyId = await adminOf(req);
    const totalAmount = Number(args.totalAmount);
    const downPayment = Number(args.downPayment || 0);
    if (!(totalAmount > 0)) throw ruleError('Valor total deve ser maior que zero.');
    if (downPayment < 0 || downPayment > totalAmount) throw ruleError('Entrada inválida.');
    const unpaid = (args.installments || []).map((i) => ({
      installmentNumber: Number(i.installmentNumber),
      expectedAmount: Number(i.expectedAmount),
      dueDate: i.dueDate,
    }));
    if (unpaid.some((i) => !(i.expectedAmount > 0) || !isIsoDate(i.dueDate) || !(i.installmentNumber > 0))) {
      throw ruleError('Cada parcela precisa de vencimento e valor maior que zero.');
    }
    if (new Set(unpaid.map((i) => i.installmentNumber)).size !== unpaid.length) throw ruleError('Há parcelas repetidas.');

    await withTx(async (db) => {
      const sale = await findOwned(db, 'auto_vehicle_sales', args.saleId, agencyId, SALE_NOT_FOUND, true);
      const res = await db.query('SELECT * FROM auto_vehicle_installments WHERE sale_id = $1', [sale.id]);
      const existing = res.rows.map(toInstallment);
      const paid = existing.filter((i) => i.status === 'paid');
      const paidNumbers = new Set(paid.map((i) => i.installmentNumber));

      const drafts = unpaid.filter((i) => !paidNumbers.has(i.installmentNumber));
      if (downPayment > 0 && !paidNumbers.has(0)) {
        drafts.push({ installmentNumber: 0, dueDate: sale.sale_date, expectedAmount: downPayment });
      }
      const paidEntry = paid.find((i) => i.installmentNumber === 0);
      if (paidEntry && Math.abs(paidEntry.expectedAmount - downPayment) > 0.01) {
        throw ruleError('A entrada já foi paga e não pode ser alterada.');
      }
      const sum = roundMoney([...paid, ...drafts].reduce((s, i) => s + i.expectedAmount, 0));
      if (Math.abs(sum - totalAmount) > 0.01) throw ruleError('A soma das parcelas deve ser igual ao valor total da venda.');

      const today = todayBrazil();
      for (const draft of drafts) {
        const current = existing.find((i) => i.installmentNumber === draft.installmentNumber && i.status !== 'cancelled')
          || existing.find((i) => i.installmentNumber === draft.installmentNumber);
        if (!current) {
          await insertInstallment(db, sale, draft, today);
          continue;
        }
        await db.query(
          'UPDATE auto_vehicle_installments SET expected_amount = $1, due_date = $2, status = $3, updated_at = NOW() WHERE id = $4',
          [draft.expectedAmount, draft.dueDate, deriveStatus({ status: 'pending', dueDate: draft.dueDate }, today), current.id]
        );
      }
      const kept = new Set(drafts.map((i) => i.installmentNumber));
      for (const item of existing) {
        if (item.status === 'paid' || item.status === 'cancelled' || kept.has(item.installmentNumber)) continue;
        await db.query("UPDATE auto_vehicle_installments SET status = 'cancelled', updated_at = NOW() WHERE id = $1", [item.id]);
      }

      const count = Math.max(0, ...paid.map((i) => i.installmentNumber), ...unpaid.map((i) => i.installmentNumber));
      const first = drafts.find((i) => i.installmentNumber === 1)?.dueDate || sale.first_due_date;
      await db.query(
        `UPDATE auto_vehicle_sales SET total_amount = $1, down_payment = $2, installment_count = $3, first_due_date = $4,
           status = 'active', updated_at = NOW() WHERE id = $5`,
        [totalAmount, downPayment, count, first, sale.id]
      );
      await db.query('UPDATE auto_vehicles SET sale_price = $1, updated_at = NOW() WHERE id = $2 AND agency_id = $3',
        [totalAmount, sale.vehicle_id, agencyId]);
      await refreshSaleCompletion(db, sale.id);
    });
    return { updated: true };
  },

  'autoflow:reassignSaleClient': async (req, args) => {
    const agencyId = await adminOf(req);
    await withTx(async (db) => {
      const sale = await findOwned(db, 'auto_vehicle_sales', args.saleId, agencyId, SALE_NOT_FOUND, true);
      if (sale.status === 'cancelled') throw ruleError('Não é possível vincular um contrato cancelado.');
      await findOwned(db, 'auto_clients', args.clientId, agencyId, CLIENT_NOT_FOUND);
      await db.query('UPDATE auto_vehicle_sales SET client_id = $1, updated_at = NOW() WHERE id = $2', [args.clientId, sale.id]);
      await db.query('UPDATE auto_vehicle_installments SET client_id = $1, updated_at = NOW() WHERE sale_id = $2', [args.clientId, sale.id]);
    });
    return { updated: true };
  },

  // Liga um contrato cujo veículo foi excluído a outro veículo.
  'autoflow:relinkVehicle': async (req, args) => {
    const agencyId = await adminOf(req);
    await withTx(async (db) => {
      const sale = await findOwned(db, 'auto_vehicle_sales', args.saleId, agencyId, SALE_NOT_FOUND, true);
      if (sale.status === 'cancelled') throw ruleError('Não é possível vincular veículo a um contrato cancelado.');
      const old = sale.vehicle_id
        ? await db.query('SELECT 1 FROM auto_vehicles WHERE id = $1', [sale.vehicle_id])
        : { rows: [] };
      if (old.rows.length > 0) throw ruleError('Este contrato já possui um veículo vinculado.');
      await findOwned(db, 'auto_vehicles', args.vehicleId, agencyId, VEHICLE_NOT_FOUND, true);
      await assertNoActiveSale(db, args.vehicleId, sale.id);
      await db.query('UPDATE auto_vehicle_sales SET vehicle_id = $1, updated_at = NOW() WHERE id = $2', [args.vehicleId, sale.id]);
      await db.query('UPDATE auto_vehicle_installments SET vehicle_id = $1, updated_at = NOW() WHERE sale_id = $2', [args.vehicleId, sale.id]);
      if (sale.status === 'active') {
        await db.query(
          "UPDATE auto_vehicles SET status = 'sold', sale_price = $1, sale_date = $2, updated_at = NOW() WHERE id = $3",
          [sale.total_amount, sale.sale_date, args.vehicleId]
        );
      }
    });
    return { updated: true };
  },

  'vehicleInstallments:markPaid': async (req, args) => {
    const agencyId = await adminOf(req);
    const row = await withTx(async (db) => {
      const current = await findOwned(db, 'auto_vehicle_installments', args.id, agencyId, INSTALLMENT_NOT_FOUND, true);
      if (current.status === 'paid') throw ruleError('Esta parcela já foi paga.');
      if (current.status === 'cancelled') throw ruleError('Esta parcela foi cancelada.');
      const amount = args.paidAmount == null ? current.expected_amount : Number(args.paidAmount);
      if (!(amount > 0)) throw ruleError('Valor pago deve ser maior que zero.');
      const res = await db.query(
        `UPDATE auto_vehicle_installments SET status = 'paid', paid_amount = $1, payment_method = $2,
           payment_proof_storage_id = COALESCE($3, payment_proof_storage_id), notes = COALESCE($4, notes),
           paid_at = COALESCE(($5::date + TIME '12:00') AT TIME ZONE 'America/Sao_Paulo', NOW()), updated_at = NOW()
         WHERE id = $6 RETURNING *`,
        [amount, PAYMENT_METHODS.includes(args.paymentMethod) ? args.paymentMethod : 'other',
          args.paymentProofStorageId || null, args.notes ?? null, isIsoDate(args.paidDate) ? args.paidDate : null, current.id]
      );
      await refreshSaleCompletion(db, current.sale_id);
      return res.rows[0];
    });
    return autoRow(row);
  },

  // Vencimento em cascata: as parcelas seguintes em aberto acompanham.
  'vehicleInstallments:updateDueDate': async (req, args) => {
    const agencyId = await adminOf(req);
    await withTx(async (db) => {
      const current = await findOwned(db, 'auto_vehicle_installments', args.id, agencyId, INSTALLMENT_NOT_FOUND, true);
      const all = await db.query('SELECT * FROM auto_vehicle_installments WHERE sale_id = $1', [current.sale_id]);
      const { updates, updateFirstDueDate } = buildDueDateCascade({
        target: toInstallment(current),
        newDueDate: args.dueDate,
        installments: all.rows.map(toInstallment),
        today: todayBrazil(),
      });
      for (const update of updates) {
        await db.query('UPDATE auto_vehicle_installments SET due_date = $1, status = $2, updated_at = NOW() WHERE id = $3',
          [update.dueDate, update.status, update.id]);
      }
      if (updateFirstDueDate) {
        await db.query('UPDATE auto_vehicle_sales SET first_due_date = $1, updated_at = NOW() WHERE id = $2',
          [args.dueDate, current.sale_id]);
      }
    });
    return { updated: true };
  },

  'autoflow:updateInstallment': async (req, args) => {
    const agencyId = await adminOf(req);
    const current = await findOwned(autoPool, 'auto_vehicle_installments', args.id, agencyId, INSTALLMENT_NOT_FOUND);
    if (current.status === 'paid' || current.status === 'cancelled') {
      throw ruleError(`Não é possível editar ${installmentLabel(current.installment_number).toLowerCase()} já encerrada.`);
    }
    if (args.expectedAmount !== undefined && !(Number(args.expectedAmount) > 0)) {
      throw ruleError('Valor da parcela deve ser maior que zero.');
    }
    const { sets, params } = buildSet(args, { expectedAmount: 'expected_amount', notes: 'notes' });
    if (sets.length === 0) return { updated: false };
    params.push(current.id);
    await autoPool.query(`UPDATE auto_vehicle_installments SET ${sets.join(', ')}, updated_at = NOW() WHERE id = $${params.length}`, params);
    return { updated: true };
  },

  'autoflow:cancelInstallment': async (req, args) => {
    const agencyId = await adminOf(req);
    await withTx(async (db) => {
      const current = await findOwned(db, 'auto_vehicle_installments', args.id, agencyId, INSTALLMENT_NOT_FOUND, true);
      if (current.status === 'paid') throw ruleError('Não é possível excluir uma parcela já paga.');
      if (current.status === 'cancelled') throw ruleError('Esta parcela já foi excluída.');
      await db.query("UPDATE auto_vehicle_installments SET status = 'cancelled', updated_at = NOW() WHERE id = $1", [current.id]);
      await refreshSaleCompletion(db, current.sale_id);
    });
    return { removed: true };
  },

  'autoflow:attachProof': async (req, args) => {
    const agencyId = await adminOf(req);
    const current = await findOwned(autoPool, 'auto_vehicle_installments', args.id, agencyId, INSTALLMENT_NOT_FOUND);
    if (current.status === 'cancelled') throw ruleError('Não é possível anexar comprovante a uma parcela cancelada.');
    await autoPool.query('UPDATE auto_vehicle_installments SET payment_proof_storage_id = $1, updated_at = NOW() WHERE id = $2',
      [args.paymentProofStorageId, current.id]);
    return { updated: true };
  },
};
