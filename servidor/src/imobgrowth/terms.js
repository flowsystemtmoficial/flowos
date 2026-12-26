// ImobGrowth — termo de adesão entre a FGA e a imobiliária/corretor assinante.
// O texto mora só aqui: app e site buscam pela API. Mudou o texto, suba a versão.

import { imobError } from './core.js';
import { cleanSignature, proofOf, sha256 } from './acceptance.js';

export const TERMS_VERSION = '1.0';
export const TERMS_TITLE = 'Termo de Adesão ao ImobGrowth';
const UPDATED_AT = '26 de dezembro de 2026';

export const TERMS_TEXT = `
TERMO DE ADESÃO E LICENÇA DE USO — IMOBGROWTH

Pelo presente instrumento, a pessoa física ou jurídica identificada no aceite eletrônico (CONTRATANTE) e a FGA SOLUÇÕES TECNOLÓGICAS LTDA., com sede em Fortaleza/CE (CONTRATADA), ajustam as condições abaixo.

1. OBJETO
1.1. Licença de uso temporária, não exclusiva e intransferível do ImobGrowth: aplicativo (Android e navegador), painel web, site com catálogo de imóveis e demais funções do plano contratado.
1.2. As funções e os limites de cada plano são os informados na contratação e na tela "Meu plano".

2. PREÇO E PAGAMENTO
2.1. A CONTRATANTE paga a implantação e a mensalidade do plano escolhido, nos valores e vencimentos informados na contratação e na tela "Meu plano".
2.2. O atraso no pagamento pode levar à suspensão do acesso e do site até a regularização.
2.3. Mudanças de preço são avisadas com pelo menos 30 dias de antecedência.

3. RESPONSABILIDADES DA CONTRATANTE
3.1. Publicar apenas imóveis que esteja autorizada a anunciar, com informações verdadeiras, e responder pelos textos, fotos, preços e contratos que criar.
3.2. Manter o CRECI regular quando a atividade exigir.
3.3. Guardar as senhas da conta e responder pelo uso feito pela sua equipe.

4. RESPONSABILIDADES DA CONTRATADA
4.1. Manter a plataforma disponível com esforço razoável, corrigir falhas e prestar suporte pelos canais do aplicativo.
4.2. A CONTRATADA não garante volume de leads, vendas ou locações e não é parte nos negócios entre a CONTRATANTE e os clientes dela.
4.3. Indisponibilidades de terceiros (hospedagem, mensageria, portais, meios de pagamento) podem afetar funções da plataforma.

5. DADOS E LGPD
5.1. Os dados de clientes, leads e imóveis pertencem à CONTRATANTE, que é a controladora. A CONTRATADA os trata como operadora, para prestar o serviço.
5.2. A CONTRATANTE deve ter base legal para os dados que cadastrar e atender os pedidos dos titulares.
5.3. Encerrado o contrato, a CONTRATANTE pode pedir a exportação dos seus dados em até 30 dias.

6. CONTRATOS COM CLIENTES DA CONTRATANTE
6.1. Os modelos de contrato oferecidos na plataforma são sugestões. A CONTRATANTE deve revisá-los com apoio jurídico antes de usar.
6.2. O aceite eletrônico registra nome, documento, data, IP, aparelho e a impressão digital (hash) do texto. Não é assinatura com certificado digital ICP-Brasil e não substitui escritura ou registro exigidos por lei.

7. VIGÊNCIA E CANCELAMENTO
7.1. Vale por prazo indeterminado a partir do aceite.
7.2. Qualquer parte pode encerrar com aviso de 30 dias, sem multa, salvo condição diferente combinada por escrito. Valores vencidos continuam devidos.

8. DISPOSIÇÕES FINAIS
8.1. Alterações relevantes deste termo são publicadas em nova versão, com novo pedido de confirmação.
8.2. As partes reconhecem a validade do aceite eletrônico (MP nº 2.200-2/2001, art. 10, § 2º).
8.3. Aplica-se a lei brasileira. Fica eleito o foro de Fortaleza/CE, ressalvado o foro do domicílio do consumidor quando a lei assim determinar.

Versão ${TERMS_VERSION} — ${UPDATED_AT}.
`.trim();

export const TERMS_HASH = sha256(TERMS_TEXT);

/** Aditivo. Espelhado em scripts/migrations/imobgrowth.sql. */
export const IMOB_TERMS_SQL = `
CREATE TABLE IF NOT EXISTS ig_terms_acceptances (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  user_id VARCHAR(64) NOT NULL,
  version VARCHAR(20) NOT NULL,
  text_hash CHAR(64) NOT NULL,
  name VARCHAR(160) NOT NULL,
  document VARCHAR(14) NOT NULL,
  ip VARCHAR(64),
  user_agent VARCHAR(400),
  accepted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (tenant_id, version)
);
`;

export const publicTerms = () => ({ version: TERMS_VERSION, title: TERMS_TITLE, text: TERMS_TEXT, hash: TERMS_HASH });

export function createImobTerms({ db, getImobTenant }) {
  async function status(ctx) {
    const res = await db.query(
      'SELECT name, document, accepted_at, text_hash FROM ig_terms_acceptances WHERE tenant_id = $1 AND version = $2',
      [ctx.tenant.id, TERMS_VERSION],
    );
    const row = res.rows[0];
    return {
      ...publicTerms(),
      // Só o gestor da própria conta confirma; o admin da plataforma não aceita em nome do cliente.
      canAccept: ctx.isManager && !ctx.isAdmin,
      acceptance: row
        ? { name: row.name, document: row.document, acceptedAt: new Date(row.accepted_at).toISOString(), hash: row.text_hash }
        : null,
    };
  }

  async function getTerms(req, args = {}) {
    return status(await getImobTenant(req, args));
  }

  async function acceptTerms(req, args = {}) {
    const ctx = await getImobTenant(req);
    if (!ctx.isManager || ctx.isAdmin) throw imobError('Só o gestor da imobiliária pode confirmar o termo.', 403);
    if (args.version !== TERMS_VERSION) throw imobError('O termo foi atualizado. Abra a tela de novo para ler a versão atual.', 409);
    const signature = cleanSignature(args);
    const { ip, userAgent } = proofOf(req);
    await db.query(
      `INSERT INTO ig_terms_acceptances (tenant_id, user_id, version, text_hash, name, document, ip, user_agent)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8) ON CONFLICT (tenant_id, version) DO NOTHING`,
      [ctx.tenant.id, String(ctx.user.id), TERMS_VERSION, TERMS_HASH, signature.name, signature.document, ip, userAgent],
    );
    return status(ctx);
  }

  return { queries: { 'imob:getTerms': getTerms }, mutations: { 'imob:acceptTerms': acceptTerms } };
}
