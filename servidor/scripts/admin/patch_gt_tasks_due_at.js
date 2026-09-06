#!/usr/bin/env node
/**
 * 1) Adiciona coluna due_at em gt_tasks
 * 2) Patcha tracker_routes.js com create/update suportando dueAt
 */
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import pg from 'pg';
import dotenv from 'dotenv';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const serverRoot = path.resolve(__dirname, '../..');
dotenv.config({ path: path.join(serverRoot, '.env') });

const target = process.argv[2] || path.join(serverRoot, 'src/routes/tracker_routes.js');

async function migrateDueAt() {
  const { Pool } = pg;
  const pool = new Pool({ connectionString: process.env.GUARDIAN_DATABASE_URL });
  try {
    await pool.query(`ALTER TABLE gt_tasks ADD COLUMN IF NOT EXISTS due_at TIMESTAMPTZ`);
    console.log('[ok] coluna due_at garantida em gt_tasks');
  } finally {
    await pool.end();
  }
}

function patchRoutes() {
  let src = fs.readFileSync(target, 'utf8');

  if (src.includes('gt_tasks:update') && src.includes('parseGtTaskDueAt')) {
    console.log('[skip] patch tracker_routes já aplicado');
    return;
  }

  if (!src.includes('function parseGtTaskDueAt')) {
    const marker = 'async function getHistoryRetentionDays(vehicleId) {';
    if (!src.includes(marker)) {
      throw new Error('getHistoryRetentionDays não encontrado');
    }
    src = src.replace(
      marker,
      `function parseGtTaskDueAt(value) {
  if (value === null || value === '') return null;
  if (value === undefined) return null;
  if (typeof value === 'number' && Number.isFinite(value)) {
    const date = new Date(value);
    return Number.isNaN(date.getTime()) ? null : date;
  }
  const date = new Date(value);
  return Number.isNaN(date.getTime()) ? null : date;
}

async function getHistoryRetentionDays(vehicleId) {`
    );
  }

  const oldCreate = `  'gt_tasks:create': async (req, args) => {
    const result = await pool.query(
      \`INSERT INTO gt_tasks (id, title, description, status, priority, parent_id, product_id, version_id, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, NOW(), NOW())
       RETURNING id\`,
      [args.title, args.description || '', args.status || 'todo', args.priority || 'medium', args.parentId || null, args.productId || null, args.versionId || null]
    );
    return result.rows[0].id;
  },`;

  const newCreate = `  'gt_tasks:create': async (req, args) => {
    const dueAt = parseGtTaskDueAt(args.dueAt);
    const result = await pool.query(
      \`INSERT INTO gt_tasks (id, title, description, status, priority, parent_id, product_id, version_id, due_at, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, $4, $5, $6, $7, $8, NOW(), NOW())
       RETURNING id\`,
      [
        args.title,
        args.description || '',
        args.status || 'todo',
        args.priority || 'medium',
        args.parentId || null,
        args.productId || null,
        args.versionId || null,
        dueAt,
      ]
    );
    return result.rows[0].id;
  },

  'gt_tasks:update': async (req, args) => {
    if (!args.id) throw new Error('ID da tarefa é obrigatório.');
    if (!args.title || !String(args.title).trim()) throw new Error('Título da tarefa é obrigatório.');

    const dueAt = Object.prototype.hasOwnProperty.call(args, 'dueAt')
      ? parseGtTaskDueAt(args.dueAt)
      : undefined;

    await pool.query(
      \`UPDATE gt_tasks
       SET title = $1,
           description = $2,
           priority = $3,
           product_id = $4,
           due_at = CASE WHEN $5::boolean THEN $6::timestamptz ELSE due_at END,
           updated_at = NOW()
       WHERE id = $7\`,
      [
        String(args.title).trim(),
        args.description || '',
        args.priority || 'medium',
        args.productId || null,
        dueAt !== undefined,
        dueAt ?? null,
        args.id,
      ]
    );
    return args.id;
  },`;

  if (!src.includes(oldCreate)) {
    throw new Error('bloco gt_tasks:create não encontrado');
  }

  src = src.replace(oldCreate, newCreate);
  fs.writeFileSync(target, src);
  console.log('[ok] patch tracker_routes aplicado em', target);
}

await migrateDueAt();
patchRoutes();
console.log('[ok] patch_gt_tasks_due_at concluído');
