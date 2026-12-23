// Regras de segurança do upload emulado (/api/convex_upload) e do /uploads público.
//
// O POST continua aceitando chamadas sem login (diário da pagina/ e APKs antigos),
// mas só grava imagem, áudio, vídeo e PDF, reconhecidos pelos bytes e não pelo
// Content-Type. Documentos (Office, EPUB, texto) exigem uma URL assinada, que
// auth:generateUploadUrl só entrega a quem está logado.
import crypto from 'node:crypto';
import path from 'node:path';
import jwt from 'jsonwebtoken';
import { JWT_SECRET } from './jwt_secrets.js';

const GRANT_TTL_SECONDS = 15 * 60;
// Estes apps só enviam mídia; sem assinatura, a URL salva por eles não muda.
const MEDIA_ONLY_FLAVORS = new Set(['fitflow', 'imobgrowth']);

const signGrant = (exp) =>
  crypto.createHmac('sha256', JWT_SECRET).update(`upload:${exp}`).digest('base64url');

function isLoggedIn(req) {
  const header = req.headers.authorization || '';
  if (!header.startsWith('Bearer ')) return false;
  try {
    jwt.verify(header.substring(7), JWT_SECRET);
    return true;
  } catch {
    return false;
  }
}

// A assinatura vai no caminho, antes de /api/convex_upload, e não em ?query: os apps
// instalados montam a URL do arquivo com replace('/api/convex_upload', '') + '/uploads/<id>'.
export function buildUploadUrl(req, baseUrl) {
  const flavor = String(req.headers['x-app-flavor'] || '').toLowerCase();
  if (MEDIA_ONLY_FLAVORS.has(flavor) || !isLoggedIn(req)) return `${baseUrl}/api/convex_upload`;
  const exp = Math.floor(Date.now() / 1000) + GRANT_TTL_SECONDS;
  return `${baseUrl}/api/u/${exp}.${signGrant(exp)}/api/convex_upload`;
}

// Tira o prefixo /api/u/<assinatura> para o POST e o GET caírem nas rotas normais.
// O GET não valida a assinatura: o arquivo já é público em /uploads.
export function uploadGrantRewrite(req, res, next) {
  const match = req.url.match(/^\/api\/u\/(\d+\.[\w-]+)(\/(?:api\/convex_upload|uploads\/).*)$/);
  if (match) {
    req.uploadGrant = match[1];
    req.url = match[2];
  }
  next();
}

export function hasValidUploadGrant(req) {
  const [exp, signature] = String(req.uploadGrant || '').split('.');
  if (!signature || Number(exp) < Date.now() / 1000) return false;
  const expected = Buffer.from(signGrant(exp));
  const received = Buffer.from(signature);
  return expected.length === received.length && crypto.timingSafeEqual(expected, received);
}

function sniffMedia(bytes, mime) {
  const at = (offset, length) => bytes.toString('latin1', offset, offset + length);
  const hex = bytes.toString('hex', 0, 4);

  if (hex.startsWith('ffd8ff')) return 'jpg';
  if (hex === '89504e47') return 'png';
  if (at(0, 4) === 'GIF8') return 'gif';
  if (at(0, 2) === 'BM') return 'bmp';
  if (hex === '49492a00' || hex === '4d4d002a') return 'tiff';
  if (at(0, 4) === 'RIFF') {
    return { WEBP: 'webp', WAVE: 'wav', 'AVI ': 'avi' }[at(8, 4)] || null;
  }
  if (at(4, 4) === 'ftyp') {
    const brand = at(8, 4);
    if (/^(hei[cx]|hev[cx])$/.test(brand)) return 'heic';
    if (/^(mif1|msf1|heif)$/.test(brand)) return 'heif';
    if (/^avi[fs]$/.test(brand)) return 'avif';
    if (brand === 'qt  ') return 'mov';
    if (brand.startsWith('3g')) return '3gp';
    if (brand.startsWith('M4A') || mime.startsWith('audio/')) return 'm4a';
    return 'mp4';
  }
  if (['moov', 'mdat', 'wide', 'free'].includes(at(4, 4))) return 'mov';
  if (hex === '1a45dfa3') return 'webm';
  if (at(0, 4) === 'OggS') return 'ogg';
  if (at(0, 4) === 'fLaC') return 'flac';
  if (at(0, 4) === 'caff') return 'caf';
  if (at(0, 5) === '#!AMR') return 'amr';
  if (at(0, 3) === 'ID3') return 'mp3';
  if (bytes[0] === 0xff && (bytes[1] === 0xf1 || bytes[1] === 0xf9)) return 'aac';
  // Frame MPEG layer III sem cabeçalho ID3.
  if (bytes[0] === 0xff && (bytes[1] & 0xe6) === 0xe2) return 'mp3';
  if (at(0, 5) === '%PDF-') return 'pdf';
  return null;
}

const OFFICE_MIME = {
  'vnd.openxmlformats-officedocument.wordprocessingml.document': 'docx',
  'vnd.openxmlformats-officedocument.spreadsheetml.sheet': 'xlsx',
  'vnd.openxmlformats-officedocument.presentationml.presentation': 'pptx',
  'epub+zip': 'epub',
};
const TEXT_MIME = { 'text/plain': 'txt', 'text/markdown': 'md', 'text/csv': 'csv' };

function sniffDocument(bytes, mime) {
  if (TEXT_MIME[mime]) return bytes.includes(0) ? null : TEXT_MIME[mime];

  const subtype = mime.split('/')[1] || '';
  const declared = OFFICE_MIME[subtype] || subtype;
  const hex = bytes.toString('hex', 0, 4);

  if (hex === '504b0304') {
    return ['docx', 'xlsx', 'pptx', 'odt', 'ods', 'odp', 'epub', 'cbz'].includes(declared) ? declared : 'zip';
  }
  if (hex === 'd0cf11e0') return ['doc', 'xls', 'ppt'].includes(declared) ? declared : 'bin';
  if (bytes.toString('latin1', 0, 5) === '{\\rtf') return 'rtf';
  if (bytes.toString('latin1', 60, 68) === 'BOOKMOBI') return declared === 'azw3' ? 'azw3' : 'mobi';
  return null;
}

// Extensão com que o arquivo pode ser salvo, ou null se o tipo não for aceito.
export function resolveUploadExtension(bytes, contentType, allowDocuments) {
  const mime = String(contentType || '').split(';')[0].trim().toLowerCase();
  return sniffMedia(bytes, mime) || (allowDocuments ? sniffDocument(bytes, mime) : null);
}

const INLINE_EXTENSIONS = new Set(
  ('jpg jpeg png gif webp avif heic heif bmp tif tiff mp4 m4a mov 3gp webm mkv avi '
    + 'mp3 wav ogg aac flac amr caf pdf txt csv md').split(' '),
);

// Vale também para arquivos já gravados e para os que entram por outras rotas
// (/auth/upload, Telegram): o que não for mídia/PDF/texto vira download e nunca
// executa no domínio da API.
export function setUploadHeaders(res, filePath) {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  const extension = path.extname(filePath).slice(1).toLowerCase();
  if (INLINE_EXTENSIONS.has(extension)) return;
  res.setHeader('Content-Disposition', 'attachment');
  res.setHeader('Content-Security-Policy', 'sandbox');
}
