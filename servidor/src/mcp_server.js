// ============================================================
// mcp_server.js — MCP HTTP Server Oficial com SDK do MCP e Zod
// Poder total (A) + confirm / audit / backup (B)
// ============================================================

import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { SSEServerTransport } from '@modelcontextprotocol/sdk/server/sse.js';
import { z } from 'zod';
import { exec } from 'child_process';
import { promisify } from 'util';
import { readFile, readdir, stat, mkdir } from 'fs/promises';
import { existsSync } from 'fs';
import express from 'express';
import { pool } from './db.js';
import { fitflowPool } from './db_fitflow.js';
import {
  auditLog,
  backupFile,
  confirmRequired,
  HOTFIX_MAX_BYTES,
  HOTFIX_MAX_FILES,
  isHardBlockedCommand,
  isPathAllowed,
  isReadOnlyCommand,
  isReadOnlySql,
  isSafeServerRelativePath,
  jsonResult,
  READ_PATH_PREFIXES,
  RELEASES_DIR,
  safeReleaseName,
  SERVER_ROOT,
  writeWithBackup,
  WRITE_PATH_PREFIXES,
  BACKUP_DIR,
} from './mcp_helpers.js';
import { registerFitflowTools, FITFLOW_TOOL_SCHEMAS } from './mcp_fitflow_tools.js';
import {
  canUseTool,
  clientIp,
  createRateLimiter,
  isIpAllowed,
  parseAllowedIps,
  resolveMcpAuth,
} from './mcp_security.js';
import { join } from 'path';

const execAsync = promisify(exec);
const checkRateLimit = createRateLimiter();
const allowedIps = parseAllowedIps();

const mcp = new McpServer({
  name: 'fgaos-vps-mcp',
  version: '4.0.0',
});

mcp.tool(
  'vps_run_command',
  'Shell completo na VPS. Comandos de leitura rodam direto; mutações exigem confirm: true.',
  {
    command: z.string().describe('Comando shell a executar na VPS'),
    confirm: z.boolean().optional().describe('true para comandos que alteram o sistema'),
    timeoutMs: z.number().int().min(1000).max(300000).optional().describe('Timeout em ms (padrão 60000)'),
  },
  async ({ command, confirm, timeoutMs = 60000 }) => {
    const blocked = isHardBlockedCommand(command);
    if (blocked) {
      return jsonResult({ error: `Comando bloqueado por segurança: ${blocked}` });
    }

    if (!isReadOnlyCommand(command)) {
      const preview = confirmRequired(confirm, {
        tool: 'vps_run_command',
        command: command.slice(0, 500),
        note: 'Comando considerado mutativo/complexo.',
      });
      if (preview) return preview;
    }

    await auditLog('vps_run_command', { command: command.slice(0, 500), confirmed: confirm === true });
    try {
      const { stdout, stderr } = await execAsync(command, { timeout: timeoutMs, maxBuffer: 20 * 1024 * 1024 });
      return jsonResult({ stdout: stdout || '(sem saída)', stderr: stderr || '' });
    } catch (err) {
      return jsonResult({ error: err.message, stdout: err.stdout || '', stderr: err.stderr || '' });
    }
  }
);

mcp.tool(
  'vps_read_file',
  'Lê o conteúdo de um arquivo de texto na VPS.',
  {
    path: z.string().describe('Caminho absoluto do arquivo na VPS'),
  },
  async ({ path }) => {
    if (!isPathAllowed(path, READ_PATH_PREFIXES)) {
      return jsonResult({ error: `Leitura bloqueada fora dos caminhos permitidos: ${path}` });
    }
    try {
      const content = await readFile(path, 'utf-8');
      return jsonResult({ content, path });
    } catch (err) {
      return jsonResult({ error: `Não foi possível ler: ${err.message}` });
    }
  }
);

