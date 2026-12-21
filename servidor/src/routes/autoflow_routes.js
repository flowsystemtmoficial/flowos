// ============================================================
// autoflow_routes.js — AutoFlow (gestão de revenda de veículos)
// Emulação estilo Convex (path-based) sobre PostgreSQL (db_autoflow).
// Só compõe os mapas: handler novo vai no arquivo do domínio em autoflow/,
// regra de negócio em ../autoflow/rules.js.
// ============================================================
import './autoflow/schema.js';
import { vehicleQueries, vehicleMutations } from './autoflow/vehicles.js';
import { salesQueries, salesMutations } from './autoflow/sales.js';
import { financeQueries } from './autoflow/finance.js';
import { paymentQueries, paymentMutations, paymentActions } from './autoflow/payments.js';
import { accountQueries, accountMutations } from './autoflow/account.js';
import { fipeActions } from './autoflow/fipe.js';

export const autoflowQueries = {
  ...accountQueries,
  ...vehicleQueries,
  ...salesQueries,
  ...financeQueries,
  ...paymentQueries,
};

export const autoflowMutations = {
  ...accountMutations,
  ...vehicleMutations,
  ...salesMutations,
  ...paymentMutations,
};

export const autoflowActions = {
  ...fipeActions,
  ...paymentActions,
};

export { runAutoflowInstallmentReminders, handleInfinityPayEvent } from './autoflow/payments.js';
