import { autoPool } from '../../db_auto.js';
import { deriveStatus } from '../../autoflow/rules.js';
import { autoRow, fileUrl } from './helpers.js';

// Parcelas com os dados de cliente e veículo. `filter` é SQL fixo do código
// (use $2 em diante); $1 é sempre a revenda.
export async function listInstallments(agencyId, filter = 'TRUE', params = [], tail = 'ORDER BY i.installment_number, i.created_at') {
  const res = await autoPool.query(
    `SELECT i.*, to_char(i.paid_at AT TIME ZONE 'America/Sao_Paulo', 'YYYY-MM-DD') AS paid_date,
            c.name AS client_name, c.phone AS client_phone,
            v.name AS vehicle_name, v.plate_or_chassis AS vehicle_plate
     FROM auto_vehicle_installments i
     LEFT JOIN auto_clients c ON c.id = i.client_id
     LEFT JOIN auto_vehicles v ON v.id = i.vehicle_id
     WHERE i.agency_id = $1 AND ${filter} ${tail}`,
    [agencyId, ...params]
  );
  return res.rows;
}

export const installmentRow = (req, today) => (row) => ({
  ...autoRow(row),
  status: deriveStatus({ status: row.status, dueDate: row.due_date }, today),
  vehicleName: row.vehicle_name || 'Veículo removido',
  proofUrl: fileUrl(req, row.payment_proof_storage_id),
});

export const saleRow = (row, summary) => ({
  ...autoRow(row),
  vehicleName: row.vehicle_name || 'Veículo removido',
  vehiclePlate: row.vehicle_plate || null,
  vehicleMissing: !row.vehicle_name,
  summary,
});
