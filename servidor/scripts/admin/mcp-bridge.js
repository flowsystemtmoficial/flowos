#!/usr/bin/env node

// ============================================================
// mcp-bridge.js — Ponte Local MCP (Stdio para HTTPS POST)
// Conecta a IDE local (stdio) ao MCP remoto da VPS usando REST HTTP convencional.
// Evita quedas de conexão, buffers ou rate limits de SSE.
// ============================================================

import http from 'http';
import https from 'https';
import readline from 'readline';
import { URL } from 'url';
import { fileURLToPath } from 'url';
import dotenv from 'dotenv';
import { selectClientToken } from '../../src/mcp_security.js';

dotenv.config({ path: fileURLToPath(new URL('../../.env', import.meta.url)), quiet: true });

const targetUrlStr = process.argv[2] || process.env.MCP_SERVER_URL || 'https://api.fgaos.com.br/mcp';

if (!targetUrlStr) {
  console.error('❌ Erro: Forneça a URL do servidor MCP ou defina MCP_SERVER_URL.');
  console.error('Uso: node mcp-bridge.js [URL]');
  process.exit(1);
}

const targetUrl = new URL(targetUrlStr);
const isHttps = targetUrl.protocol === 'https:';
const client = isHttps ? https : http;
const origin = targetUrl.origin;
const urlToken = targetUrl.searchParams.get('token');
const token = urlToken || process.env.MCP_SECRET_TOKEN || '';
// Um ?token= explícito na URL vale para tudo. Sem ele, o diagnóstico usa o token de leitura, se houver.
const readToken = urlToken ? '' : process.env.MCP_READONLY_TOKEN || '';

if (!token) {
  console.error('❌ Erro: Token MCP ausente. Defina MCP_SECRET_TOKEN no .env ou passe ?token= na URL.');
  process.exit(1);
}

const TOOL_SCHEMAS = {};

// Helper para fazer requisições HTTP normais (sem conexão persistente) à VPS
function makeRequest(path, method, body = null, authToken = token) {
  return new Promise((resolve, reject) => {
    // Monta a URL completa para a rota de destino
    const url = new URL(path, origin);
    
    const options = {
      hostname: url.hostname,
      port: url.port || (url.protocol === 'https:' ? 443 : 80),
      path: url.pathname + url.search,
      method: method,
      headers: {
        'Authorization': `Bearer ${authToken}`,
      }
    };
    
    if (body) {
      options.headers['Content-Type'] = 'application/json';
    }

    const req = client.request(options, (res) => {
      let data = '';
      res.on('data', (chunk) => { data += chunk; });
      res.on('end', () => {
        if (res.statusCode >= 200 && res.statusCode < 300) {
          try {
            resolve(JSON.parse(data));
          } catch (e) {
            reject(new Error(`Falha ao decodificar JSON da VPS: ${data}`));
          }
        } else {
          reject(new Error(`Erro HTTP ${res.statusCode} retornado pela VPS: ${data}`));
        }
      });
    });

    req.on('error', (e) => reject(e));
    
    if (body) {
      req.write(JSON.stringify(body));
    }
    req.end();
  });
}

// Armazena a lista de ferramentas que buscaremos dinamicamente na inicialização
let toolsList = [];
const toolsReady = initTools();

async function initTools() {
  try {
    const response = await makeRequest('/mcp/tools', 'GET');
    toolsList = (response.tools || []).map((tool) => ({
      name: tool.name,
      description: tool.description || '',
      inputSchema: tool.inputSchema || { type: 'object', properties: {} },
    }));
  } catch (err) {
    console.error(`[Bridge Error] Falha ao carregar as ferramentas da VPS: ${err.message}`);
    process.exit(1);
  }
}

// Configuração de interface de leitura Stdio (JSON-RPC)
const rl = readline.createInterface({
  input: process.stdin,
  output: process.stdout,
  terminal: false
});

function sendResponse(response) {
  process.stdout.write(JSON.stringify(response) + '\n');
}

rl.on('line', async (line) => {
  if (!line.trim()) return;
  await toolsReady;
  try {
    const request = JSON.parse(line);
    const { id, method, params } = request;

    if (method === 'initialize') {
      sendResponse({
        jsonrpc: '2.0',
        id,
        result: {
          protocolVersion: '2024-11-05',
          capabilities: {
            tools: {}
          },
          serverInfo: {
            name: 'fgaos-vps-local-bridge',
            version: '2.0.0'
          }
        }
      });
    } else if (method === 'notifications/initialized') {
      // Notificações não exigem resposta
    } else if (method === 'ping') {
      sendResponse({ jsonrpc: '2.0', id, result: {} });
    } else if (method === 'resources/list') {
      sendResponse({ jsonrpc: '2.0', id, result: { resources: [] } });
    } else if (method === 'prompts/list') {
      sendResponse({ jsonrpc: '2.0', id, result: { prompts: [] } });
    } else if (method === 'tools/list') {
      sendResponse({
        jsonrpc: '2.0',
        id,
        result: {
          tools: toolsList
        }
      });
    } else if (method === 'tools/call') {
      const toolName = params.name;
      const args = params.arguments || {};
      
      try {
        const result = await makeRequest('/mcp/exec', 'POST', {
          tool: toolName,
          arguments: args
        }, selectClientToken(toolName, { mutate: token, read: readToken }));
        sendResponse({
          jsonrpc: '2.0',
          id,
          result
        });
      } catch (err) {
        sendResponse({
          jsonrpc: '2.0',
          id,
          error: {
            code: -32603,
            message: err.message
          }
        });
      }
    } else {
      // Método não implementado
      if (id !== undefined) {
        sendResponse({
          jsonrpc: '2.0',
          id,
          error: {
            code: -32601,
            message: `Método não encontrado: ${method}`
          }
        });
      }
    }
  } catch (err) {
    console.error(`[Bridge Error] Falha ao processar linha: ${err.message}`);
  }
});

// toolsReady resolve quando a lista de ferramentas estiver carregada