mcp.tool(
  'vps_write_file',
  'Escreve arquivo sob /root/servidor_tcp ou /tmp. Exige confirm: true. Faz backup automático se o arquivo existir.',
  {
    path: z.string().describe('Caminho absoluto do arquivo na VPS'),
    content: z.string().describe('Conteúdo (texto ou base64)'),
    encoding: z.enum(['utf8', 'base64']).optional().describe('utf8 (padrão) ou base64'),
    confirm: z.boolean().optional().describe('true para escrever'),
  },
  async ({ path, content, encoding = 'utf8', confirm }) => {
    if (!isPathAllowed(path, WRITE_PATH_PREFIXES)) {
      return jsonResult({ error: `Escrita bloqueada fora de ${WRITE_PATH_PREFIXES.join(', ')}: ${path}` });
    }
    const preview = confirmRequired(confirm, {
      tool: 'vps_write_file',
      path,
      encoding,
      bytes: Buffer.byteLength(content),
      willBackup: existsSync(path),
    });
    if (preview) return preview;

    try {
      const backup = await writeWithBackup(path, content, { encoding });
      const bytes = encoding === 'base64'
        ? Buffer.from(content, 'base64').length
        : Buffer.byteLength(content);
      await auditLog('vps_write_file', { path, bytes, encoding, backup });
      return jsonResult({ success: true, path, bytes, encoding, backup });
    } catch (err) {
      return jsonResult({ error: `Não foi possível escrever: ${err.message}` });
    }
  }
);

mcp.tool(
  'vps_deploy_file',
  'Deploy de arquivo em /root/servidor_tcp: backup → write → restart opcional. Exige confirm: true.',
  {
    path: z.string().describe('Caminho absoluto sob /root/servidor_tcp'),
    content: z.string().describe('Conteúdo (texto ou base64)'),
    encoding: z.enum(['utf8', 'base64']).optional().describe('utf8 (padrão) ou base64'),
    restartApi: z.boolean().optional().describe('Se true, pm2 restart server após gravar'),
    confirm: z.boolean().optional().describe('true para executar'),
  },
  async ({ path, content, encoding = 'utf8', restartApi = false, confirm }) => {
    if (!isPathAllowed(path, WRITE_PATH_PREFIXES) || path.includes('/logs/mcp-backups')) {
      return jsonResult({ error: `Deploy bloqueado para: ${path}` });
    }
    const preview = confirmRequired(confirm, {
      tool: 'vps_deploy_file',
      path,
      encoding,
      restartApi,
      bytes: Buffer.byteLength(content),
      willBackup: existsSync(path),
    });
    if (preview) return preview;

    try {
      const backup = await writeWithBackup(path, content, { encoding });
      const bytes = encoding === 'base64'
        ? Buffer.from(content, 'base64').length
        : Buffer.byteLength(content);
      let restart = null;
      if (restartApi) {
        const r = await execAsync('pm2 restart server', { timeout: 20000 });
        restart = r.stdout.trim();
      }
      await auditLog('vps_deploy_file', { path, bytes, encoding, backup, restartApi });
      return jsonResult({ success: true, path, bytes, encoding, backup, restart });
    } catch (err) {
      await auditLog('vps_deploy_file', { path, error: err.message });
      return jsonResult({ error: err.message });
    }
  }
);

mcp.tool(
  'vps_list_dir',
  'Lista os arquivos e subdiretórios de uma pasta na VPS.',
  {
    path: z.string().describe('Caminho absoluto da pasta na VPS'),
  },
  async ({ path }) => {
    try {
      const entries = await readdir(path);
      const details = await Promise.all(entries.map(async (name) => {
        const fullPath = `${path}/${name}`;
        try {
          const s = await stat(fullPath);
          return { name, type: s.isDirectory() ? 'dir' : 'file', size: s.size };
        } catch {
          return { name, type: 'unknown' };
        }
      }));
      return jsonResult({ path, entries: details });
    } catch (err) {
      return jsonResult({ error: `Não foi possível listar: ${err.message}` });
    }
  }
);

mcp.tool(
  'vps_get_logs',
  'Retorna as últimas 50 linhas dos logs do PM2, do Traccar, do Nginx ou dos backups na VPS.',
  {
    source: z.enum(['pm2_out', 'pm2_err', 'traccar', 'nginx_access', 'nginx_error', 'backup']).describe('Fonte dos logs'),
  },
  async ({ source }) => {
    const logPaths = {
      pm2_out: '/root/.pm2/logs/server-out.log',
      pm2_err: '/root/.pm2/logs/server-error.log',
      nginx_access: '/var/log/nginx/access.log',
      nginx_error: '/var/log/nginx/error.log',
      backup: '/var/log/backup_postgres.log',
    };

    try {
      let output;
      if (source === 'traccar') {
        const { stdout } = await execAsync('docker logs traccar --tail 50 2>&1');
        output = stdout;
      } else {
        const logPath = logPaths[source];
        if (!logPath || !existsSync(logPath)) {
          return jsonResult({ error: `Log não encontrado: ${logPath}` });
        }
        const { stdout } = await execAsync(`tail -n 50 "${logPath}"`);
        output = stdout;
      }
      return jsonResult({ source, lines: output });
    } catch (err) {
      return jsonResult({ error: err.message });
    }
  }
);

