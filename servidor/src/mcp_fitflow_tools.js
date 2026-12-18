import { z } from 'zod';
import { existsSync } from 'fs';
import { readFile } from 'fs/promises';
import { join } from 'path';
import {
  ADMIN_NODE_SCRIPTS,
  ADMIN_SCRIPTS_DIR,
  ADMIN_SQL_FILES,
  SERVER_ROOT,
  auditLog,
  isReadOnlySql,
  jsonResult,
  readAuditTail,
} from './mcp_helpers.js';

export function registerFitflowTools(mcp, { execAsync, fitflowPool }) {
  mcp.tool(
    'fitflow_api_status',
    'Diagnóstico da API FlowOS: status PM2, health HTTP local e últimas linhas de erro.',
    {},
    async () => {
      const result = { serverRoot: SERVER_ROOT, checks: {} };

      try {
        const pm2 = await execAsync('pm2 jlist');
        const list = JSON.parse(pm2.stdout);
        const server = list.find((p) => p.name === 'server');
        result.checks.pm2 = server
          ? { status: server.pm2_env?.status, restarts: server.pm2_env?.restart_time, uptime: server.pm2_env?.pm_uptime }
          : { error: 'processo server não encontrado no PM2' };
      } catch (err) {
        result.checks.pm2 = { error: err.message };
      }

      for (const port of [4000, 3000]) {
        try {
          const { stdout } = await execAsync(`curl -s -o /dev/null -w "%{http_code}" http://127.0.0.1:${port}/ 2>/dev/null || echo fail`);
          const code = stdout.trim();
          if (code !== 'fail' && code !== '000') {
            result.checks.http = { port, statusCode: code };
            break;
          }
        } catch {
          // tenta próxima porta
        }
      }

      try {
        const { stdout } = await execAsync('tail -n 25 /root/.pm2/logs/server-error.log');
        result.checks.recentErrors = stdout.trim().split('\n').slice(-25);
      } catch (err) {
        result.checks.recentErrors = { error: err.message };
      }

      await auditLog('fitflow_api_status', { ok: true });
      return jsonResult(result);
    }
  );

  mcp.tool(
    'fitflow_restart_api',
    'Reinicia apenas a API FlowOS (pm2 restart server). Preferir após deploy via GitHub Actions.',
    {
      reason: z.string().optional().describe('Motivo do restart (aparece no log de auditoria)'),
    },
    async ({ reason }) => {
      try {
        const { stdout } = await execAsync('pm2 restart server', { timeout: 20000 });
        await auditLog('fitflow_restart_api', { reason: reason || 'sem motivo informado', stdout: stdout.trim() });
        return jsonResult({ success: true, stdout: stdout.trim() });
      } catch (err) {
        await auditLog('fitflow_restart_api', { error: err.message });
        return jsonResult({ error: err.message, stderr: err.stderr || '' });
      }
    }
  );

  mcp.tool(
    'fitflow_refresh_api',
    'Roda npm install --omit=dev e reinicia a API. Use após o GitHub Actions ter enviado arquivos via rsync.',
    {},
    async () => {
      try {
        const install = await execAsync(`cd "${SERVER_ROOT}" && npm install --omit=dev`, { timeout: 120000 });
        const restart = await execAsync('pm2 restart server', { timeout: 20000 });
        await auditLog('fitflow_refresh_api', { success: true });
        return jsonResult({
          success: true,
          install: install.stdout.trim().slice(-500),
          restart: restart.stdout.trim(),
        });
      } catch (err) {
        await auditLog('fitflow_refresh_api', { error: err.message });
        return jsonResult({ error: err.message, stderr: err.stderr || '' });
      }
    }
  );

  mcp.tool(
    'fitflow_list_admin_scripts',
    'Lista scripts administrativos versionados permitidos para execução na VPS.',
    {},
    async () => {
      const nodeScripts = Object.entries(ADMIN_NODE_SCRIPTS).map(([name, meta]) => ({
        name,
        type: 'node',
        restartApi: meta.restartApi,
        exists: existsSync(join(ADMIN_SCRIPTS_DIR, name)),
      }));
      const sqlFiles = Object.entries(ADMIN_SQL_FILES).map(([name, meta]) => ({
        name,
        type: 'sql',
        database: meta.database,
        exists: existsSync(join(ADMIN_SCRIPTS_DIR, name)),
      }));
      return jsonResult({ scriptsDir: ADMIN_SCRIPTS_DIR, nodeScripts, sqlFiles });
    }
  );

  mcp.tool(
    'fitflow_run_admin_script',
    'Executa um script Node da whitelist em scripts/admin (sem shell livre).',
    {
      script: z.string().describe('Nome do arquivo, ex: migrate_imeis_to_traccar.js'),
      confirm: z.boolean().optional().describe('Deve ser true para executar'),
    },
    async ({ script, confirm }) => {
      const meta = ADMIN_NODE_SCRIPTS[script];
      if (!meta) {
        return jsonResult({ error: `Script não permitido: ${script}. Use fitflow_list_admin_scripts.` });
      }
      if (confirm !== true) {
        return jsonResult({
          preview: true,
          script,
          restartApi: meta.restartApi,
          message: 'Chame novamente com confirm: true para executar.',
        });
      }

      const scriptPath = join(ADMIN_SCRIPTS_DIR, script);
      if (!existsSync(scriptPath)) {
        return jsonResult({ error: `Arquivo não encontrado na VPS: ${scriptPath}` });
      }

      try {
        const { stdout, stderr } = await execAsync(`node "${scriptPath}"`, {
          timeout: 60000,
          cwd: ADMIN_SCRIPTS_DIR,
        });
        let restartOut = null;
        if (meta.restartApi) {
          const restart = await execAsync('pm2 restart server', { timeout: 20000 });
          restartOut = restart.stdout.trim();
        }
        await auditLog('fitflow_run_admin_script', { script, restartApi: meta.restartApi });
        return jsonResult({ success: true, script, stdout: stdout.trim(), stderr: stderr.trim(), restart: restartOut });
      } catch (err) {
        await auditLog('fitflow_run_admin_script', { script, error: err.message });
        return jsonResult({ error: err.message, stdout: err.stdout || '', stderr: err.stderr || '' });
      }
    }
  );

  mcp.tool(
    'fitflow_apply_sql',
    'Aplica um arquivo .sql da whitelist em scripts/admin via Docker Postgres.',
    {
      file: z.string().describe('Nome do arquivo SQL, ex: migrate_opem_members.sql'),
      confirm: z.boolean().optional().describe('Deve ser true para executar'),
    },
    async ({ file, confirm }) => {
      const meta = ADMIN_SQL_FILES[file];
      if (!meta) {
        return jsonResult({ error: `SQL não permitido: ${file}. Use fitflow_list_admin_scripts.` });
      }
      if (confirm !== true) {
        return jsonResult({
          preview: true,
          file,
          database: meta.database,
          message: 'Chame novamente com confirm: true para executar.',
        });
      }

      const sqlPath = join(ADMIN_SCRIPTS_DIR, file);
      if (!existsSync(sqlPath)) {
        return jsonResult({ error: `Arquivo não encontrado na VPS: ${sqlPath}` });
      }

      const sql = await readFile(sqlPath, 'utf-8');
      const preview = sql.trim().slice(0, 200);
      const cmd = `docker exec -i flowos-postgres psql -U flowos_user -d ${meta.database} -v ON_ERROR_STOP=1`;

      try {
        const { stdout, stderr } = await execAsync(`cat "${sqlPath}" | ${cmd}`, { timeout: 120000 });
        await auditLog('fitflow_apply_sql', { file, database: meta.database });
        return jsonResult({ success: true, file, database: meta.database, preview, stdout: stdout.trim(), stderr: stderr.trim() });
      } catch (err) {
        await auditLog('fitflow_apply_sql', { file, error: err.message });
        return jsonResult({ error: err.message, preview, stdout: err.stdout || '', stderr: err.stderr || '' });
      }
    }
  );

  mcp.tool(
    'fitflow_db_query',
    'SELECT no banco db_fitflow (PostgreSQL do FitFlow). Somente leitura.',
    {
      query: z.string().describe('Consulta SQL SELECT ou WITH'),
    },
    async ({ query }) => {
      if (!isReadOnlySql(query)) {
        return jsonResult({ error: 'Apenas SELECT/WITH de leitura. Para mutação use fitflow_db_exec com confirm: true.' });
      }
      try {
        const result = await fitflowPool.query(query);
        await auditLog('fitflow_db_query', { rowCount: result.rowCount });
        return jsonResult({ rows: result.rows, rowCount: result.rowCount });
      } catch (err) {
        return jsonResult({ error: err.message });
      }
    }
  );

  mcp.tool(
    'fitflow_db_exec',
    'SQL livre no db_fitflow (INSERT/UPDATE/DELETE/DDL). Exige confirm: true.',
    {
      query: z.string().describe('SQL a executar no db_fitflow'),
      confirm: z.boolean().optional().describe('true para executar'),
    },
    async ({ query, confirm }) => {
      if (confirm !== true) {
        return jsonResult({
          preview: true,
          tool: 'fitflow_db_exec',
          query: query.slice(0, 500),
          database: 'db_fitflow',
          message: 'Chame novamente com confirm: true para executar.',
        });
      }
      try {
        const result = await fitflowPool.query(query);
        await auditLog('fitflow_db_exec', { query: query.slice(0, 500), rowCount: result.rowCount });
        return jsonResult({
          success: true,
          rowCount: result.rowCount,
          rows: result.rows?.slice?.(0, 100) ?? result.rows,
          command: result.command,
        });
      } catch (err) {
        await auditLog('fitflow_db_exec', { error: err.message, query: query.slice(0, 200) });
        return jsonResult({ error: err.message });
      }
    }
  );

  mcp.tool(
    'fitflow_audit_tail',
    'Últimas entradas do log de auditoria do MCP (ações destrutivas e deploy).',
    {
      lines: z.number().int().min(1).max(100).optional().describe('Quantidade de linhas (padrão 30)'),
    },
    async ({ lines = 30 }) => {
      const entries = await readAuditTail(lines);
      return jsonResult({ count: entries.length, entries });
    }
  );
}

