// ImobGrowth ERP — pessoas (proprietário, inquilino, fiador) e contratos de aluguel.

import { imobError } from '../core.js';
import { integer, isoDate, money, option, percentage, requireErp, text, withTx } from './access.js';
import { buildSchedule, fromCents, prorate, terminationFine, toCents } from './math.js';

const BILLING_MODES = ['arrears', 'advance'];
const ADJUST_INDEXES = ['igpm', 'ipca', 'other'];
const GUARANTEES = ['none', 'deposit', 'guarantor', 'insurance', 'other'];

const CONTRACT_COLUMNS = `c.*, to_char(c.start_date, 'YYYY-MM-DD') AS start_date, to_char(c.end_date, 'YYYY-MM-DD') AS end_date,
  to_char(c.last_adjusted_on, 'YYYY-MM-DD') AS last_adjusted_on,
  r.name AS renter_name, r.phone AS renter_phone, g.name AS guarantor_name`;
const CONTRACT_FROM = `FROM ig_rent_contracts c
  JOIN ig_people r ON r.id = c.renter_id
  LEFT JOIN ig_people g ON g.id = c.guarantor_id`;

/** Multa, juros, desconto e multa rescisória (em aluguéis). */
const collectionTerms = (args) => [
  percentage(args.lateFinePercent ?? 10, 'Multa por atraso', 20),
  percentage(args.interestMonthPercent ?? 1, 'Juros ao mês', 10),
  percentage(args.earlyDiscountPercent, 'Desconto de pontualidade', 50),
  percentage(args.terminationFineMonths ?? 3, 'Multa rescisória em aluguéis', 24),
];

function cleanPerson(args) {
  const name = text(args.name, 160);
  if (!name) throw imobError('Informe o nome.');
  const document = String(args.document ?? '').replace(/\D/g, '') || null;
  if (document && document.length !== 11 && document.length !== 14) throw imobError('CPF tem 11 dígitos e CNPJ, 14.');
  return [name, document, text(args.email, 255), text(args.phone, 40), text(args.pixKey, 160), text(args.address, 255), text(args.notes, 2000)];
}

/** Proprietários com participação; a soma precisa fechar 100%. */
export function cleanOwners(list) {
  const owners = (Array.isArray(list) ? list : []).map((o) => ({
    personId: String(o?.personId ?? ''),
    share: percentage(o?.sharePercent, 'Participação'),
  }));
  if (!owners.length || owners.some((o) => !o.personId || o.share <= 0)) throw imobError('Informe o proprietário e a participação.');
  if (new Set(owners.map((o) => o.personId)).size !== owners.length) throw imobError('Proprietário repetido.');
  if (Math.abs(owners.reduce((s, o) => s + o.share, 0) - 100) > 0.001) throw imobError('As participações precisam somar 100%.');
  return owners;
}

