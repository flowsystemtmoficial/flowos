import { appendFile, mkdir } from 'fs/promises';
import { dirname } from 'path';

export const SERVER_ROOT = process.env.FGAOS_SERVER_ROOT || '/root/servidor_tcp';
export const ADMIN_SCRIPTS_DIR = `${SERVER_ROOT}/scripts/admin`;
export const AUDIT_LOG_PATH = `${SERVER_ROOT}/logs/mcp-audit.log`;

export const READ_PATH_PREFIXES = [
  SERVER_ROOT,
  '/root/.pm2/logs',
  '/var/log/nginx',
  '/var/log/backup_postgres.log',
];

export const WRITE_PATH_PREFIXES = [
  `${SERVER_ROOT}/scripts/admin/`,
  `${SERVER_ROOT}/logs/`,
];

export const ADMIN_NODE_SCRIPTS = {
  'patch_members_list.js': { restartApi: true },
  'patch_partnership_mutations.cjs': { restartApi: true },
  'patch_partnership_sync.cjs': { restartApi: true },
  'patch_member_username.cjs': { restartApi: true },
  'migrate_imeis_to_traccar.js': { restartApi: false },
  'migrate_john_sponsors_from_convex_backup.cjs': { restartApi: false },
  'patch_sponsors_public_api.cjs': { restartApi: true },
  'patch_opem_register_athlete.js': { restartApi: true },
  'patch_update_registration_birthdate.js': { restartApi: true },
  'patch_gt_tasks_due_at.js': { restartApi: true },
};

export const ADMIN_SQL_FILES = {
  'migrate_opem_members.sql': { database: 'db_fitflow' },
  'cleanup_opem_john_members.sql': { database: 'db_fitflow' },
  'restore_john_members_francisco_joao.sql': { database: 'db_fitflow' },
  'restore_john_members_finance_francisco_joao.sql': { database: 'db_fitflow' },
  'migrate_john_sponsors.sql': { database: 'db_fitflow' },
  'migrate_john_sponsors_data.sql': { database: 'db_fitflow' },
};

export function jsonResult(payload) {
  return { content: [{ type: 'text', text: JSON.stringify(payload, null, 2) }] };
}

export function isPathAllowed(path, prefixes) {
  const normalized = path.replace(/\/+/g, '/');
  return prefixes.some((prefix) => normalized === prefix.replace(/\/$/, '') || normalized.startsWith(prefix));
}

export async function auditLog(tool, details = {}) {
  try {
    await mkdir(dirname(AUDIT_LOG_PATH), { recursive: true });
    const entry = {
      ts: new Date().toISOString(),
      tool,
      ...details,
    };
    await appendFile(AUDIT_LOG_PATH, `${JSON.stringify(entry)}\n`, 'utf-8');
  } catch (err) {
    console.error('[MCP Audit] Falha ao gravar log:', err.message);
  }
}

export async function readAuditTail(lines = 30) {
  const { exec } = await import('child_process');
  const { promisify } = await import('util');
  const execAsync = promisify(exec);
  try {
    const { stdout } = await execAsync(`tail -n ${lines} "${AUDIT_LOG_PATH}"`);
    return stdout.trim().split('\n').filter(Boolean).map((line) => {
      try {
        return JSON.parse(line);
      } catch {
        return { raw: line };
      }
    });
  } catch {
    return [];
  }
}
