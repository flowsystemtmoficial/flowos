import crypto from 'crypto';

// Token para a GitHub Action publicar o feed do GrillFlow Desktop (sem login de admin).
// Quem o tem consegue mandar código novo para os PCs dos restaurantes, então: sem token
// configurado o caminho fica desligado, e tokens curtos são recusados.
export const MIN_PUBLISH_TOKEN_LENGTH = 32;

/**
 * Qual token vale para publicar. Mesma precedência da rota de APK (apk_download_routes.js):
 * DESKTOP_UPLOAD_TOKEN (dedicado, se existir) > APK_UPLOAD_TOKEN > MCP_SECRET_TOKEN.
 * Criar o DESKTOP_UPLOAD_TOKEN depois separa o desktop dos APKs sem mudar código.
 */
export function resolvePublishToken(env = process.env) {
  for (const key of ['DESKTOP_UPLOAD_TOKEN', 'APK_UPLOAD_TOKEN', 'MCP_SECRET_TOKEN']) {
    const value = env?.[key];
    if (typeof value === 'string' && value.trim() !== '') return value;
  }
  return '';
}

/** Compara o token recebido com o esperado em tempo constante. */
export function tokenMatches(provided, expected) {
  if (typeof expected !== 'string' || expected.length < MIN_PUBLISH_TOKEN_LENGTH) return false;
  if (typeof provided !== 'string' || provided.length === 0) return false;
  const a = crypto.createHash('sha256').update(provided).digest();
  const b = crypto.createHash('sha256').update(expected).digest();
  return crypto.timingSafeEqual(a, b);
}

/** O token de publicação está configurado e é forte o bastante para ser aceito? */
export function publishTokenConfigured(expected) {
  return typeof expected === 'string' && expected.length >= MIN_PUBLISH_TOKEN_LENGTH;
}