mcp.tool(
  'vps_health',
  'Retorna o diagnóstico de uso de RAM, disco, status do PM2, Docker e Fail2Ban.',
  {},
  async () => {
    try {
      const [mem, disk, docker, pm2, fail2ban] = await Promise.all([
        execAsync('free -h').then((r) => r.stdout),
        execAsync('df -h /').then((r) => r.stdout),
        execAsync('docker ps --format "{{.Names}}: {{.Status}}"').then((r) => r.stdout),
        execAsync('pm2 jlist').then((r) => {
          const list = JSON.parse(r.stdout);
          return list.map((p) => ({ name: p.name, status: p.pm2_env.status }));
        }),
        execAsync('fail2ban-client status').then((r) => r.stdout).catch(() => 'Fail2Ban não disponível'),
      ]);
      return jsonResult({ memory: mem, disk, docker, pm2, fail2ban });
    } catch (err) {
      return jsonResult({ error: err.message });
    }
  }
);

mcp.tool(
  'vps_restart_service',
  'Reinicia api, traccar, postgres ou nginx. Exige confirm: true.',
  {
    service: z.enum(['api', 'traccar', 'postgres', 'nginx']).describe('Nome do serviço a reiniciar'),
    confirm: z.boolean().optional().describe('true para reiniciar'),
  },
  async ({ service, confirm }) => {
    const preview = confirmRequired(confirm, { tool: 'vps_restart_service', service });
    if (preview) return preview;

    const commands = {
      api: 'pm2 restart server',
      traccar: 'docker restart traccar',
      postgres: 'docker restart flowos-postgres',
      nginx: 'systemctl restart nginx',
    };
    try {
      const { stdout } = await execAsync(commands[service], { timeout: 30000 });
      await auditLog('vps_restart_service', { service });
      return jsonResult({ success: true, service, stdout: stdout.trim() });
    } catch (err) {
      return jsonResult({ error: err.message });
    }
  }
);

mcp.tool(
  'vps_db_query',
  'SELECT no banco guardian (Sentinela/Barber/Grill). Somente leitura.',
  {
    query: z.string().describe('Consulta SQL SELECT a executar'),
  },
  async ({ query }) => {
    if (!isReadOnlySql(query)) {
      return jsonResult({ error: 'Apenas SELECT/WITH de leitura. Para mutação use vps_db_exec com confirm: true.' });
    }
    try {
      const result = await pool.query(query);
      return jsonResult({ rows: result.rows, rowCount: result.rowCount });
    } catch (err) {
      return jsonResult({ error: err.message });
    }
  }
);

mcp.tool(
  'vps_db_exec',
  'SQL livre no banco guardian (INSERT/UPDATE/DELETE/DDL). Exige confirm: true.',
  {
    query: z.string().describe('SQL a executar'),
    confirm: z.boolean().optional().describe('true para executar'),
  },
  async ({ query, confirm }) => {
    const preview = confirmRequired(confirm, {
      tool: 'vps_db_exec',
      query: query.slice(0, 500),
      database: 'db_guardian (pool padrão)',
    });
    if (preview) return preview;

    try {
      const result = await pool.query(query);
      await auditLog('vps_db_exec', { query: query.slice(0, 500), rowCount: result.rowCount });
      return jsonResult({
        success: true,
        rowCount: result.rowCount,
        rows: result.rows?.slice?.(0, 100) ?? result.rows,
        command: result.command,
      });
    } catch (err) {
      await auditLog('vps_db_exec', { error: err.message, query: query.slice(0, 200) });
      return jsonResult({ error: err.message });
    }
  }
);

