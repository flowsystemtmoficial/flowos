// Liga, lista e remove unidades de uma franqueadora do GrillFlow (Dashboard Franquia).
//
// Uso (a partir de servidor/, com .env carregado; escreve no banco apontado por ele):
//   node scripts/admin/grill_franchise_link.js list [franqueadora]
//   node scripts/admin/grill_franchise_link.js add <franqueadora> <unidade> [<unidade> ...]
//   node scripts/admin/grill_franchise_link.js remove <unidade> [<unidade> ...]
//
// Os argumentos são slugs de organizations. Cada unidade tem uma só franqueadora; "add" de uma unidade que já
// pertence a outra franqueadora é recusado. "remove" desativa o vínculo (não apaga dados de venda).
import { grillPool } from '../../src/db_grill.js';
import { ensureGrillPdvSchema } from '../../src/routes/grill_pdv_schema.js';

const [, , command, ...args] = process.argv;

async function orgExists(slug) {
  const r = await grillPool.query('SELECT 1 FROM organizations WHERE slug = $1', [slug]);
  return r.rowCount > 0;
}

async function list(franchisor) {
  const { rows } = await grillPool.query(
    `SELECT franchisor_org_slug, unit_org_slug, active FROM grill_franchise_units
     WHERE ($1::text IS NULL OR franchisor_org_slug = $1) ORDER BY franchisor_org_slug, unit_org_slug`,
    [franchisor || null]
  );
  if (rows.length === 0) console.log('Nenhum vínculo.');
  for (const r of rows) console.log(`${r.franchisor_org_slug} -> ${r.unit_org_slug}${r.active ? '' : ' (inativo)'}`);
}

async function add(franchisor, units) {
  if (!franchisor || units.length === 0) throw new Error('Informe a franqueadora e ao menos uma unidade.');
  if (!(await orgExists(franchisor))) throw new Error(`Franqueadora não encontrada: ${franchisor}`);
  for (const unit of units) {
    if (unit === franchisor) throw new Error('A franqueadora já entra na soma como matriz; não a ligue como unidade.');
    if (!(await orgExists(unit))) throw new Error(`Unidade não encontrada: ${unit}`);
    const cur = await grillPool.query('SELECT franchisor_org_slug, active FROM grill_franchise_units WHERE unit_org_slug = $1', [unit]);
    if (cur.rowCount > 0 && cur.rows[0].active && cur.rows[0].franchisor_org_slug !== franchisor) {
      throw new Error(`${unit} já pertence à franqueadora ${cur.rows[0].franchisor_org_slug}.`);
    }
    await grillPool.query(
      `INSERT INTO grill_franchise_units (franchisor_org_slug, unit_org_slug) VALUES ($1, $2)
       ON CONFLICT (unit_org_slug) DO UPDATE SET franchisor_org_slug = $1, active = true`,
      [franchisor, unit]
    );
    console.log(`Ligada: ${franchisor} -> ${unit}`);
  }
}

async function remove(units) {
  if (units.length === 0) throw new Error('Informe ao menos uma unidade.');
  for (const unit of units) {
    const r = await grillPool.query('UPDATE grill_franchise_units SET active = false WHERE unit_org_slug = $1 AND active = true', [unit]);
    console.log(r.rowCount > 0 ? `Desligada: ${unit}` : `Sem vínculo ativo: ${unit}`);
  }
}

try {
  await ensureGrillPdvSchema();
  if (command === 'list') await list(args[0]);
  else if (command === 'add') await add(args[0], args.slice(1));
  else if (command === 'remove') await remove(args);
  else {
    console.log('Uso: list [franqueadora] | add <franqueadora> <unidade>... | remove <unidade>...');
    process.exitCode = 1;
  }
} catch (e) {
  console.error(`Erro: ${e.message}`);
  process.exitCode = 1;
} finally {
  await grillPool.end();
}
