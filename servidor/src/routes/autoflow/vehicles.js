import { autoPool } from '../../db_auto.js';
import { deriveStatus, todayBrazil, saleSummary, vehicleFinance, isIsoDate } from '../../autoflow/rules.js';
import {
  autoRow, adminOf, findOwned, buildSet, fileUrl, page, pageArgs, withTx, ruleError,
} from './helpers.js';
import { listInstallments, installmentRow, saleRow } from './queries_common.js';

const NOT_FOUND = 'Veículo não encontrado.';
const VEHICLE_COLUMNS = {
  name: 'name', vehicleType: 'vehicle_type', plateOrChassis: 'plate_or_chassis', sourceType: 'source_type',
  sourceName: 'source_name', purchaseDate: 'purchase_date', saleDate: 'sale_date', fipeValue: 'fipe_value',
  fipeBrandCode: 'fipe_brand_code', fipeModelCode: 'fipe_model_code', fipeYearCode: 'fipe_year_code',
  salePrice: 'sale_price', status: 'status', notes: 'notes', photoStorageId: 'photo_storage_id',
};
const COST_CATEGORIES = ['custos', 'pecas', 'outros'];

const WITH_COST = `SELECT v.*, COALESCE(
    (SELECT SUM(amount) FROM auto_vehicle_cost_items c WHERE c.vehicle_id = v.id), 0) AS total_cost
  FROM auto_vehicles v`;

function vehicleRow(req, row) {
  if (!row) return null;
  const { total_cost: totalCost = 0, ...vehicle } = row;
  return {
    ...autoRow(vehicle),
    photoUrl: fileUrl(req, vehicle.photo_storage_id),
    finance: vehicleFinance({ status: vehicle.status, salePrice: vehicle.sale_price }, totalCost),
  };
}

function validate(args) {
  if (args.vehicleType !== undefined && !['car', 'motorcycle', 'truck'].includes(args.vehicleType)) {
    throw ruleError('Tipo de veículo inválido.');
  }
  if (args.status !== undefined && !['stock', 'sold'].includes(args.status)) throw ruleError('Status inválido.');
  for (const field of ['purchaseDate', 'saleDate']) {
    if (args[field] && !isIsoDate(args[field])) throw ruleError('Data inválida.');
  }
}

// A foto enviada vira sugestão para outros cadastros do mesmo modelo FIPE.
async function contributeModelPhoto(agencyId, vehicle) {
  if (!vehicle.photo_storage_id || !vehicle.fipe_brand_code || !vehicle.fipe_model_code) return;
  try {
    await autoPool.query(
      `INSERT INTO auto_vehicle_model_photos (vehicle_type, fipe_brand_code, fipe_model_code, display_name, photo_storage_id, uploaded_by_agency_id)
       VALUES ($1,$2,$3,$4,$5,$6)
       ON CONFLICT (vehicle_type, fipe_brand_code, fipe_model_code) DO NOTHING`,
      [vehicle.vehicle_type, vehicle.fipe_brand_code, vehicle.fipe_model_code, vehicle.name, vehicle.photo_storage_id, agencyId]
    );
  } catch (err) {
    console.error('[AutoFlow] Erro ao registrar foto do modelo:', err.message);
  }
}

export const vehicleQueries = {
  // Lista completa, usada pelo app antigo e pelos seletores.
  'vehicles:list': async (req, args) => {
    const agencyId = await adminOf(req);
    const conditions = ['v.agency_id = $1'];
    const params = [agencyId];
    if (args?.status) { params.push(args.status); conditions.push(`v.status = $${params.length}`); }
    if (args?.vehicleType) { params.push(args.vehicleType); conditions.push(`v.vehicle_type = $${params.length}`); }
    const res = await autoPool.query(`${WITH_COST} WHERE ${conditions.join(' AND ')} ORDER BY v.created_at DESC`, params);
    return res.rows.map((row) => vehicleRow(req, row));
  },

  // Abas: cars (carros e caminhões em estoque), motos (em estoque) e sold.
  'autoflow:vehicles': async (req, args) => {
    const agencyId = await adminOf(req);
    const { limit, offset } = pageArgs(args);
    const tab = {
      cars: "v.status = 'stock' AND v.vehicle_type <> 'motorcycle'",
      motos: "v.status = 'stock' AND v.vehicle_type = 'motorcycle'",
      sold: "v.status = 'sold'",
    }[args?.tab] || 'TRUE';
    const params = [agencyId];
    let search = '';
    if (args?.search) {
      params.push(`%${String(args.search).replace(/[\\%_]/g, '\\$&')}%`);
      search = ' AND (v.name ILIKE $2 OR v.plate_or_chassis ILIKE $2 OR v.source_name ILIKE $2)';
    }
    params.push(limit + 1, offset);
    const res = await autoPool.query(
      `${WITH_COST} WHERE v.agency_id = $1 AND ${tab}${search}
       ORDER BY v.created_at DESC, v.id LIMIT $${params.length - 1} OFFSET $${params.length}`,
      params
    );
    return page(res.rows.map((row) => vehicleRow(req, row)), limit);
  },

  'vehicles:get': async (req, args) => {
    const agencyId = await adminOf(req);
    const res = await autoPool.query(`${WITH_COST} WHERE v.id = $1 AND v.agency_id = $2`, [args.id, agencyId]);
    return vehicleRow(req, res.rows[0]);
  },

  // Venda vigente do veículo, com resumo e parcelas.
  'autoflow:vehicleSale': async (req, args) => {
    const agencyId = await adminOf(req);
    const res = await autoPool.query(
      `SELECT s.*, c.name AS client_name, c.phone AS client_phone, v.name AS vehicle_name, v.plate_or_chassis AS vehicle_plate
       FROM auto_vehicle_sales s
       JOIN auto_clients c ON c.id = s.client_id
       LEFT JOIN auto_vehicles v ON v.id = s.vehicle_id
       WHERE s.vehicle_id = $1 AND s.agency_id = $2 AND s.status <> 'cancelled'
       ORDER BY s.created_at DESC LIMIT 1`,
      [args.vehicleId, agencyId]
    );
    const sale = res.rows[0];
    if (!sale) return null;
    const rows = await listInstallments(agencyId, 'i.sale_id = $2', [sale.id]);
    const today = todayBrazil();
    return {
      sale: saleRow(sale, saleSummary(rows.map(installmentRow(req, today)), today)),
      installments: rows.map(installmentRow(req, today)).filter((i) => i.status !== 'cancelled'),
    };
  },

  'vehicleCosts:listByVehicle': async (req, args) => {
    const agencyId = await adminOf(req);
    const res = await autoPool.query(
      'SELECT * FROM auto_vehicle_cost_items WHERE vehicle_id = $1 AND agency_id = $2 ORDER BY created_at DESC',
      [args.vehicleId, agencyId]
    );
    return res.rows.map(autoRow);
  },

  'vehicleModelPhotos:get': async (req, args) => {
    await adminOf(req);
    const res = await autoPool.query(
      'SELECT * FROM auto_vehicle_model_photos WHERE vehicle_type = $1 AND fipe_brand_code = $2 AND fipe_model_code = $3',
      [args.vehicleType, args.fipeBrandCode, args.fipeModelCode]
    );
    const row = res.rows[0];
    return row ? { ...autoRow(row), photoUrl: fileUrl(req, row.photo_storage_id) } : null;
  },
};

