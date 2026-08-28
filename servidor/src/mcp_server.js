// ============================================================
// mcp_server.js — MCP HTTP Server Oficial com SDK do MCP e Zod
// Expõe ferramentas da VPS usando SSEServerTransport nativo.
// ============================================================

import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { SSEServerTransport } from '@modelcontextprotocol/sdk/server/sse.js';
import { z } from 'zod';
import { exec } from 'child_process';
import { promisify } from 'util';
import { readFile, writeFile, readdir, stat } from 'fs/promises';
import { existsSync } from 'fs';
import express from 'express';
import { pool } from './db.js';
import { fitflowPool } from './db_fitflow.js';
import { auditLog, isPathAllowed, jsonResult, READ_PATH_PREFIXES, WRITE_PATH_PREFIXES } from './mcp_helpers.js';
import { registerFitflowTools, FITFLOW_TOOL_SCHEMAS } from './mcp_fitflow_tools.js';

const execAsync = promisify(exec);

// ── 1. Cria o Servidor MCP Oficial ───────────────────────────────────────────
const mcp = new McpServer({
  name: 'fgaos-vps-mcp',
  version: '2.0.0',
});

// ── 2. Registro das Ferramentas (Tools) no SDK usando Zod ────────────────────

// vps_run_command — Executa qualquer comando shell com sanitização
mcp.tool(
  'vps_run_command',
  'Executa um comando shell na VPS e retorna stdout + stderr. Use para diagnósticos, logs ou reiniciar serviços.',
  {
    command: z.string().describe('Comando shell a executar na VPS')
  },
  async ({ command }) => {
    const blocked = ['rm -rf /', 'mkfs', 'dd if=/dev/zero', 'shutdown', 'halt'];
    if (blocked.some(b => command.includes(b))) {
      return jsonResult({ error: `Comando bloqueado por segurança: ${command}` });
    }
    await auditLog('vps_run_command', { command: command.slice(0, 200) });
    try {
      const { stdout, stderr } = await execAsync(command, { timeout: 15000 });
      return jsonResult({ stdout: stdout || '(sem saída)', stderr: stderr || '' });
    } catch (err) {
      return jsonResult({ error: err.message, stdout: err.stdout || '', stderr: err.stderr || '' });
    }
  }
);

