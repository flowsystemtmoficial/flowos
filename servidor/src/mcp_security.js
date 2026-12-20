import crypto from 'crypto';

/** Tools permitidas com MCP_READONLY_TOKEN */
export const READ_TOOLS = new Set([
  'vps_read_file',
  'vps_list_dir',
  'vps_get_logs',
  'vps_health',
  'vps_db_query',
  'vps_list_releases',
  'fitflow_api_status',
  'fitflow_db_query',
  'fitflow_list_admin_scripts',
  'fitflow_audit_tail',
]);

export function resolveMcpAuth(token) {
  const mutate = process.env.MCP_SECRET_TOKEN || '';
  const read = process.env.MCP_READONLY_TOKEN || '';
  if (!mutate) return { ok: false, status: 503, error: 'MCP_SECRET_TOKEN não configurado no servidor' };
  if (!token) return { ok: false, status: 401, error: 'Token inválido ou ausente' };
  if (token === mutate) return { ok: true, role: 'mutate' };
  if (read && token === read) return { ok: true, role: 'read' };
  return { ok: false, status: 401, error: 'Token inválido ou ausente' };
}

export function clientIp(req) {
  const xff = req.headers['x-forwarded-for'];
  if (typeof xff === 'string' && xff.length) {
    return xff.split(',')[0].trim();
  }
  const ip = req.ip || req.socket?.remoteAddress || '';
  return ip.replace(/^::ffff:/, '');
}

export function parseAllowedIps() {
  const raw = (process.env.MCP_ALLOWED_IPS || '').trim();
  if (!raw) return null;
  return raw.split(',').map((s) => s.trim()).filter(Boolean);
}

export function isIpAllowed(ip, allowlist) {
  if (!allowlist || allowlist.length === 0) return true;
  if (!ip) return false;
  if (ip === '127.0.0.1' || ip === '::1') return true;
  return allowlist.some((entry) => ipMatches(ip, entry));
}

function ipMatches(ip, entry) {
  if (entry === ip) return true;
  if (entry.includes('/')) {
    return ipv4InCidr(ip, entry);
  }
  return false;
}

function ipv4InCidr(ip, cidr) {
  const [base, bitsStr] = cidr.split('/');
  const bits = Number(bitsStr);
  if (!/^\d+\.\d+\.\d+\.\d+$/.test(ip) || !/^\d+\.\d+\.\d+\.\d+$/.test(base) || !Number.isInteger(bits)) {
    return false;
  }
  const ipN = ipv4ToInt(ip);
  const baseN = ipv4ToInt(base);
  const mask = bits === 0 ? 0 : (~0 << (32 - bits)) >>> 0;
  return (ipN & mask) === (baseN & mask);
}

function ipv4ToInt(ip) {
  return ip.split('.').reduce((acc, o) => ((acc << 8) + Number(o)) >>> 0, 0);
}

export function createRateLimiter() {
  const buckets = new Map();
  const readLimit = Number(process.env.MCP_RATE_LIMIT_READ || 120);
  const mutateLimit = Number(process.env.MCP_RATE_LIMIT_MUTATE || 30);
  const windowMs = Number(process.env.MCP_RATE_WINDOW_MS || 60_000);

  return function checkRateLimit(ip, role) {
    const limit = role === 'mutate' ? mutateLimit : readLimit;
    const key = `${role}:${ip || 'unknown'}`;
    const now = Date.now();
    let bucket = buckets.get(key);
    if (!bucket || now - bucket.start >= windowMs) {
      bucket = { start: now, count: 0 };
      buckets.set(key, bucket);
    }
    bucket.count += 1;
    if (bucket.count > limit) {
      return {
        ok: false,
        retryAfterSec: Math.ceil((windowMs - (now - bucket.start)) / 1000),
        limit,
      };
    }
    return { ok: true, limit, remaining: limit - bucket.count };
  };
}

export function canUseTool(role, toolName) {
  if (role === 'mutate') return true;
  return READ_TOOLS.has(toolName);
}

/**
 * Token que o cliente (mcp-bridge) envia para cada ferramenta: diagnóstico usa o de leitura quando
 * ele existe. O servidor recusa qualquer escrita feita com o token de leitura.
 */
export function selectClientToken(toolName, { mutate, read }) {
  return read && READ_TOOLS.has(toolName) ? read : mutate;
}

export function generateToken() {
  return crypto.randomBytes(32).toString('hex');
}
