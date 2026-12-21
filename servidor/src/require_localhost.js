// Protege as rotas /internal: só valem chamadas diretas da própria máquina ou dos
// containers Docker. Pedido que passou pelo Nginx chega como 127.0.0.1, mas sempre
// traz X-Real-IP / X-Forwarded-For — por isso qualquer um desses cabeçalhos é recusado.

// Só faixas privadas: 172.16.0.0/12 (não "172.*", que inclui IPs públicos).
const PRIVATE_IPV4 = /^(127\.|10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/;

export function isInternalRequest(req) {
  if (req.headers['x-forwarded-for'] || req.headers['x-real-ip']) return false;
  const ip = (req.socket?.remoteAddress || '').replace(/^::ffff:/, '');
  return ip === '::1' || PRIVATE_IPV4.test(ip);
}

export function requireLocalhost(req, res, next) {
  if (isInternalRequest(req)) return next();
  console.warn(`[Server] Rota interna bloqueada: ${req.method} ${req.originalUrl} de ${req.socket?.remoteAddress}`);
  return res.status(403).json({ error: 'Acesso restrito ao localhost/Docker' });
}