mcp.tool(
  'vps_disk_cleanup',
  'Limpa cache PM2, Docker prune e apt autoremove. Exige confirm: true.',
  {
    confirm: z.boolean().optional().describe('true para executar'),
  },
  async ({ confirm }) => {
    const preview = confirmRequired(confirm, { tool: 'vps_disk_cleanup' });
    if (preview) return preview;

    try {
      const pm2Flush = await execAsync('pm2 flush').then((r) => r.stdout.trim()).catch(() => 'Erro pm2 flush');
      const dockerPrune = await execAsync('docker system prune -f').then((r) => r.stdout.trim()).catch(() => 'Erro docker prune');
      const aptClean = await execAsync('apt-get autoclean && apt-get autoremove -y').then((r) => r.stdout.trim()).catch(() => 'Erro apt-get');
      await auditLog('vps_disk_cleanup', { ok: true });
      return jsonResult({ success: true, pm2: pm2Flush, docker: dockerPrune, system: aptClean });
    } catch (err) {
      return jsonResult({ error: err.message });
    }
  }
);

mcp.tool(
  'vps_backup_path',
  'Copia um arquivo para logs/mcp-backups com timestamp. Exige confirm: true.',
  {
    path: z.string().describe('Arquivo a respaldar'),
    confirm: z.boolean().optional().describe('true para executar'),
  },
  async ({ path, confirm }) => {
    if (!isPathAllowed(path, READ_PATH_PREFIXES)) {
      return jsonResult({ error: `Path fora do permitido: ${path}` });
    }
    const preview = confirmRequired(confirm, { tool: 'vps_backup_path', path });
    if (preview) return preview;
    try {
      const backup = await backupFile(path);
      await auditLog('vps_backup_path', { path, backup });
      return jsonResult({ success: true, path, backup });
    } catch (err) {
      return jsonResult({ error: err.message });
    }
  }
);

mcp.tool(
  'vps_list_releases',
  'Lista artefatos em /root/servidor_tcp/.releases (hotfix/CI).',
  {},
  async () => {
    try {
      await mkdir(RELEASES_DIR, { recursive: true });
      const entries = await readdir(RELEASES_DIR);
      const details = await Promise.all(entries.map(async (name) => {
        try {
          const s = await stat(join(RELEASES_DIR, name));
          return { name, size: s.size, mtime: s.mtime.toISOString() };
        } catch {
          return { name, size: null };
        }
      }));
      return jsonResult({ releasesDir: RELEASES_DIR, entries: details });
    } catch (err) {
      return jsonResult({ error: err.message });
    }
  }
);

mcp.tool(
  'vps_stage_release',
  'Envia artefato .tgz/.tar.gz para .releases/ (staging). Exige confirm: true. Depois use vps_deploy_release.',
  {
    artifact: z.string().describe('Nome do arquivo, ex: hotfix-20260906.tgz'),
    contentBase64: z.string().describe('Conteúdo do tarball em base64'),
    confirm: z.boolean().optional().describe('true para gravar'),
  },
  async ({ artifact, contentBase64, confirm }) => {
    const name = safeReleaseName(artifact);
    if (!name) {
      return jsonResult({ error: 'artifact inválido. Use apenas nome.tgz ou nome.tar.gz' });
    }
    const preview = confirmRequired(confirm, {
      tool: 'vps_stage_release',
      artifact: name,
      bytes: Buffer.byteLength(contentBase64),
    });
    if (preview) return preview;

    try {
      await mkdir(RELEASES_DIR, { recursive: true });
      const dest = join(RELEASES_DIR, name);
      const buf = Buffer.from(contentBase64, 'base64');
      if (buf.length > HOTFIX_MAX_BYTES) {
        return jsonResult({ error: `Artefato > ${HOTFIX_MAX_BYTES} bytes` });
      }
      const backup = await writeWithBackup(dest, contentBase64, { encoding: 'base64' });
      await auditLog('vps_stage_release', { artifact: name, bytes: buf.length, backup });
      return jsonResult({ success: true, path: dest, bytes: buf.length, backup });
    } catch (err) {
      return jsonResult({ error: err.message });
    }
  }
);