// vps_read_file — Leitura de arquivos locais
mcp.tool(
  'vps_read_file',
  'Lê o conteúdo de um arquivo de texto na VPS.',
  {
    path: z.string().describe('Caminho absoluto do arquivo na VPS')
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

// vps_write_file — Escrita de arquivos locais
mcp.tool(
  'vps_write_file',
  'Escreve ou modifica um arquivo de texto na VPS.',
  {
    path: z.string().describe('Caminho absoluto do arquivo na VPS'),
    content: z.string().describe('Conteúdo a escrever')
  },
  async ({ path, content }) => {
    if (!isPathAllowed(path, WRITE_PATH_PREFIXES)) {
      return jsonResult({
        error: `Escrita bloqueada. Use fitflow_run_admin_script ou deploy via GitHub Actions. Caminho: ${path}`,
      });
    }
    try {
      await writeFile(path, content, 'utf-8');
      await auditLog('vps_write_file', { path, bytes: Buffer.byteLength(content) });
      return jsonResult({ success: true, path, bytes: Buffer.byteLength(content) });
    } catch (err) {
      return jsonResult({ error: `Não foi possível escrever: ${err.message}` });
    }
  }
);

// vps_list_dir — Listagem de diretórios
mcp.tool(
  'vps_list_dir',
  'Lista os arquivos e subdiretórios de uma pasta na VPS.',
  {
    path: z.string().describe('Caminho absoluto da pasta na VPS')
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
      return { content: [{ type: 'text', text: JSON.stringify({ path, entries: details }) }] };
    } catch (err) {
      return { content: [{ type: 'text', text: JSON.stringify({ error: `Não foi possível listar: ${err.message}` }) }] };
    }
  }
);

// vps_get_logs — Inspeciona logs
mcp.tool(
  'vps_get_logs',
  'Retorna as últimas 50 linhas dos logs do PM2, do Traccar, do Nginx ou dos backups na VPS.',
  {
    source: z.enum(['pm2_out', 'pm2_err', 'traccar', 'nginx_access', 'nginx_error', 'backup']).describe('Fonte dos logs')
  },
  async ({ source }) => {
    const logPaths = {
      pm2_out:      '/root/.pm2/logs/server-out.log',
      pm2_err:      '/root/.pm2/logs/server-error.log',
      nginx_access: '/var/log/nginx/access.log',
      nginx_error:  '/var/log/nginx/error.log',
      backup:       '/var/log/backup_postgres.log',
    };

    try {
      let output;
      if (source === 'traccar') {
        const { stdout } = await execAsync('docker logs traccar --tail 50 2>&1');
        output = stdout;
      } else {
        const logPath = logPaths[source];
        if (!logPath || !existsSync(logPath)) {
          return { content: [{ type: 'text', text: JSON.stringify({ error: `Log não encontrado: ${logPath}` }) }] };
        }
        const { stdout } = await execAsync(`tail -n 50 "${logPath}"`);
        output = stdout;
      }
      return { content: [{ type: 'text', text: JSON.stringify({ source, lines: output }) }] };
    } catch (err) {
      return { content: [{ type: 'text', text: JSON.stringify({ error: err.message }) }] };
    }
  }
);

// vps_health — Monitoramento de integridade
mcp.tool(
  'vps_health',
  'Retorna o diagnóstico de uso de RAM, disco, status do PM2, Docker e Fail2Ban.',
  {},
  async () => {
    try {
      const [mem, disk, docker, pm2, fail2ban] = await Promise.all([
        execAsync('free -h').then(r => r.stdout),
        execAsync('df -h /').then(r => r.stdout),
        execAsync('docker ps --format "{{.Names}}: {{.Status}}"').then(r => r.stdout),
        execAsync('pm2 jlist').then(r => {
          const list = JSON.parse(r.stdout);
          return list.map(p => ({ name: p.name, status: p.pm2_env.status }));
        }),
        execAsync('fail2ban-client status').then(r => r.stdout).catch(() => 'Fail2Ban não disponível'),
      ]);
      return { content: [{ type: 'text', text: JSON.stringify({ memory: mem, disk, docker, pm2, fail2ban }) }] };
    } catch (err) {
      return { content: [{ type: 'text', text: JSON.stringify({ error: err.message }) }] };
    }
  }
);

// vps_restart_service — Reinicia serviços isolados com segurança
mcp.tool(
  'vps_restart_service',
  'Reinicia com segurança um dos serviços do ecossistema FGAOS na VPS.',
  {
    service: z.enum(['api', 'traccar', 'postgres', 'nginx']).describe('Nome do serviço a reiniciar')
  },
  async ({ service }) => {
    try {
      let command;
      switch (service) {
        case 'api':
          command = 'pm2 restart server';
          break;
        case 'traccar':
          command = 'docker restart traccar';
          break;
        case 'postgres':
          command = 'docker restart flowos-postgres';
          break;
        case 'nginx':
          command = 'systemctl restart nginx';
          break;
      }
      const { stdout, stderr } = await execAsync(command, { timeout: 15000 });
      return {
        content: [{ type: 'text', text: JSON.stringify({ success: true, service, stdout: stdout.trim() }) }]
      };
    } catch (err) {
      return {
        content: [{ type: 'text', text: JSON.stringify({ error: err.message }) }]
      };
    }
  }
);

// vps_db_query — Executa SELECTs de diagnóstico direto no banco PostgreSQL local da VPS
mcp.tool(
  'vps_db_query',
  'Executa consultas SQL de leitura (SELECT) no banco de dados local da VPS (SentinelaGPS, BarberFlow, GrillFlow). Apenas SELECTs são permitidos por segurança.',
  {
    query: z.string().describe('Consulta SQL SELECT a executar')
  },
  async ({ query }) => {
    const trimmed = query.trim().toUpperCase();
    if (!trimmed.startsWith('SELECT') && !trimmed.startsWith('WITH')) {
      return {
        content: [{ type: 'text', text: JSON.stringify({ error: 'Operação não permitida. Apenas consultas SELECT ou WITH (somente leitura) são autorizadas via MCP.' }) }]
      };
    }
    try {
      const result = await pool.query(query);
      return {
        content: [{ type: 'text', text: JSON.stringify({ rows: result.rows, rowCount: result.rowCount }) }]
      };
    } catch (err) {
      return {
        content: [{ type: 'text', text: JSON.stringify({ error: err.message }) }]
      };
    }
  }
);

// vps_disk_cleanup — Roda rotinas de limpeza preventiva do espaço em disco
mcp.tool(
  'vps_disk_cleanup',
  'Roda rotinas de limpeza de cache, logs acumulados do PM2 e containers Docker inativos para liberar espaço em disco na VPS.',
  {},
  async () => {
    try {
      const pm2Flush = await execAsync('pm2 flush').then(r => r.stdout.trim()).catch(() => 'Erro pm2 flush');
      const dockerPrune = await execAsync('docker system prune -f').then(r => r.stdout.trim()).catch(() => 'Erro docker prune');
      const aptClean = await execAsync('apt-get autoclean && apt-get autoremove -y').then(r => r.stdout.trim()).catch(() => 'Erro apt-get');
      return {
        content: [{ type: 'text', text: JSON.stringify({ success: true, pm2: pm2Flush, docker: dockerPrune, system: aptClean }) }]
      };
    } catch (err) {
      return {
        content: [{ type: 'text', text: JSON.stringify({ error: err.message }) }]
      };
    }
  }
);

registerFitflowTools(mcp, { execAsync, fitflowPool });

// ── 3. Router de Integração com Express e SSE ──────────────────────────────────
export function createMcpRouter() {
  const router = express.Router();
  const MCP_TOKEN = process.env.MCP_SECRET_TOKEN;

  let sseTransport = null;

  // Middleware de Autenticação Unificado
  router.use((req, res, next) => {
    if (!MCP_TOKEN) {
      return res.status(503).json({ error: 'MCP_SECRET_TOKEN não configurado no servidor' });
    }
    const authHeader = req.headers['authorization'] || '';
    let token = authHeader.replace(/^Bearer\s+/i, '').trim();
    if (!token && req.query.token) {
      token = req.query.token;
    }
    if (!token || token !== MCP_TOKEN) {
      console.warn(`[MCP] Acesso negado para o IP: ${req.ip}`);
      return res.status(401).json({ error: 'Token inválido ou ausente' });
    }
    next();
  });

  // 1. GET /mcp — Abre canal SSE usando SSEServerTransport oficial do SDK
  router.get('/', async (req, res) => {
    const protocol = req.headers['x-forwarded-proto'] || req.protocol;
    const host = req.get('host');
    const token = req.query.token;

    // A URL que o transporte usará para indicar onde o cliente deve enviar POSTs
    const postPath = `/mcp/messages?token=${token}`;

    console.log(`[MCP] 🔌 Nova conexão SSE iniciada por ${req.ip}`);
    
    // Fecha conexão/transporte anterior de forma limpa se houver para evitar erro "Already connected"
    try {
      await mcp.close();
    } catch (err) {
      // Ignora se não havia conexão ativa
    }

    // Cria o transporte passando o caminho relativo para a rota POST e a resposta
    sseTransport = new SSEServerTransport(postPath, res);
    
    try {
      // Conecta o servidor MCP ao transporte oficial
      await mcp.connect(sseTransport);
    } catch (err) {
      console.error(`[MCP] ❌ Erro ao conectar transporte para o IP ${req.ip}:`, err.message);
      if (!res.headersSent) {
        res.status(500).end('Erro ao iniciar SSE');
      }
      return;
    }

    // Envia pings periódicos para evitar queda por inatividade (heartbeat / keep-alive)
    const keepAliveInterval = setInterval(() => {
      if (res.writable && !res.writableEnded) {
        res.write(": ping\n\n");
      } else {
        clearInterval(keepAliveInterval);
      }
    }, 30000);

    // Monitora fechamento da conexão para limpar recursos imediatamente
    req.on('close', async () => {
      console.log(`[MCP] 🔌 Conexão SSE fechada pelo cliente para o IP ${req.ip}`);
      clearInterval(keepAliveInterval);
      try {
        if (sseTransport) {
          await mcp.close();
          sseTransport = null;
        }
      } catch (err) {
        // Ignora erros ao fechar conexão inativa
      }
    });
  });

  // 2. POST /mcp/messages — Recebe mensagens JSON-RPC da IDE e delega ao transporte
  router.post('/messages', async (req, res) => {
    if (!sseTransport) {
      return res.status(400).json({ error: 'Conexão SSE ativa não encontrada' });
    }
    // O SDK oficial se encarrega de ler o corpo JSON-RPC do req, rodar a ferramenta e responder no SSE
    try {
      await sseTransport.handlePostMessage(req, res);
    } catch (err) {
      console.error(`[MCP] ❌ Erro no envio do POST:`, err.message);
      if (!res.headersSent) {
        res.status(500).json({ error: err.message });
      }
    }
  });

  // 3. POST /mcp/exec — Executa uma ferramenta diretamente por HTTP POST (sem SSE)
  router.post('/exec', express.json(), async (req, res) => {
    const { tool: toolName, arguments: args } = req.body;
    if (!toolName) {
      return res.status(400).json({ error: 'Ferramenta não especificada' });
    }

    const tool = mcp._registeredTools[toolName];
    if (!tool) {
      return res.status(404).json({ error: `Ferramenta ${toolName} não encontrada` });
    }

    console.log(`[MCP REST] 🛠️ Executando ferramenta ${toolName} via REST`);

    try {
      // Executa o handler da ferramenta diretamente
      const result = await tool.handler(args || {});
      res.json(result);
    } catch (err) {
      console.error(`[MCP REST] ❌ Erro ao executar ${toolName}:`, err.message);
      res.status(500).json({ error: err.message });
    }
  });

  // 4. GET /mcp/tools — Lista todas as ferramentas registradas e seus schemas
  router.get('/tools', (req, res) => {
    try {
      const schemas = {
        vps_run_command: {
          type: 'object',
          properties: {
            command: { type: 'string', description: 'Comando shell a executar na VPS' },
          },
          required: ['command'],
        },
        vps_read_file: {
          type: 'object',
          properties: {
            path: { type: 'string', description: 'Caminho absoluto do arquivo na VPS' },
          },
          required: ['path'],
        },
        vps_write_file: {
          type: 'object',
          properties: {
            path: { type: 'string', description: 'Caminho absoluto do arquivo na VPS' },
            content: { type: 'string', description: 'Conteúdo a escrever' },
          },
          required: ['path', 'content'],
        },
        vps_list_dir: {
          type: 'object',
          properties: {
            path: { type: 'string', description: 'Caminho absoluto da pasta na VPS' },
          },
          required: ['path'],
        },
        vps_get_logs: {
          type: 'object',
          properties: {
            source: {
              type: 'string',
              enum: ['pm2_out', 'pm2_err', 'traccar', 'nginx_access', 'nginx_error', 'backup'],
              description: 'Fonte dos logs',
            },
          },
          required: ['source'],
        },
        vps_health: { type: 'object', properties: {} },
        vps_restart_service: {
          type: 'object',
          properties: {
            service: {
              type: 'string',
              enum: ['api', 'traccar', 'postgres', 'nginx'],
              description: 'Nome do serviço a reiniciar',
            },
          },
          required: ['service'],
        },
        vps_db_query: {
          type: 'object',
          properties: {
            query: { type: 'string', description: 'Consulta SQL SELECT a executar' },
          },
          required: ['query'],
        },
        vps_disk_cleanup: { type: 'object', properties: {} },
        ...FITFLOW_TOOL_SCHEMAS,
      };

      const list = Object.entries(mcp._registeredTools).map(([name, tool]) => ({
        name,
        description: tool.description || '',
        inputSchema: schemas[name] || { type: 'object', properties: {} },
      }));
      res.json({ tools: list });
    } catch (err) {
      res.status(500).json({ error: err.message });
    }
  });

  return router;
}
