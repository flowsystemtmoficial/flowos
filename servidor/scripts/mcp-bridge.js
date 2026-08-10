#!/usr/bin/env node

// ============================================================
// mcp-bridge.js — Ponte STDIO-para-SSE (MCP) em Node.js Puro
// Conecta a IDE local (stdio) ao MCP remoto da VPS (HTTPS/SSE).
//
// Evita falhas de npx, npm global ou dependências de rede locais.
// Funciona 100% de forma autônoma em qualquer ambiente.
// ============================================================

import http from 'http';
import https from 'https';
import readline from 'readline';
import { URL } from 'url';

const targetUrlStr = process.argv[2] || process.env.MCP_SERVER_URL;

if (!targetUrlStr) {
  console.error('❌ Erro: Forneça a URL do servidor MCP SSE.');
  console.error('Uso: node mcp-bridge.js <URL>');
  process.exit(1);
}

const targetUrl = new URL(targetUrlStr);
const isHttps = targetUrl.protocol === 'https:';
const client = isHttps ? https : http;

let postUrl = null;

// ── 1. Estabelece a conexão SSE com a VPS ────────────────────────────────────
function connectSSE() {
  const options = {
    method: 'GET',
    headers: {
      'Accept': 'text/event-stream',
      'Cache-Control': 'no-cache',
    }
  };

  const req = client.request(targetUrl, options, (res) => {
    if (res.statusCode !== 200) {
      console.error(`❌ Falha na conexão SSE: HTTP ${res.statusCode}`);
      process.exit(1);
    }

    let buffer = '';

    res.on('data', (chunk) => {
      buffer += chunk.toString();
      const lines = buffer.split('\n');
      
      // Guarda a última linha incompleta
      buffer = lines.pop();

      let currentEvent = null;

      for (const line of lines) {
        const trimmed = line.trim();
        if (trimmed.startsWith('event:')) {
          currentEvent = trimmed.replace(/^event:\s*/, '').trim();
        } else if (trimmed.startsWith('data:')) {
          const dataContent = trimmed.replace(/^data:\s*/, '').trim();
          
          if (currentEvent === 'endpoint' || !currentEvent) {
            try {
              const parsed = JSON.parse(dataContent);
              if (parsed.endpoint) {
                postUrl = new URL(parsed.endpoint);
                // Inicia a leitura do stdin da IDE assim que o endpoint POST estiver disponível
                startStdinListener();
              }
            } catch {
              // Se não for JSON, pode ser a URL direta ou caminho relativo
              if (dataContent.startsWith('http')) {
                postUrl = new URL(dataContent);
                startStdinListener();
              } else if (dataContent.startsWith('/')) {
                postUrl = new URL(dataContent, targetUrl.origin);
                startStdinListener();
              }
            }
          } else if (currentEvent === 'message' || currentEvent === 'message-raw') {
            // Repassa a resposta JSON-RPC vinda da VPS para a stdout (IDE local)
            console.log(dataContent);
          } else {
            // Em SSE genérico, mensagens sem nome de evento explícito
            if (dataContent.startsWith('{') && dataContent.endsWith('}')) {
              console.log(dataContent);
            }
          }
        } else if (trimmed === '') {
          currentEvent = null; // Reset para o próximo bloco de evento
        }
      }
    });

    res.on('end', () => {
      console.error('❌ Conexão SSE encerrada pela VPS. Reconectando...');
      process.exit(1);
    });
  });

  req.on('error', (err) => {
    console.error(`❌ Erro na conexão SSE: ${err.message}`);
    process.exit(1);
  });

  req.end();
}

// ── 2. Escuta mensagens da IDE (stdin) e envia via POST HTTP à VPS ───────────
let stdinStarted = false;
function startStdinListener() {
  if (stdinStarted) return;
  stdinStarted = true;

  const rl = readline.createInterface({
    input: process.stdin,
    output: process.stdout,
    terminal: false
  });

  rl.on('line', (line) => {
    const trimmed = line.trim();
    if (!trimmed) return;

    if (!postUrl) {
      console.error('⚠️ Post URL ainda não estabelecido pelo handshake SSE.');
      return;
    }

    // Envia o comando JSON-RPC via POST para a VPS
    sendPost(trimmed);
  });
}

function sendPost(payload) {
  const options = {
    hostname: postUrl.hostname,
    port: postUrl.port || (postUrl.protocol === 'https:' ? 443 : 80),
    path: postUrl.pathname + postUrl.search,
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'Content-Length': Buffer.byteLength(payload)
    }
  };

  const req = client.request(options, (res) => {
    if (res.statusCode >= 300) {
      let data = '';
      res.on('data', (chunk) => { data += chunk; });
      res.on('end', () => {
        console.error(`❌ Erro no envio do POST: HTTP ${res.statusCode} - ${data}`);
      });
    } else {
      res.resume();
    }
  });

  req.on('error', (err) => {
    console.error(`❌ Erro ao enviar mensagem POST: ${err.message}`);
  });

  req.write(payload);
  req.end();
}

// 🚀 Inicia a ponte
connectSSE();