mcp.tool(
  'vps_deploy_release',
  'Aplica artefato de .releases/ na VPS: backup → extract → restart opcional. Hotfix seguro. Exige confirm: true.',
  {
    artifact: z.string().describe('Nome em .releases/, ex: hotfix-20260906.tgz'),
    restartApi: z.boolean().optional().describe('pm2 restart server (padrão true)'),
    npmInstall: z.boolean().optional().describe('npm install --omit=dev após extract (padrão false)'),
    confirm: z.boolean().optional().describe('true para aplicar'),
  },
  async ({ artifact, restartApi = true, npmInstall = false, confirm }) => {
    const name = safeReleaseName(artifact);
    if (!name) {
      return jsonResult({ error: 'artifact inválido. Use apenas nome.tgz ou nome.tar.gz' });
    }
    const archive = join(RELEASES_DIR, name);
    if (!existsSync(archive)) {
      return jsonResult({ error: `Artefato não encontrado: ${archive}. Use vps_list_releases / vps_stage_release.` });
    }
    const preview = confirmRequired(confirm, {
      tool: 'vps_deploy_release',
      artifact: name,
      restartApi,
      npmInstall,
    });
    if (preview) return preview;

    try {
      await mkdir(BACKUP_DIR, { recursive: true });
      const stamp = new Date().toISOString().replace(/[:.]/g, '-');
      const snap = join(BACKUP_DIR, `pre-release-${stamp}.tgz`);
      await execAsync(
        `tar czf "${snap}" -C "${SERVER_ROOT}" --exclude=node_modules --exclude=.releases --exclude=logs/mcp-backups src package.json package-lock.json 2>/dev/null || tar czf "${snap}" -C "${SERVER_ROOT}" src`,
        { timeout: 120000 }
      );
      await execAsync(`tar xzf "${archive}" -C "${SERVER_ROOT}"`, { timeout: 120000 });

      let installOut = null;
      if (npmInstall) {
        const inst = await execAsync(`cd "${SERVER_ROOT}" && npm install --omit=dev`, { timeout: 180000 });
        installOut = inst.stdout.trim().slice(-500);
      }

      let restart = null;
      if (restartApi) {
        const r = await execAsync('pm2 restart server', { timeout: 20000 });
        restart = r.stdout.trim();
      }

      await auditLog('vps_deploy_release', { artifact: name, snap, restartApi, npmInstall });
      return jsonResult({ success: true, artifact: name, snapshot: snap, install: installOut, restart });
    } catch (err) {
      await auditLog('vps_deploy_release', { artifact: name, error: err.message });
      return jsonResult({ error: err.message, stderr: err.stderr || '' });
    }
  }
);

mcp.tool(
  'vps_hotfix_bundle',
  'Hotfix rápido: grava vários arquivos relativos a /root/servidor_tcp com backup + confirm único + restart opcional.',
  {
    files: z.array(z.object({
      path: z.string().describe('Caminho relativo, ex: src/routes/foo.js'),
      content: z.string(),
      encoding: z.enum(['utf8', 'base64']).optional(),
    })).min(1).max(HOTFIX_MAX_FILES),
    restartApi: z.boolean().optional().describe('pm2 restart após gravar (padrão true)'),
    confirm: z.boolean().optional().describe('true para aplicar'),
  },
  async ({ files, restartApi = true, confirm }) => {
    let totalBytes = 0;
    const normalized = [];
    for (const f of files) {
      if (!isSafeServerRelativePath(f.path)) {
        return jsonResult({ error: `Path inseguro: ${f.path}` });
      }
      const enc = f.encoding || 'utf8';
      const bytes = enc === 'base64' ? Buffer.from(f.content, 'base64').length : Buffer.byteLength(f.content);
      totalBytes += bytes;
      normalized.push({ rel: f.path.replace(/^\/+/, ''), abs: join(SERVER_ROOT, f.path.replace(/^\/+/, '')), content: f.content, encoding: enc, bytes });
    }
    if (totalBytes > HOTFIX_MAX_BYTES) {
      return jsonResult({ error: `Bundle > ${HOTFIX_MAX_BYTES} bytes` });
    }

    const preview = confirmRequired(confirm, {
      tool: 'vps_hotfix_bundle',
      fileCount: normalized.length,
      totalBytes,
      paths: normalized.map((n) => n.rel),
      restartApi,
    });
    if (preview) return preview;

    const written = [];
    try {
      for (const item of normalized) {
        const backup = await writeWithBackup(item.abs, item.content, { encoding: item.encoding });
        written.push({ path: item.abs, bytes: item.bytes, backup });
      }
      let restart = null;
      if (restartApi) {
        const r = await execAsync('pm2 restart server', { timeout: 20000 });
        restart = r.stdout.trim();
      }
      await auditLog('vps_hotfix_bundle', { fileCount: written.length, totalBytes, restartApi });
      return jsonResult({ success: true, written, restart });
    } catch (err) {
      await auditLog('vps_hotfix_bundle', { error: err.message, written });
      return jsonResult({ error: err.message, written });
    }
  }
);

