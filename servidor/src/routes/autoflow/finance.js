import { autoPool } from '../../db_auto.js';
import {
  todayBrazil, dashboardStats, paymentStats, receivablesProjection, cashFlowReport, agingReport, daysBetween,
} from '../../autoflow/rules.js';
import { agencyOf, adminOf } from './helpers.js';
import { listInstallments, installmentRow } from './queries_common.js';

async function loadInstallments(req, agencyId, today) {
  const rows = await listInstallments(agencyId, "i.status <> 'cancelled'", [], 'ORDER BY i.due_date');
  return rows.map(installmentRow(req, today));
}

async function loadVehicles(agencyId) {
  const res = await autoPool.query(
    `SELECT v.status, v.sale_price AS "salePrice", v.fipe_value AS "fipeValue", v.sale_date AS "saleDate",
       COALESCE((SELECT SUM(amount) FROM auto_vehicle_cost_items c WHERE c.vehicle_id = v.id), 0) AS "totalCost"
     FROM auto_vehicles v WHERE v.agency_id = $1`,
    [agencyId]
  );
  return res.rows;
}

export const financeQueries = {
  // Contadores do Resumo (todos os perfis da revenda).
  'autoflow:summary': async (req) => {
    const agencyId = await agencyOf(req);
    const res = await autoPool.query(
      `SELECT
         (SELECT COUNT(*)::int FROM auto_vehicles WHERE agency_id = $1) AS total,
         (SELECT COUNT(*)::int FROM auto_vehicles WHERE agency_id = $1 AND status = 'stock') AS stock,
         (SELECT COUNT(*)::int FROM auto_vehicles WHERE agency_id = $1 AND status = 'sold') AS sold,
         (SELECT COUNT(*)::int FROM auto_clients WHERE agency_id = $1) AS clients`,
      [agencyId]
    );
    return res.rows[0];
  },

  'autoflow:financeOverview': async (req) => {
    const agencyId = await adminOf(req);
    const today = todayBrazil();
    const [vehicles, installments] = await Promise.all([loadVehicles(agencyId), loadInstallments(req, agencyId, today)]);
    return {
      stats: dashboardStats(vehicles, today),
      payments: paymentStats(installments, today),
      projection: receivablesProjection(installments, today),
    };
  },

  'autoflow:cashFlow': async (req) => {
    const agencyId = await adminOf(req);
    const today = todayBrazil();
    const costs = await autoPool.query(
      `SELECT amount, to_char(created_at AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD') AS "createdDate"
       FROM auto_vehicle_cost_items WHERE agency_id = $1`,
      [agencyId]
    );
    return cashFlowReport(await loadInstallments(req, agencyId, today), costs.rows, today);
  },

  'autoflow:aging': async (req) => {
    const agencyId = await adminOf(req);
    const today = todayBrazil();
    return agingReport(await loadInstallments(req, agencyId, today), today);
  },

  // Formato antigo, mantido para o app já publicado.
  'finance:getDashboard': async (req) => {
    const agencyId = await adminOf(req);
    const today = todayBrazil();
    const vehicles = await loadVehicles(agencyId);
    const installments = await loadInstallments(req, agencyId, today);
    const inStock = vehicles.filter((v) => v.status === 'stock');
    const sold = vehicles.filter((v) => v.status === 'sold');
    const open = installments.filter((i) => i.status !== 'paid');
    const sum = (list, value) => list.reduce((s, i) => s + (value(i) || 0), 0);
    const balance = (i) => i.expectedAmount - i.paidAmount;
    const cashFlow = cashFlowReport(installments, [], today).history.slice(-6);
    return {
      stock: { count: inStock.length, totalValue: sum(inStock, (v) => v.fipeValue) },
      sold: { count: sold.length, totalValue: sum(sold, (v) => v.salePrice) },
      receivable: sum(open, balance),
      aging: {
        overdue: sum(open.filter((i) => i.status === 'overdue'), balance),
        due30d: sum(open.filter((i) => i.status === 'pending' && daysBetween(today, i.dueDate) < 30), balance),
        dueLater: sum(open.filter((i) => i.status === 'pending' && daysBetween(today, i.dueDate) >= 30), balance),
      },
      cashFlow: cashFlow.filter((r) => r.inflows > 0).map((r) => ({ month: r.month, total: r.inflows })),
    };
  },
};
