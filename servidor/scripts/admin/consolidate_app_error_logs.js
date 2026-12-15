// Consolida duplicatas antigas de app_error_logs (de antes do agrupamento) e
// resolve os falsos positivos "App encerrado inesperadamente" da web.
//
// Uso (a partir de servidor/, com FITFLOW_DATABASE_URL no .env):
//   node scripts/admin/consolidate_app_error_logs.js           # dry-run (só mostra o que faria)
//   node scripts/admin/consolidate_app_error_logs.js --apply   # grava no banco (PRODUÇÃO se a URL for a da VPS)
import { fitflowPool } from '../../src/db_fitflow.js';

const apply = process.argv.includes('--apply');

async function main() {
  const client = await fitflowPool.connect();
  try {
    await client.query('BEGIN');

    // 1) Falsos positivos de "crash nativo" na web → resolvidos.
    const web = await client.query(
      `UPDATE app_error_logs
       SET status = 'resolved', resolved_at = NOW(), resolved_by = 'script:consolidate'
       WHERE status = 'open' AND error_type = 'native' AND platform = 'web'
         AND message LIKE 'App encerrado inesperadamente%'`
    );
    console.log(`[1] native/web falsos positivos resolvidos: ${web.rowCount}`);

    // 2) Duplicatas: mesmo fingerprint + app + org → mantém a mais antiga somando as contagens.
    const groups = await client.query(
      `SELECT fingerprint, source_app, organization_id, status,
              (array_agg(id ORDER BY created_at ASC))[1] AS keep_id,
              array_agg(id ORDER BY created_at ASC) AS ids,
              SUM(occurrence_count)::int AS total,
              MAX(last_seen_at) AS last_seen
       FROM app_error_logs
       GROUP BY fingerprint, source_app, organization_id, status
       HAVING COUNT(*) > 1`
    );
    let removed = 0;
    for (const g of groups.rows) {
      const drop = g.ids.filter((id) => id !== g.keep_id);
      await client.query(
        'UPDATE app_error_logs SET occurrence_count = $2, last_seen_at = $3 WHERE id = $1',
        [g.keep_id, g.total, g.last_seen]
      );
      await client.query('DELETE FROM app_error_logs WHERE id = ANY($1::uuid[])', [drop]);
      removed += drop.length;
    }
    console.log(`[2] grupos consolidados: ${groups.rowCount}, linhas duplicadas removidas: ${removed}`);

    if (apply) {
      await client.query('COMMIT');
      console.log('COMMIT feito.');
    } else {
      await client.query('ROLLBACK');
      console.log('Dry-run: ROLLBACK (use --apply para gravar).');
    }
  } catch (err) {
    await client.query('ROLLBACK');
    console.error('Falhou, ROLLBACK:', err.message);
    process.exitCode = 1;
  } finally {
    client.release();
    await fitflowPool.end();
  }
}

main();
