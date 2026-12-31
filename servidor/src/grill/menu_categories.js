// Categorias do cardápio: tabela, validação do nome e a regra de "Ocultar" (tira os itens da venda).
import { grillPool } from '../db_grill.js';

const MAX_NAME = 100;

// Aditivo e idempotente: `ordem` é a posição escolhida na tela de cadastro.
let menuCategoriesReady = null;
export function ensureMenuCategoriesTable() {
  if (!menuCategoriesReady) {
    menuCategoriesReady = (async () => {
      await grillPool.query(`
        CREATE TABLE IF NOT EXISTS grill_menu_categories (
          id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
          organization_slug VARCHAR(255) NOT NULL,
          nome VARCHAR(255) NOT NULL,
          ativo BOOLEAN DEFAULT true,
          created_at TIMESTAMP DEFAULT NOW(),
          updated_at TIMESTAMP DEFAULT NOW()
        )
      `);
      await grillPool.query('ALTER TABLE grill_menu_categories ADD COLUMN IF NOT EXISTS ordem INTEGER NOT NULL DEFAULT 0');
      // Linhas antigas (ordem 0) ganham posição pela ordem alfabética atual, por loja.
      await grillPool.query(`
        UPDATE grill_menu_categories c SET ordem = r.rn
        FROM (
          SELECT id, ROW_NUMBER() OVER (PARTITION BY organization_slug ORDER BY nome ASC) AS rn
          FROM grill_menu_categories
          WHERE organization_slug IN (SELECT organization_slug FROM grill_menu_categories GROUP BY organization_slug HAVING MAX(ordem) = 0)
        ) r
        WHERE c.id = r.id
      `);
    })().catch((e) => { menuCategoriesReady = null; throw e; });
  }
  return menuCategoriesReady;
}

/**
 * SQL (sobre `grill_menu_items`) verdadeiro quando a categoria do item está oculta.
 * Havendo nomes repetidos (cadastros antigos), basta uma visível para o item continuar à venda.
 */
export const CATEGORY_HIDDEN_SQL = `(
  EXISTS (SELECT 1 FROM grill_menu_categories c
           WHERE c.organization_slug = grill_menu_items.organization_slug
             AND c.nome = grill_menu_items.categoria AND c.ativo = false)
  AND NOT EXISTS (SELECT 1 FROM grill_menu_categories c
           WHERE c.organization_slug = grill_menu_items.organization_slug
             AND c.nome = grill_menu_items.categoria AND c.ativo IS NOT FALSE)
)`;

function httpError(message, statusCode) {
  const err = new Error(message);
  err.statusCode = statusCode;
  return err;
}

/** Nome sem espaços sobrando, obrigatório e com no máximo 100 caracteres. */
export function normalizeCategoryName(value) {
  const nome = String(value ?? '').trim().replace(/\s+/g, ' ');
  if (!nome) throw httpError('Informe o nome da categoria.', 400);
  if (nome.length > MAX_NAME) throw httpError(`O nome da categoria deve ter até ${MAX_NAME} caracteres.`, 400);
  return nome;
}

/** Recusa nome já usado na loja, sem diferenciar maiúsculas nem espaços nas pontas. */
export async function assertCategoryNameFree(orgSlug, nome, exceptId = null) {
  const { rows } = await grillPool.query(
    `SELECT 1 FROM grill_menu_categories
      WHERE organization_slug = $1 AND lower(trim(nome)) = lower($2::text)
        AND ($3::text IS NULL OR id::text <> $3::text)
      LIMIT 1`,
    [orgSlug, nome, exceptId]
  );
  if (rows.length) throw httpError('Já existe uma categoria com esse nome.', 409);
}

/** Renomeia a categoria e leva os itens junto, numa transação. */
export async function renameCategory(orgSlug, id, rawName) {
  const nome = normalizeCategoryName(rawName);
  const client = await grillPool.connect();
  try {
    await client.query('BEGIN');
    const current = await client.query(
      'SELECT nome FROM grill_menu_categories WHERE id::text = $1 AND organization_slug = $2 FOR UPDATE',
      [id, orgSlug]
    );
    const oldName = current.rows[0]?.nome;
    if (oldName !== undefined && oldName !== nome) {
      await assertCategoryNameFree(orgSlug, nome, id);
      await client.query('UPDATE grill_menu_categories SET nome = $1, updated_at = NOW() WHERE id::text = $2', [nome, id]);
      // Com outra categoria de mesmo nome (duplicata antiga), os itens ficam com ela.
      await client.query(
        `UPDATE grill_menu_items SET categoria = $1, updated_at = NOW()
          WHERE organization_slug = $3 AND categoria = $2
            AND NOT EXISTS (SELECT 1 FROM grill_menu_categories c
                             WHERE c.organization_slug = grill_menu_items.organization_slug AND c.nome = $2)`,
        [nome, oldName, orgSlug]
      );
    }
    await client.query('COMMIT');
  } catch (e) {
    await client.query('ROLLBACK').catch(() => {});
    throw e;
  } finally {
    client.release();
  }
}
