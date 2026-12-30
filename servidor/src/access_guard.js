// Bloqueio central do emulador Convex para ações sensíveis que não checam quem chama.
// `/api/query|mutation|action` não têm autenticação global: sem uma entrada aqui, cada
// handler precisa se proteger sozinho. O papel é lido do banco, não do token.
import { pool } from './db.js';
import { getUserEmailFromRequest } from './routes/convex_emu_core.js';

const PLATFORM_ROLES = ['flowos_admin', 'alinhamento_admin'];

// platform: só contas administradoras da FGA.
// fleet: admin da plataforma ou da frota (Sentinela GPS).
// login: qualquer usuário autenticado.
const RULES = {
    platform: [
        'system:restartVpsService', 'system:getVpsMetrics',
        'api:listAllFitflowUsersAdmin', 'api:updateUserPlan', 'organizations:create',
        'fit_billing:listAllInvoices', 'fit_billing:deleteInvoice', 'platformSubscription:markAsPaid',
        'organizations:list', 'api:getFitflowUserOrganizationAdmin',
        'api:updateFitflowOrganizationBusinessType',
        'gt_tasks:list', 'gt_tasks:get', 'gt_tasks:create', 'gt_tasks:update',
        'gt_tasks:updateStatus', 'gt_tasks:remove',
        'gt_expenses:list', 'gt_expenses:create', 'gt_expenses:update', 'gt_expenses:remove',
        'gt_versions:list', 'gt_versions:create', 'gt_versions:remove',
        // CRM de prospecção: dados de contato e busca paga no Google.
        'gt_leads:searchPlaces', 'gt_leads:list', 'gt_leads:get', 'gt_leads:metrics', 'gt_leads:random',
        'gt_leads:importBatch', 'gt_leads:markContacted', 'gt_leads:create', 'gt_leads:update', 'gt_leads:remove',
    ],
    fleet: [
        'gt_billing:listAllInvoices', 'gt_billing:createInvoice', 'gt_billing:markAsPaid',
        'gt_billing:markAsUnpaid', 'gt_billing:deleteInvoice',
        'gt_clients:list', 'gt_clients:get', 'gt_clients:create', 'gt_clients:remove',
        'gt_clients:setAccessStatus',
        'gt_vehicles:remove', 'gt_trackers:remove',
    ],
    // Também usadas pelo cliente final: exigem login, mas ainda não conferem o dono do registro.
    login: [
        'gt_commands:get', 'gt_vehicles:create', 'gt_vehicles:updateByClient',
        'gt_trackers:create', 'gt_trackers:update',
        'barber_billing:activatePlan', 'grill_billing:activatePlan',
        'notifications:listBillingReminderLogs',
    ],
};

const LEVEL_BY_PATH = new Map(
    Object.entries(RULES).flatMap(([level, paths]) => paths.map((path) => [path, level])),
);

const fail = (message, statusCode) => Object.assign(new Error(message), { statusCode });

export async function hasAdminRole(email, level) {
    if (email.toLowerCase() === 'admin@flowos.com') return true;
    const roles = level === 'fleet' ? [...PLATFORM_ROLES, 'tracker_admin'] : PLATFORM_ROLES;
    // O papel primário pode ser outro: o acesso de plataforma também vem de user_app_access.
    const { rows } = await pool.query(
        `SELECT 1
           FROM auth_users u
           LEFT JOIN user_app_access a ON a.user_id = u.id
          WHERE LOWER(u.email) = LOWER($1)
            AND (u.role = ANY($2)
                 OR (a.app IN ('flowos', 'alinhamento') AND a.role = ANY($3))
                 OR ($4 AND a.app = 'flowos'))
          LIMIT 1`,
        // `fleet` aceita qualquer acesso extra ao app flowos, como isTrackerAdmin.
        [email, roles, PLATFORM_ROLES, level === 'fleet'],
    );
    return rows.length > 0;
}

export async function assertAccess(req, path) {
    const level = LEVEL_BY_PATH.get(path);
    if (!level) return;
    const email = await getUserEmailFromRequest(req);
    if (!email) throw fail('Não autorizado.', 401);
    if (level !== 'login' && !(await hasAdminRole(email, level))) throw fail('Acesso restrito.', 403);
}