export function createImobContracts({ db, getImobTenant, toClient }) {
  async function context(req, args) {
    const ctx = await getImobTenant(req, args);
    await requireErp(db, ctx);
    return ctx;
  }

  async function assertPeople(q, tenantId, ids) {
    const unique = [...new Set(ids)];
    const res = await q.query('SELECT COUNT(*)::int AS n FROM ig_people WHERE tenant_id = $1 AND id = ANY($2::uuid[])', [tenantId, unique]);
    if (res.rows[0]?.n !== unique.length) throw imobError('Pessoa não encontrada.', 404);
  }

  async function findContract(q, tenantId, id, lock = false) {
    const res = await q.query(
      `SELECT *, to_char(start_date, 'YYYY-MM-DD') AS start_date FROM ig_rent_contracts
        WHERE id = $1 AND tenant_id = $2${lock ? ' FOR UPDATE' : ''}`,
      [id, tenantId],
    );
    if (!res.rows[0]) throw imobError('Contrato não encontrado.', 404);
    return res.rows[0];
  }

  async function listPeople(req, args = {}) {
    const { tenant } = await context(req, args);
    const res = await db.query('SELECT * FROM ig_people WHERE tenant_id = $1 ORDER BY name', [tenant.id]);
    return res.rows.map(toClient);
  }

  async function savePerson(req, args = {}) {
    const { tenant } = await context(req, args);
    const values = cleanPerson(args);
    const res = args.id
      ? await db.query(
        `UPDATE ig_people SET name = $3, document = $4, email = $5, phone = $6, pix_key = $7, address = $8, notes = $9,
                updated_at = NOW() WHERE id = $1 AND tenant_id = $2 RETURNING *`,
        [args.id, tenant.id, ...values],
      )
      : await db.query(
        `INSERT INTO ig_people (tenant_id, name, document, email, phone, pix_key, address, notes)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8) RETURNING *`,
        [tenant.id, ...values],
      );
    if (!res.rows[0]) throw imobError('Pessoa não encontrada.', 404);
    return toClient(res.rows[0]);
  }

  async function deletePerson(req, args = {}) {
    const { tenant } = await context(req, args);
    try {
      const res = await db.query('DELETE FROM ig_people WHERE id = $1 AND tenant_id = $2', [args.id, tenant.id]);
      if (!res.rowCount) throw imobError('Pessoa não encontrada.', 404);
    } catch (err) {
      if (err?.code === '23503') throw imobError('Esta pessoa está em um contrato e não pode ser excluída.', 409);
      throw err;
    }
    return true;
  }

  /** Imóveis (com o proprietário já cadastrado na captação) e pessoas, para o formulário. */
  async function formOptions(req, args = {}) {
    const { tenant } = await context(req, args);
    const properties = await db.query(
      `SELECT p.id, p.title, p.purpose, p.price, p.condo_fee, p.iptu, o.owner_name, o.owner_phone, o.owner_email,
              EXISTS (SELECT 1 FROM ig_rent_contracts c WHERE c.property_id = p.id AND c.status = 'active') AS rented
         FROM ig_properties p
         LEFT JOIN ig_property_owners o ON o.property_id = p.id AND o.tenant_id = p.tenant_id
        WHERE p.tenant_id = $1 ORDER BY (p.purpose = 'rent') DESC, p.title`,
      [tenant.id],
    );
    const people = await db.query('SELECT * FROM ig_people WHERE tenant_id = $1 ORDER BY name', [tenant.id]);
    return { properties: properties.rows.map(toClient), people: people.rows.map(toClient) };
  }

  async function listContracts(req, args = {}) {
    const { tenant } = await context(req, args);
    const res = await db.query(
      `SELECT ${CONTRACT_COLUMNS},
              (SELECT COUNT(*)::int FROM ig_rent_charges h WHERE h.contract_id = c.id AND h.status = 'open'
                  AND h.due_date < (NOW() AT TIME ZONE 'America/Sao_Paulo')::date) AS overdue_count
         ${CONTRACT_FROM}
        WHERE c.tenant_id = $1 ORDER BY (c.status = 'active') DESC, c.start_date DESC`,
      [tenant.id],
    );
    return res.rows.map(toClient);
  }

  async function getContract(req, args = {}) {
    const { tenant } = await context(req, args);
    const res = await db.query(`SELECT ${CONTRACT_COLUMNS} ${CONTRACT_FROM} WHERE c.id = $1 AND c.tenant_id = $2`, [args.id, tenant.id]);
    if (!res.rows[0]) throw imobError('Contrato não encontrado.', 404);
    const owners = await db.query(
      `SELECT o.person_id, o.share_percent, p.name, p.pix_key FROM ig_rent_contract_owners o
         JOIN ig_people p ON p.id = o.person_id WHERE o.contract_id = $1 ORDER BY o.share_percent DESC, p.name`,
      [res.rows[0].id],
    );
    return { contract: toClient(res.rows[0]), owners: owners.rows.map(toClient) };
  }

  async function createContract(req, args = {}) {
    const { tenant } = await context(req, args);
    const owners = cleanOwners(args.owners);
    const renterId = String(args.renterId ?? '');
    if (!renterId) throw imobError('Informe o inquilino.');
    if (owners.some((o) => o.personId === renterId)) throw imobError('Inquilino e proprietário precisam ser pessoas diferentes.');
    const guarantorId = text(args.guarantorId, 60);
    const startDate = isoDate(args.startDate, 'início do contrato');
    const termMonths = integer(args.termMonths, 'O prazo em meses', 1, 120);
    const dueDay = integer(args.dueDay, 'O dia de vencimento', 1, 31);
    const billingMode = option(args.billingMode || 'arrears', BILLING_MODES, 'forma de cobrança');
    const rent = money(args.rentAmount, 'aluguel', { required: true });
    const condo = money(args.condoAmount, 'condomínio');
    const iptu = money(args.iptuAmount, 'IPTU');
    const values = [
      startDate, termMonths, rent, condo, iptu, dueDay, billingMode,
      percentage(args.adminFeePercent, 'Taxa de administração'),
      percentage(args.intermediationPercent, 'Taxa de intermediação', 1000),
      option(args.adjustIndex || 'igpm', ADJUST_INDEXES, 'índice de reajuste'),
      option(args.guarantee || 'none', GUARANTEES, 'garantia'),
      args.guaranteedPayout === true,
      text(args.notes, 4000),
    ];

    try {
      return await withTx(db, async (q) => {
        await assertPeople(q, tenant.id, [renterId, ...owners.map((o) => o.personId), ...(guarantorId ? [guarantorId] : [])]);
        const property = await q.query('SELECT id, title FROM ig_properties WHERE id = $1 AND tenant_id = $2', [args.propertyId, tenant.id]);
        if (!property.rows[0]) throw imobError('Escolha o imóvel.', 404);
        const created = await q.query(
          `INSERT INTO ig_rent_contracts (tenant_id, property_id, property_title, renter_id, guarantor_id, start_date, term_months,
             rent_amount, condo_amount, iptu_amount, due_day, billing_mode, admin_fee_percent, intermediation_percent, adjust_index,
             guarantee, guaranteed_payout, notes)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18) RETURNING id`,
          [tenant.id, property.rows[0].id, property.rows[0].title, renterId, guarantorId, ...values],
        );
        const contractId = created.rows[0].id;
        await q.query(
          `UPDATE ig_rent_contracts SET late_fine_percent = $2, interest_month_percent = $3, early_discount_percent = $4,
                  termination_fine_months = $5 WHERE id = $1`,
          [contractId, ...collectionTerms(args)],
        );
        for (const o of owners) {
          await q.query('INSERT INTO ig_rent_contract_owners (contract_id, person_id, share_percent) VALUES ($1, $2, $3)', [contractId, o.personId, o.share]);
        }
        // Condomínio fica com a imobiliária (que paga o boleto); aluguel e IPTU vão ao proprietário.
        const recurring = [
          ['rent', 'Aluguel', rent, 'owner'],
          ['condo', 'Condomínio', condo, 'agency'],
          ['iptu', 'IPTU', iptu, 'owner'],
        ].filter(([, , amount]) => amount > 0);
        for (const slot of buildSchedule({ startDate, termMonths, dueDay, billingMode })) {
          const charge = await q.query(
            'INSERT INTO ig_rent_charges (tenant_id, contract_id, competence, due_date) VALUES ($1, $2, $3, $4) RETURNING id',
            [tenant.id, contractId, slot.competence, slot.dueDate],
          );
          for (const [position, [kind, description, amount, destination]] of recurring.entries()) {
            await q.query(
              `INSERT INTO ig_rent_charge_items (tenant_id, charge_id, kind, description, amount, destination, position)
               VALUES ($1, $2, $3, $4, $5, $6, $7)`,
              [tenant.id, charge.rows[0].id, kind, description, fromCents(prorate(toCents(amount), slot.days)), destination, position],
            );
          }
        }
        await q.query("UPDATE ig_properties SET status = 'rented', updated_at = NOW() WHERE id = $1 AND tenant_id = $2", [property.rows[0].id, tenant.id]);
        return { id: contractId };
      });
    } catch (err) {
      if (err?.code === '23505') throw imobError('Este imóvel já tem um contrato ativo.', 409);
      throw err;
    }
  }

  /** O que dá para mudar sem refazer as parcelas já geradas. Taxa nova vale para as próximas baixas. */
  async function updateContract(req, args = {}) {
    const { tenant } = await context(req, args);
    const contract = await findContract(db, tenant.id, args.id);
    const guarantorId = text(args.guarantorId, 60);
    if (guarantorId) await assertPeople(db, tenant.id, [guarantorId]);
    await db.query(
      `UPDATE ig_rent_contracts SET admin_fee_percent = $3, adjust_index = $4, guarantee = $5, guarantor_id = $6,
              guaranteed_payout = $7, notes = $8, updated_at = NOW() WHERE id = $1 AND tenant_id = $2`,
      [contract.id, tenant.id, percentage(args.adminFeePercent, 'Taxa de administração'),
        option(args.adjustIndex, ADJUST_INDEXES, 'índice de reajuste'), option(args.guarantee, GUARANTEES, 'garantia'),
        guarantorId, args.guaranteedPayout === true, text(args.notes, 4000)],
    );
    await db.query(
      `UPDATE ig_rent_contracts SET late_fine_percent = $3, interest_month_percent = $4, early_discount_percent = $5,
              termination_fine_months = $6 WHERE id = $1 AND tenant_id = $2`,
      [contract.id, tenant.id, ...collectionTerms(args)],
    );
    return true;
  }

  /** Aluguel proporcional e multa antes de confirmar a saída. */
  async function terminationPreview(req, args = {}) {
    const { tenant } = await context(req, args);
    const endDate = isoDate(args.endDate, 'data de saída');
    const contract = await findContract(db, tenant.id, args.id);
    const overdue = await db.query(
      `SELECT COUNT(DISTINCT h.id)::int AS n, COALESCE(SUM(CASE WHEN i.kind = 'discount' THEN -i.amount ELSE i.amount END), 0) AS total
         FROM ig_rent_charges h JOIN ig_rent_charge_items i ON i.charge_id = h.id
        WHERE h.contract_id = $1 AND h.status = 'open' AND h.due_date < $2`,
      [contract.id, endDate],
    );
    const fine = terminationFine({
      rent: toCents(contract.rent_amount), fineMonths: contract.termination_fine_months,
      startDate: contract.start_date, termMonths: contract.term_months, endDate,
    });
    return { fine: fromCents(fine), overdueCount: overdue.rows[0]?.n ?? 0, overdueTotal: Number(overdue.rows[0]?.total ?? 0) };
  }

  /** Aluguel proporcional no mês da saída e multa rescisória numa parcela em aberto. */
  async function settleExit(q, tenantId, contract, endDate, { prorateExit, fine }) {
    const month = endDate.slice(0, 7);
    const charges = (await q.query(
      `SELECT h.id, h.competence, h.status, EXISTS (SELECT 1 FROM ig_owner_payouts o WHERE o.charge_id = h.id) AS has_payout
         FROM ig_rent_charges h WHERE h.contract_id = $1 AND h.tenant_id = $2 ORDER BY h.competence`,
      [contract.id, tenantId],
    )).rows;
    const exit = charges.find((c) => c.competence === month);
    const open = exit && exit.status === 'open' && !exit.has_payout;
    if (prorateExit && open) {
      const slot = buildSchedule({ startDate: contract.start_date, termMonths: contract.term_months, dueDay: contract.due_day })
        .find((s) => s.competence === month);
      const startDay = month === contract.start_date.slice(0, 7) ? Math.min(Number(contract.start_date.slice(8, 10)), 30) : 1;
      const used = Math.max(0, Math.min(Number(endDate.slice(8, 10)), 30) - startDay + 1);
      if (slot && used < slot.days) {
        await q.query(
          `UPDATE ig_rent_charge_items SET amount = ROUND(amount * $3::numeric / $4::numeric, 2)
            WHERE charge_id = $1 AND tenant_id = $2 AND kind IN ('rent', 'condo', 'iptu')`,
          [exit.id, tenantId, used, slot.days],
        );
      }
    }
    if (fine <= 0) return;
    let target = open ? exit : null;
    if (!target) {
      // Mês da saída já pago: a multa vai numa parcela posterior, que tinha sido cancelada.
      target = charges.find((c) => c.competence > month && c.status === 'canceled' && !c.has_payout);
      if (!target) throw imobError('Não há parcela em aberto para lançar a multa. Estorne a do mês da saída ou zere a multa.', 409);
      await q.query('DELETE FROM ig_rent_charge_items WHERE charge_id = $1 AND tenant_id = $2', [target.id, tenantId]);
      await q.query("UPDATE ig_rent_charges SET status = 'open', due_date = $3 WHERE id = $1 AND tenant_id = $2", [target.id, tenantId, endDate]);
    }
    await q.query(
      `INSERT INTO ig_rent_charge_items (tenant_id, charge_id, kind, description, amount, destination, position)
       VALUES ($1, $2, 'fine', 'Multa rescisória', $3, 'owner', 80)`,
      [tenantId, target.id, fine],
    );
  }

  /** Encerra e cancela as parcelas em aberto dos meses depois da saída. */
  async function endContract(req, args = {}) {
    const { tenant } = await context(req, args);
    const endDate = isoDate(args.endDate, 'data de saída');
    return withTx(db, async (q) => {
      const contract = await findContract(q, tenant.id, args.id, true);
      if (contract.status !== 'active') throw imobError('Este contrato já foi encerrado.', 409);
      if (endDate < contract.start_date) throw imobError('A saída não pode ser antes do início.');
      await q.query("UPDATE ig_rent_contracts SET status = 'ended', end_date = $3, updated_at = NOW() WHERE id = $1 AND tenant_id = $2", [contract.id, tenant.id, endDate]);
      await q.query(
        `UPDATE ig_rent_charges h SET status = 'canceled' WHERE h.contract_id = $1 AND h.tenant_id = $2 AND h.status = 'open'
            AND h.competence > $3 AND NOT EXISTS (SELECT 1 FROM ig_owner_payouts o WHERE o.charge_id = h.id)`,
        [contract.id, tenant.id, endDate.slice(0, 7)],
      );
      await settleExit(q, tenant.id, contract, endDate, { prorateExit: args.prorate === true, fine: money(args.fineAmount, 'multa rescisória') });
      await q.query(
        "UPDATE ig_properties SET status = $3, updated_at = NOW() WHERE id = $1 AND tenant_id = $2 AND status = 'rented'",
        [contract.property_id, tenant.id, args.republish === true ? 'available' : 'hidden'],
      );
      return true;
    });
  }

  /** Só para cadastro errado: sem nenhuma baixa nem repasse. */
  async function deleteContract(req, args = {}) {
    const { tenant } = await context(req, args);
    return withTx(db, async (q) => {
      const contract = await findContract(q, tenant.id, args.id, true);
      const used = await q.query(
        `SELECT 1 FROM ig_rent_charges h WHERE h.contract_id = $1 AND (h.status = 'paid'
            OR EXISTS (SELECT 1 FROM ig_owner_payouts o WHERE o.charge_id = h.id)) LIMIT 1`,
        [contract.id],
      );
      if (used.rows.length) throw imobError('Este contrato já tem baixa ou repasse. Encerre em vez de excluir.', 409);
      await q.query('DELETE FROM ig_rent_contracts WHERE id = $1 AND tenant_id = $2', [contract.id, tenant.id]);
      if (contract.status === 'active') {
        await q.query("UPDATE ig_properties SET status = 'available', updated_at = NOW() WHERE id = $1 AND tenant_id = $2 AND status = 'rented'", [contract.property_id, tenant.id]);
      }
      return true;
    });
  }

  return {
    queries: {
      'imob:erpListPeople': listPeople,
      'imob:erpFormOptions': formOptions,
      'imob:erpListContracts': listContracts,
      'imob:erpGetContract': getContract,
      'imob:erpTerminationPreview': terminationPreview,
    },
    mutations: {
      'imob:erpSavePerson': savePerson,
      'imob:erpDeletePerson': deletePerson,
      'imob:erpCreateContract': createContract,
      'imob:erpUpdateContract': updateContract,
      'imob:erpEndContract': endContract,
      'imob:erpDeleteContract': deleteContract,
    },
  };
}
