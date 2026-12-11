import { randomUUID } from 'node:crypto';
import { alinhamentoPool } from '../db_alinhamento.js';
import { todayStr, httpError, requireOwner } from './alinhamento_routes.js';

const q = (sql, params = []) => alinhamentoPool.query(sql, params).then((r) => r.rows);
let schemaReady;
export function garantirCapsulas() {
  if (!schemaReady) schemaReady = q(`CREATE TABLE IF NOT EXISTS aln_capsulas (
    id UUID PRIMARY KEY, owner_email VARCHAR(255) NOT NULL,
    titulo VARCHAR(255) NOT NULL, mensagem TEXT, video_url TEXT,
    abertura DATE NOT NULL, criada_em TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    aberta_em TIMESTAMPTZ,
    CHECK (mensagem IS NOT NULL OR video_url IS NOT NULL)
  ); CREATE INDEX IF NOT EXISTS idx_aln_capsulas_owner ON aln_capsulas(owner_email, abertura);`)
    .catch((err) => { schemaReady = null; throw err; });
  return schemaReady;
}

export function validarCapsula(args, hoje) {
  const titulo = String(args.titulo ?? '').trim();
  const mensagem = String(args.mensagem ?? '').trim() || null;
  const video = String(args.videoUrl ?? '').trim() || null;
  const abertura = String(args.abertura ?? '');
  const data = new Date(`${abertura}T00:00:00Z`);
  if (!titulo || titulo.length > 255) throw httpError('Informe um título de até 255 caracteres.');
  if (!mensagem && !video) throw httpError('Escreva uma mensagem ou informe o link do vídeo.');
  if ((mensagem?.length ?? 0) > 20000) throw httpError('A mensagem deve ter até 20 mil caracteres.');
  if (video) {
    let url;
    try { url = new URL(video); } catch { throw httpError('Informe um link válido para o vídeo.'); }
    if (!['https:', 'http:'].includes(url.protocol) || url.username || url.password || video.length > 2048)
      throw httpError('Use um link HTTP ou HTTPS para o vídeo.');
  }
  if (!/^\d{4}-\d{2}-\d{2}$/.test(abertura) || Number.isNaN(data.getTime()) || data.toISOString().slice(0, 10) !== abertura || abertura <= hoje)
    throw httpError('Escolha uma data de abertura no futuro.');
  return { titulo, mensagem, video, abertura };
}

export async function lembretesCapsulas(owner) {
  await garantirCapsulas();
  const rows = await q(`SELECT id FROM aln_capsulas WHERE owner_email = $1 AND abertura <= $2::date AND aberta_em IS NULL`, [owner, todayStr()]);
  return rows.map((r) => ({ chave: `capsula:${r.id}`, tipo: 'capsula', emoji: '⏳',
    titulo: 'Sua cápsula do tempo está pronta', texto: 'Uma mensagem do seu eu do passado espera por você.', rota: '/alinhamento/capsulas' }));
}

export const alinhamentoCapsulasQueries = {
  'alinhamento:listCapsulas': async (req) => {
    const owner = await requireOwner(req);
    await garantirCapsulas();
    return q(`SELECT id, titulo, abertura::text, criada_em, aberta_em,
      abertura <= $2::date AS disponivel, video_url IS NOT NULL AS tem_video
      FROM aln_capsulas WHERE owner_email = $1 ORDER BY abertura, criada_em`, [owner, todayStr()]);
  },
};

export const alinhamentoCapsulasMutations = {
  'alinhamento:createCapsula': async (req, args) => {
    const owner = await requireOwner(req);
    const c = validarCapsula(args, todayStr());
    await garantirCapsulas();
    const id = randomUUID();
    await q(`INSERT INTO aln_capsulas (id, owner_email, titulo, mensagem, video_url, abertura) VALUES ($1,$2,$3,$4,$5,$6)`,
      [id, owner, c.titulo, c.mensagem, c.video, c.abertura]);
    return { id };
  },
  'alinhamento:openCapsula': async (req, args) => {
    const owner = await requireOwner(req);
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(String(args.id))) throw httpError('Cápsula inválida.');
    await garantirCapsulas();
    const rows = await q(`UPDATE aln_capsulas SET aberta_em = COALESCE(aberta_em, NOW())
      WHERE id = $1 AND owner_email = $2 AND abertura <= $3::date
      RETURNING titulo, mensagem, video_url AS "videoUrl", abertura::text`, [args.id, owner, todayStr()]);
    if (!rows.length) throw httpError('Cápsula indisponível ou ainda selada.', 404);
    return rows[0];
  },
};
