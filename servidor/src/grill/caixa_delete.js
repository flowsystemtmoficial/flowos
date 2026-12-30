// Exclusão de um turno de teste: guarda uma cópia em grill_caixa_deleted e apaga o turno e o que nasceu dele.
// Cardápio, estoque, mesas e clientes não são tocados.

const SALES = 'SELECT id FROM grill_sales WHERE caixa_id = $1';
const DRIVER = 'SELECT id FROM grill_driver_settlements WHERE caixa_id = $1';
const WAITER = 'SELECT id FROM grill_waiter_settlements WHERE caixa_id = $1';

// Ordem de exclusão: os filhos antes das vendas, as vendas antes do turno.
const TABLES = [
  ['grill_sale_items', `sale_id IN (${SALES})`],
  ['grill_sale_payments', `sale_id IN (${SALES})`],
  ['grill_sale_cancellations', `sale_id IN (${SALES})`],
  ['grill_accounts_receivable', `sale_id IN (${SALES})`],
  ['grill_caixa_movements', `caixa_id = $1 OR sale_id IN (${SALES})`],
  ['grill_driver_settlements', 'caixa_id = $1'],
  ['grill_waiter_settlements', 'caixa_id = $1'],
  ['grill_sales', 'caixa_id = $1'],
  ['grill_caixas', 'id = $1'],
];

// Registros que ficam, mas perdem o vínculo com o que será apagado.
const UNLINK = [
  `UPDATE grill_delivery_orders SET sale_id = NULL WHERE sale_id IN (${SALES})`,
  `UPDATE grill_delivery_orders SET driver_settlement_id = NULL WHERE driver_settlement_id IN (${DRIVER})`,
  `UPDATE grill_driver_dailies SET settlement_id = NULL WHERE settlement_id IN (${DRIVER})`,
  `UPDATE grill_sales SET waiter_settlement_id = NULL WHERE waiter_settlement_id IN (${WAITER})`,
];

/** `client` é uma conexão dedicada: tudo roda numa transação. */
export async function deleteClosedCaixa(client, { orgSlug, caixaId, deletedBy }) {
  await client.query('BEGIN');
  try {
    const found = await client.query(
      'SELECT status FROM grill_caixas WHERE id = $1 AND organization_slug = $2 FOR UPDATE',
      [caixaId, orgSlug]
    );
    if (found.rows.length === 0) throw new Error('Turno não encontrado.');
    if (found.rows[0].status !== 'fechado') throw new Error('Feche o turno antes de apagar.');

    const snapshot = {};
    for (const [table, where] of TABLES) {
      const { rows } = await client.query(`SELECT * FROM ${table} WHERE ${where}`, [caixaId]);
      snapshot[table] = rows;
    }
    await client.query(
      `INSERT INTO grill_caixa_deleted (organization_slug, caixa_id, deleted_by, snapshot)
       VALUES ($1, $2, $3, $4::jsonb)`,
      [orgSlug, caixaId, deletedBy, JSON.stringify(snapshot)]
    );

    for (const sql of UNLINK) await client.query(sql, [caixaId]);
    for (const [table, where] of TABLES) await client.query(`DELETE FROM ${table} WHERE ${where}`, [caixaId]);
    await client.query('COMMIT');
    return { sales: snapshot.grill_sales.length };
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  }
}
