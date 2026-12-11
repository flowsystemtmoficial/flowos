import { appendFile, copyFile, mkdir, writeFile } from 'fs/promises';
import { dirname, basename } from 'path';
import { existsSync } from 'fs';

export const SERVER_ROOT = process.env.FGAOS_SERVER_ROOT || '/root/servidor_tcp';
export const ADMIN_SCRIPTS_DIR = `${SERVER_ROOT}/scripts/admin`;
export const AUDIT_LOG_PATH = `${SERVER_ROOT}/logs/mcp-audit.log`;
export const BACKUP_DIR = `${SERVER_ROOT}/logs/mcp-backups`;
export const RELEASES_DIR = `${SERVER_ROOT}/.releases`;
export const HOTFIX_MAX_FILES = 40;
export const HOTFIX_MAX_BYTES = 12 * 1024 * 1024;

export const READ_PATH_PREFIXES = [
  SERVER_ROOT,
  '/root/.pm2/logs',
  '/var/log/nginx',
  '/var/log/backup_postgres.log',
  '/tmp',
];

/** Poder total sob /root/servidor_tcp + staging em /tmp. */
export const WRITE_PATH_PREFIXES = [
  `${SERVER_ROOT}/`,
  SERVER_ROOT,
  '/tmp/',
];

export const ADMIN_NODE_SCRIPTS = {
  'patch_members_list.js': { restartApi: true },
  'patch_partnership_mutations.js': { restartApi: true },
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

const HARD_BLOCKED = [
  'rm -rf /',
  'rm -rf /*',
  'mkfs',
  'dd if=/dev/zero',
  'shutdown',
  'halt',
  'reboot',
  'init 0',
  'init 6',
];

const READ_ONLY_CMD = /^(ls|ll|pwd|whoami|id|date|uname|df|free|du|cat|head|tail|wc|stat|file|find|grep|egrep|fgrep|rg|less|more|echo|printf|test|\[|which|type|pm2\s+(list|jlist|show|logs|describe|status)|docker\s+(ps|logs|inspect|images|stats)|curl\s+-s|systemctl\s+status|journalctl|nginx\s+-t)\b/;

/** Pipelines só com comandos de leitura (diagnóstico rápido). */
const READ_ONLY_SEGMENT = /^(ls|ll|pwd|whoami|id|date|uname|df|free|du|cat|head|tail|wc|stat|file|find|grep|egrep|fgrep|rg|echo|printf|awk|sed\s+-n|cut|sort|uniq|tr|column|jq|pm2\s+(list|jlist|show|logs|describe|status)|docker\s+(ps|logs|inspect|images|stats)|curl\s+-s)\b/;

export function jsonResult(payload) {
  return { content: [{ type: 'text', text: JSON.stringify(payload, null, 2) }] };
}

export function isPathAllowed(path, prefixes) {
  const normalized = path.replace(/\/+/g, '/');
  return prefixes.some((prefix) => {
    const p = prefix.replace(/\/$/, '');
    return normalized === p || normalized.startsWith(`${p}/`) || normalized.startsWith(prefix);
  });
}

export function confirmRequired(confirm, preview) {
  if (confirm === true) return null;
  return jsonResult({
    preview: true,
    ...preview,
    message: 'Chame novamente com confirm: true para executar.',
  });
}

export function isHardBlockedCommand(command) {
  const lower = command.toLowerCase();
  return HARD_BLOCKED.find((b) => lower.includes(b));
}

export function isReadOnlyCommand(command) {
  const trimmed = command.trim();
  if (trimmed.includes(';') || trimmed.includes('\n') || trimmed.includes('`') || trimmed.includes('$(')) {
    return false;
  }
  if (trimmed.includes('&&') || trimmed.includes('||')) {
    return false;
  }
  if (!trimmed.includes('|')) {
    return READ_ONLY_CMD.test(trimmed);
  }
  return trimmed.split('|').every((part) => READ_ONLY_SEGMENT.test(part.trim()));
}

export function safeReleaseName(name) {
  if (!name || typeof name !== 'string') return null;
  const base = name.trim();
  if (!/^[a-zA-Z0-9._-]+\.(tgz|tar\.gz)$/.test(base)) return null;
  if (base.includes('..') || base.includes('/') || base.includes('\\')) return null;
  return base;
}

export function isSafeServerRelativePath(relPath) {
  if (!relPath || typeof relPath !== 'string') return false;
  const n = relPath.replace(/\\/g, '/').replace(/^\/+/, '');
  if (!n || n.includes('..') || n.startsWith('.releases/') || n.startsWith('logs/mcp-backups/')) return false;
  if (n.includes('\0')) return false;
  return true;
}

export function isReadOnlySql(query) {
  const trimmed = query.trim().toUpperCase();
  if (!trimmed.startsWith('SELECT') && !trimmed.startsWith('WITH')) return false;
  return !/\b(INSERT|UPDATE|DELETE|DROP|ALTER|TRUNCATE|CREATE|GRANT|REVOKE|COPY\s+.*FROM)\b/i.test(query);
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

export async function backupFile(path) {
  if (!existsSync(path)) return null;
  await mkdir(BACKUP_DIR, { recursive: true });
  const stamp = new Date().toISOString().replace(/[:.]/g, '-');
  const dest = `${BACKUP_DIR}/${basename(path)}.${stamp}.bak`;
  await copyFile(path, dest);
  return dest;
}

export async function writeWithBackup(path, content, { encoding = 'utf8' } = {}) {
  const backup = await backupFile(path);
  await mkdir(dirname(path), { recursive: true });
  if (encoding === 'base64') {
    await writeFile(path, Buffer.from(content, 'base64'));
  } else {
    await writeFile(path, content, 'utf-8');
  }
  return backup;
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