registerFitflowTools(mcp, { execAsync, fitflowPool });

const VPS_TOOL_SCHEMAS = {
  vps_run_command: {
    type: 'object',
    properties: {
      command: { type: 'string', description: 'Comando shell a executar na VPS' },
      confirm: { type: 'boolean', description: 'true para comandos mutativos' },
      timeoutMs: { type: 'number', description: 'Timeout ms (até 300000)' },
    },
    required: ['command'],
  },
  vps_read_file: {
    type: 'object',
    properties: { path: { type: 'string', description: 'Caminho absoluto do arquivo na VPS' } },
    required: ['path'],
  },
  vps_write_file: {
    type: 'object',
    properties: {
      path: { type: 'string', description: 'Caminho absoluto' },
      content: { type: 'string', description: 'Conteúdo texto ou base64' },
      encoding: { type: 'string', enum: ['utf8', 'base64'] },
      confirm: { type: 'boolean', description: 'true para escrever' },
    },
    required: ['path', 'content'],
  },
  vps_deploy_file: {
    type: 'object',
    properties: {
      path: { type: 'string' },
      content: { type: 'string' },
      encoding: { type: 'string', enum: ['utf8', 'base64'] },
      restartApi: { type: 'boolean' },
      confirm: { type: 'boolean' },
    },
    required: ['path', 'content'],
  },
  vps_list_dir: {
    type: 'object',
    properties: { path: { type: 'string' } },
    required: ['path'],
  },
  vps_get_logs: {
    type: 'object',
    properties: {
      source: {
        type: 'string',
        enum: ['pm2_out', 'pm2_err', 'traccar', 'nginx_access', 'nginx_error', 'backup'],
      },
    },
    required: ['source'],
  },
  vps_health: { type: 'object', properties: {} },
  vps_restart_service: {
    type: 'object',
    properties: {
      service: { type: 'string', enum: ['api', 'traccar', 'postgres', 'nginx'] },
      confirm: { type: 'boolean' },
    },
    required: ['service'],
  },
  vps_db_query: {
    type: 'object',
    properties: { query: { type: 'string' } },
    required: ['query'],
  },
  vps_db_exec: {
    type: 'object',
    properties: {
      query: { type: 'string' },
      confirm: { type: 'boolean' },
    },
    required: ['query'],
  },
  vps_disk_cleanup: {
    type: 'object',
    properties: { confirm: { type: 'boolean' } },
  },
  vps_backup_path: {
    type: 'object',
    properties: {
      path: { type: 'string' },
      confirm: { type: 'boolean' },
    },
    required: ['path'],
  },
  vps_list_releases: { type: 'object', properties: {} },
  vps_stage_release: {
    type: 'object',
    properties: {
      artifact: { type: 'string' },
      contentBase64: { type: 'string' },
      confirm: { type: 'boolean' },
    },
    required: ['artifact', 'contentBase64'],
  },
  vps_deploy_release: {
    type: 'object',
    properties: {
      artifact: { type: 'string' },
      restartApi: { type: 'boolean' },
      npmInstall: { type: 'boolean' },
      confirm: { type: 'boolean' },
    },
    required: ['artifact'],
  },
  vps_hotfix_bundle: {
    type: 'object',
    properties: {
      files: {
        type: 'array',
        items: {
          type: 'object',
          properties: {
            path: { type: 'string' },
            content: { type: 'string' },
            encoding: { type: 'string', enum: ['utf8', 'base64'] },
          },
          required: ['path', 'content'],
        },
      },
      restartApi: { type: 'boolean' },
      confirm: { type: 'boolean' },
    },
    required: ['files'],
  },
};