export const vehicleMutations = {
  'vehicles:create': async (req, args) => {
    const agencyId = await adminOf(req);
    if (!String(args.name || '').trim()) throw ruleError('Nome do veículo é obrigatório.');
    validate(args);
    const columns = ['agency_id'];
    const params = [agencyId];
    for (const [field, column] of Object.entries(VEHICLE_COLUMNS)) {
      if (args[field] === undefined || args[field] === null || args[field] === '') continue;
      columns.push(column);
      params.push(args[field]);
    }
    const res = await autoPool.query(
      `INSERT INTO auto_vehicles (${columns.join(', ')}) VALUES (${params.map((_, i) => `$${i + 1}`).join(', ')}) RETURNING *`,
      params
    );
    await contributeModelPhoto(agencyId, res.rows[0]);
    return vehicleRow(req, res.rows[0]);
  },

  'vehicles:update': async (req, args) => {
    const agencyId = await adminOf(req);
    validate(args);
    if (args.name !== undefined && !String(args.name).trim()) throw ruleError('Nome do veículo é obrigatório.');
    const { sets, params } = buildSet(args, VEHICLE_COLUMNS);
    if (sets.length === 0) return { updated: false };

    const vehicle = await withTx(async (db) => {
      const before = await findOwned(db, 'auto_vehicles', args.id, agencyId, NOT_FOUND, true);
      params.push(args.id, agencyId);
      const res = await db.query(
        `UPDATE auto_vehicles SET ${sets.join(', ')}, updated_at = NOW()
         WHERE id = $${params.length - 1} AND agency_id = $${params.length} RETURNING *`,
        params
      );
      const after = res.rows[0];
      // Corrigir a data da venda também corrige o contrato e a entrada em aberto.
      if (after.status === 'sold' && after.sale_date && after.sale_date !== before.sale_date) {
        const sale = await db.query(
          "UPDATE auto_vehicle_sales SET sale_date = $1, updated_at = NOW() WHERE vehicle_id = $2 AND agency_id = $3 AND status = 'active' RETURNING id",
          [after.sale_date, after.id, agencyId]
        );
        if (sale.rows[0]) {
          const status = deriveStatus({ status: 'pending', dueDate: after.sale_date }, todayBrazil());
          await db.query(
            `UPDATE auto_vehicle_installments SET due_date = $1, status = $2, updated_at = NOW()
             WHERE sale_id = $3 AND installment_number = 0 AND status IN ('pending', 'overdue')`,
            [after.sale_date, status, sale.rows[0].id]
          );
        }
      }
      return after;
    });
    await contributeModelPhoto(agencyId, vehicle);
    return vehicleRow(req, vehicle);
  },

  'vehicles:remove': async (req, args) => {
    const agencyId = await adminOf(req);
    await autoPool.query('DELETE FROM auto_vehicles WHERE id = $1 AND agency_id = $2', [args.id, agencyId]);
    return { removed: true };
  },

  'vehicleCosts:add': async (req, args) => {
    const agencyId = await adminOf(req);
    await findOwned(autoPool, 'auto_vehicles', args.vehicleId, agencyId, NOT_FOUND);
    if (!(Number(args.amount) >= 0)) throw ruleError('Valor inválido.');
    const category = COST_CATEGORIES.includes(args.category) ? args.category : 'custos';
    const res = await autoPool.query(
      `INSERT INTO auto_vehicle_cost_items (vehicle_id, agency_id, category, description, amount)
       VALUES ($1,$2,$3,$4,$5) RETURNING *`,
      [args.vehicleId, agencyId, category, args.description || null, args.amount]
    );
    return autoRow(res.rows[0]);
  },

  'vehicleCosts:remove': async (req, args) => {
    const agencyId = await adminOf(req);
    await autoPool.query('DELETE FROM auto_vehicle_cost_items WHERE id = $1 AND agency_id = $2', [args.id, agencyId]);
    return { removed: true };
  },
};
