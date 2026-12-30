import test, { beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import jwt from 'jsonwebtoken';

process.env.JWT_SECRET ||= 'segredo-de-teste';

// Os pools são substituídos antes de carregar os handlers: nenhum banco é tocado.
const { pool } = await import('../src/db.js');
const { fitflowPool } = await import('../src/db_fitflow.js');

// Vazio até o beforeEach: alguns módulos consultam o banco ao serem carregados.
let db = { orgs: [], access: [], auth: [], users: [], members: [], payments: [] };
let writes = [];

const lower = (v) => String(v || '').toLowerCase();

pool.query = async (sql, params = []) => {
    if (/^\s*(UPDATE|INSERT|DELETE)/i.test(sql)) {
        writes.push({ sql, params });
        return { rows: [], rowCount: 1 };
    }
    // Consulta de papel de plataforma (access_guard): ninguém aqui é da FGA.
    if (sql.includes('LEFT JOIN user_app_access')) return { rows: [] };
    if (sql.includes('FROM user_app_access')) return { rows: db.access.filter((a) => a.user_id === params[0]) };
    if (sql.includes('FROM auth_users')) {
        const rows = sql.includes('WHERE id = $1')
            ? db.auth.filter((a) => a.id === params[0])
            : db.auth.filter((a) => lower(a.email) === lower(params[0]));
        return { rows };
    }
    return { rows: [] };
};

fitflowPool.query = async (sql, params = []) => {
    if (/^\s*(UPDATE|INSERT|DELETE)/i.test(sql)) {
        writes.push({ sql, params });
        return { rows: [{ id: 'novo' }], rowCount: 1 };
    }
    if (sql.includes('FROM organizations')) {
        return { rows: db.orgs.filter((o) => params.length === 0 || o.id === params[0] || o.slug === params[0]) };
    }
    if (sql.includes('UNION ALL') && sql.includes('organization_id <> $2')) {
        const [email, orgId] = params;
        return { rows: [...db.members, ...db.users].filter((r) => lower(r.email) === email && r.organization_id !== orgId) };
    }
    if (sql.includes('UNION ALL')) return { rows: [] };
    if (sql.includes('FROM payments p')) {
        const [id, email, staff, orgId] = params;
        return {
            rows: db.payments.filter((p) => p.id === id
                && (lower(db.members.find((m) => m.id === p.member_id)?.email) === lower(email)
                    || (staff && p.organization_id === orgId))),
        };
    }
    if (sql.includes('FROM payments')) {
        return { rows: db.payments.filter((p) => p.id === params[0] && (!params[1] || p.organization_id === params[1])) };
    }
    if (sql.includes('FROM users')) {
        return { rows: db.users.filter((u) => lower(u.email) === lower(params[0])) };
    }
    if (sql.includes('SELECT DISTINCT organization_id FROM members')) {
        return { rows: db.members.filter((m) => lower(m.email) === lower(params[0])) };
    }
    if (sql.includes('FROM members WHERE id = $1')) {
        return { rows: db.members.filter((m) => m.id === params[0] && m.organization_id === params[1]) };
    }
    return { rows: [] };
};

const { getFitflowUser } = await import('../src/routes/fitflow/helpers.js');
const { paymentsQueries, paymentsMutations } = await import('../src/routes/fitflow/payments.js');
const { membersMutations } = await import('../src/routes/fitflow/members.js');
const { storeMutations } = await import('../src/routes/fitflow/store.js');
const { assertAccess } = await import('../src/access_guard.js');
const { assertFitflowPermission, guardFitflow, RULE_BY_PATH } = await import('../src/routes/fitflow/permissions.js');

const account = (id, email, extra = {}) => ({ id, email, username: email.split('@')[0], role: 'fitflow_user', app: 'fitflow', ...extra });
const user = (email, org, extra = {}) => ({ id: `u-${email}`, email, organization_id: org, role: 'Employee', ...extra });
const member = (id, email, org, roles = ['student']) => ({ id, email, organization_id: org, roles, status: 'active' });

const req = (email, headers = {}) => {
    const found = db.auth.find((a) => a.email === email);
    return { headers: { authorization: `Bearer ${jwt.sign({ sub: found.id }, process.env.JWT_SECRET)}`, ...headers }, body: {} };
};

beforeEach(() => {
    writes = [];
    db = {
        orgs: [{ id: 'a', slug: 'a', subdomain: 'a' }, { id: 'b', slug: 'b', subdomain: 'b' }],
        access: [],
        auth: [
            account(1, 'dono@a.com', { role: 'fitflow_admin' }),
            account(2, 'aluno@a.com'),
            account(3, 'instrutor@a.com'),
            account(4, 'dono@b.com', { role: 'fitflow_admin' }),
            account(5, 'frota@x.com', { role: 'tracker_user', app: 'tracker' }),
            account(6, 'solto@x.com'),
        ],
        users: [
            user('dono@a.com', 'a', { role: 'Admin' }),
            user('aluno@a.com', 'a'),
            user('instrutor@a.com', 'a', { admin_modules: ['members', 'classes'] }),
            user('dono@b.com', 'b', { role: 'Admin' }),
        ],
        members: [
            member('m-aluno', 'aluno@a.com', 'a'),
            member('m-frota', 'frota@x.com', 'a'),
            member('m-donob', 'dono@b.com', 'a'),
        ],
        payments: [
            { id: 'pa', organization_id: 'a', member_id: 'm-aluno', type: 'monthly', status: 'pending' },
            { id: 'pb', organization_id: 'b', member_id: 'm-outro', type: 'monthly', status: 'pending' },
        ],
    };
});

test('conta sem usuário nem vínculo FitFlow é negada e não cria academia', async () => {
    assert.equal(await getFitflowUser(req('solto@x.com')), null);
    assert.equal(writes.length, 0);
});

test('nem o dono acessa ou altera cobrança de outra academia', async () => {
    const dono = req('dono@a.com');
    await assert.rejects(paymentsQueries['payments:getPaymentById'](dono, { id: 'pb' }), /não encontrado/);
    assert.equal(await paymentsQueries['payments:getPaymentConfirmationDetails'](dono, { id: 'pb' }), null);
    for (const path of ['updatePayment', 'cancelPayment', 'restartPayment', 'deletePayment', 'markAsPaid']) {
        await assert.rejects(paymentsMutations[`payments:${path}`](dono, { id: 'pb', status: 'paid' }), /não encontrado/, path);
    }
    assert.equal(writes.length, 0);
});

test('aluno não passa nas escritas de equipe', async () => {
    const aluno = req('aluno@a.com');
    const calls = [
        membersMutations['members:createStudent'](aluno, { name: 'X' }),
        membersMutations['members:updateStudent'](aluno, { id: 'm-aluno' }),
        membersMutations['members:resetMemberPassword'](aluno, { memberId: 'm-donob' }),
        membersMutations['members:convertToPartnership'](aluno, { studentId: 'm-aluno' }),
        paymentsMutations['payments:markAsPaid'](aluno, { id: 'pa' }),
        paymentsMutations['payments:updatePayment'](aluno, { id: 'pa', status: 'paid' }),
        paymentsMutations['payments:restartPayment'](aluno, { id: 'pa' }),
        storeMutations['store:upsertProduct'](aluno, { name: 'X', priceCents: 1 }),
    ];
    for (const call of calls) await assert.rejects(call, /permissão/);
    assert.equal(writes.length, 0);
});

test('aluno reativa só a própria mensalidade cancelada', async () => {
    db.payments[0].status = 'cancelled';
    const result = await paymentsMutations['payments:restartPayment'](req('aluno@a.com'), { id: 'pa' });
    assert.deepEqual(result, { success: true });
});

test('instrutor sem o módulo não mexe em cobrança nem na loja', async () => {
    const instrutor = req('instrutor@a.com');
    await assert.rejects(paymentsMutations['payments:markAsPaid'](instrutor, { id: 'pa' }), /permissão/);
    await assert.rejects(storeMutations['store:upsertProduct'](instrutor, { name: 'X', priceCents: 1 }), /permissão/);
    assert.equal(writes.length, 0);
});

test('senha de conta de outro produto ou outra academia não é alterada', async () => {
    const dono = req('dono@a.com');
    for (const memberId of ['m-frota', 'm-donob']) {
        await assert.rejects(
            membersMutations['members:resetMemberPassword'](dono, { memberId, newPassword: 'invadida1' }),
            /não é exclusiva/,
        );
    }
    assert.equal(writes.length, 0);
});

test('dono redefine a senha do próprio aluno', async () => {
    const result = await membersMutations['members:resetMemberPassword'](req('dono@a.com'), { memberId: 'm-aluno' });
    assert.equal(result.success, true);
    assert.deepEqual(writes.map((w) => w.params[2]), [2]);
});

test('consultas e ações de plataforma exigem administrador da FGA', async () => {
    for (const path of ['organizations:list', 'api:getFitflowUserOrganizationAdmin', 'platformSubscription:markAsPaid']) {
        await assert.rejects(assertAccess({ headers: {}, body: {} }, path), /Não autorizado/, path);
        await assert.rejects(assertAccess(req('dono@a.com'), path), /restrito/, path);
    }
});

test('tabela central: aluno fica de fora de tudo que é da equipe', async () => {
    for (const path of RULE_BY_PATH.keys()) {
        await assert.rejects(assertFitflowPermission(req('aluno@a.com'), path), /permissão/, path);
        await assertFitflowPermission(req('dono@a.com'), path);
    }
});

test('instrutor usa os próprios módulos, não financeiro nem configuração da academia', async () => {
    const instrutor = req('instrutor@a.com');
    await assertFitflowPermission(instrutor, 'members:listByCTPaginated');
    await assertFitflowPermission(instrutor, 'attendance_admin:registerManualAttendance');
    await assertFitflowPermission(instrutor, 'platformSubscription:getMyPlan');
    for (const path of ['payments:getFinancialReport', 'cts:updateCT', 'platformAddon:deactivateSite', 'store:listAdminOrders']) {
        await assert.rejects(assertFitflowPermission(instrutor, path), /permissão/, path);
    }
});

test('handler protegido nem chega a rodar; o público passa direto', async () => {
    let ran = 0;
    const handlers = guardFitflow({ 'cts:updateCT': async () => ++ran, 'plans:listPublic': async () => 'ok' });
    await assert.rejects(handlers['cts:updateCT'](req('aluno@a.com'), {}), /permissão/);
    assert.equal(ran, 0);
    assert.equal(await handlers['plans:listPublic']({ headers: {} }, {}), 'ok');
});