export function createMcpRouter() {
  const router = express.Router();
  let sseTransport = null;
  let sseRole = 'read';

  router.use((req, res, next) => {
    const authHeader = req.headers['authorization'] || '';
    let token = authHeader.replace(/^Bearer\s+/i, '').trim();
    if (!token && req.query.token) {
      token = String(req.query.token);
    }

    const auth = resolveMcpAuth(token);
    if (!auth.ok) {
      console.warn(`[MCP] Acesso negado para o IP: ${clientIp(req)} (${auth.error})`);
      return res.status(auth.status).json({ error: auth.error });
    }

    const ip = clientIp(req);
    if (!isIpAllowed(ip, allowedIps)) {
      console.warn(`[MCP] IP bloqueado: ${ip}`);
      return res.status(403).json({ error: 'IP não autorizado para MCP' });
    }

    const rate = checkRateLimit(ip, auth.role);
    if (!rate.ok) {
      res.setHeader('Retry-After', String(rate.retryAfterSec));
      return res.status(429).json({
        error: 'Rate limit MCP excedido',
        role: auth.role,
        limit: rate.limit,
        retryAfterSec: rate.retryAfterSec,
      });
    }

    req.mcpRole = auth.role;
    req.mcpIp = ip;
    next();
  });

  router.get('/', async (req, res) => {
    const token = req.query.token;
    const postPath = `/mcp/messages?token=${token}`;
    sseRole = req.mcpRole || 'read';

    console.log(`[MCP] 🔌 SSE ${req.mcpIp} role=${sseRole}`);

    try {
      await mcp.close();
    } catch {
      // sem conexão prévia
    }

    sseTransport = new SSEServerTransport(postPath, res);

    try {
      await mcp.connect(sseTransport);
    } catch (err) {
      console.error(`[MCP] ❌ Erro SSE ${req.mcpIp}:`, err.message);
      if (!res.headersSent) {
        res.status(500).end('Erro ao iniciar SSE');
      }
      return;
    }

    const keepAliveInterval = setInterval(() => {
      if (res.writable && !res.writableEnded) {
        res.write(': ping\n\n');
      } else {
        clearInterval(keepAliveInterval);
      }
    }, 30000);

    req.on('close', async () => {
      console.log(`[MCP] 🔌 SSE fechada ${req.mcpIp}`);
      clearInterval(keepAliveInterval);
      try {
        if (sseTransport) {
          await mcp.close();
          sseTransport = null;
        }
      } catch {
        // ignore
      }
    });
  });

  router.post('/messages', async (req, res) => {
    if (!sseTransport) {
      return res.status(400).json({ error: 'Conexão SSE ativa não encontrada' });
    }
    try {
      await sseTransport.handlePostMessage(req, res);
    } catch (err) {
      console.error(`[MCP] ❌ Erro no envio do POST:`, err.message);
      if (!res.headersSent) {
        res.status(500).json({ error: err.message });
      }
    }
  });

  router.post('/exec', express.json({ limit: '15mb' }), async (req, res) => {
    const { tool: toolName, arguments: args } = req.body;
    if (!toolName) {
      return res.status(400).json({ error: 'Ferramenta não especificada' });
    }

    if (!canUseTool(req.mcpRole, toolName)) {
      await auditLog('mcp_denied_tool', { tool: toolName, role: req.mcpRole, ip: req.mcpIp });
      return res.status(403).json({
        error: `Tool '${toolName}' exige token de mutação (MCP_SECRET_TOKEN)`,
        role: req.mcpRole,
      });
    }

    const tool = mcp._registeredTools[toolName];
    if (!tool) {
      return res.status(404).json({ error: `Ferramenta ${toolName} não encontrada` });
    }

    console.log(`[MCP REST] ${req.mcpIp} role=${req.mcpRole} tool=${toolName}`);

    try {
      const result = await tool.handler(args || {});
      res.json(result);
    } catch (err) {
      console.error(`[MCP REST] ❌ Erro ao executar ${toolName}:`, err.message);
      res.status(500).json({ error: err.message });
    }
  });

  router.get('/tools', (req, res) => {
    try {
      const schemas = { ...VPS_TOOL_SCHEMAS, ...FITFLOW_TOOL_SCHEMAS };
      const list = Object.entries(mcp._registeredTools)
        .filter(([name]) => canUseTool(req.mcpRole, name))
        .map(([name, tool]) => ({
          name,
          description: tool.description || '',
          inputSchema: schemas[name] || { type: 'object', properties: {} },
        }));
      res.json({
        role: req.mcpRole,
        security: {
          ipAllowlist: Boolean(allowedIps?.length),
          rateLimit: true,
          dualToken: Boolean(process.env.MCP_READONLY_TOKEN),
        },
        tools: list,
      });
    } catch (err) {
      res.status(500).json({ error: err.message });
    }
  });

  return router;
}