export const FITFLOW_TOOL_SCHEMAS = {
  fitflow_api_status: { type: 'object', properties: {} },
  fitflow_restart_api: {
    type: 'object',
    properties: { reason: { type: 'string', description: 'Motivo do restart' } },
  },
  fitflow_refresh_api: { type: 'object', properties: {} },
  fitflow_list_admin_scripts: { type: 'object', properties: {} },
  fitflow_run_admin_script: {
    type: 'object',
    properties: {
      script: { type: 'string', description: 'Nome do script na whitelist' },
      confirm: { type: 'boolean', description: 'true para executar' },
    },
    required: ['script'],
  },
  fitflow_apply_sql: {
    type: 'object',
    properties: {
      file: { type: 'string', description: 'Nome do arquivo SQL na whitelist' },
      confirm: { type: 'boolean', description: 'true para executar' },
    },
    required: ['file'],
  },
  fitflow_db_query: {
    type: 'object',
    properties: { query: { type: 'string', description: 'SELECT no db_fitflow' } },
    required: ['query'],
  },
  fitflow_db_exec: {
    type: 'object',
    properties: {
      query: { type: 'string', description: 'SQL livre no db_fitflow' },
      confirm: { type: 'boolean', description: 'true para executar' },
    },
    required: ['query'],
  },
  fitflow_audit_tail: {
    type: 'object',
    properties: { lines: { type: 'number', description: 'Linhas do log (1-100)' } },
  },
};
