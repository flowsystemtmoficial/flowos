// Quem pode chamar cada rota sensível do FitFlow. Aplicado na composição, em fitflow_routes.js,
// por cima das checagens de academia que cada handler já faz.
//
// manager: dono/gestor sem restrição de módulos.
// staff: gestor ou instrutor. Aluno não entra.
// módulo: gestor, ou instrutor com o módulo em `admin_modules`.
import { assertRestrictedWriteAccess, assertStaffModule, getFitflowUser, isFitflowStaff } from './helpers.js';

const RULES = {
  manager: [
    // Cadastro da academia e recebimento
    'cts:updateCT', 'cts:updateMercadoPagoCredentials', 'cts:getMercadoPagoOAuthUrl',
    'mercadopago:testConnection', 'mercadopago:verifyPixKeyStatus',
    'mercadopago:createTestPixPayment', 'mercadopago:checkTestPixPaymentStatus',
    // Assinatura da academia com a FGA
    'platformSubscription:createUpgradePixPayment', 'fit_billing:createPaymentPix',
    'platformAddon:activateSite', 'platformAddon:deactivateSite',
    'platformAddon:activateEvents', 'platformAddon:deactivateEvents',
    'platformAddon:activateSponsors', 'platformAddon:deactivateSponsors',
    'platformAddon:activateStore', 'platformAddon:deactivateStore',
    // Planos, eventos e reparos
    'plans:createPlan', 'plans:updateInternalPlan', 'plans:deleteInternalPlan',
    'events:publishEvent', 'events:registerStudentByAdmin', 'events:assignRegistrationLot',
    'events:markRegistrationPaid', 'events:addRegistrationByAdmin',
    'payments:repairStudentPaymentStatuses',
  ],
  staff: [
    'platformSubscription:getMyPlan', 'platformSubscription:checkUpgradePaymentStatus',
    'platformAddon:getSiteStatus', 'platformAddon:getEventsStatus',
    'platformAddon:getSponsorsStatus', 'platformAddon:getStoreStatus',
    'fit_billing:getSubscription', 'cts:getMercadoPagoStatus',
    'discountCoupons:listByCT', 'tutorials:listAdmin', 'members:checkUsername',
  ],
  finance: [
    'payments:getFinancialReport',
    'members:listPendingWithPayments', 'members:listLateWithPayments',
    'notifications:getManualBillingStudents', 'notifications:getManualBillingRemindersPreview',
    'notifications:triggerManualBillingReminders', 'notifications:markStudentAsSentManually',
  ],
  members: ['members:getStudentById', 'members:listByCTPaginated'],
  classes: [
    'students:listByCategory', 'attendance_admin:getCategoryAttendanceToday',
    'attendance_admin:registerManualAttendance',
  ],
  events: [
    'events:listByCT', 'events:getEventStats', 'events:listPriceLots', 'events:listRegistrations',
  ],
  store: ['store:listAdminProducts', 'store:listAdminOrders', 'store:getAdminOrder'],
};

export const RULE_BY_PATH = new Map(
  Object.entries(RULES).flatMap(([rule, paths]) => paths.map((path) => [path, rule])),
);

export async function assertFitflowPermission(req, path) {
  const rule = RULE_BY_PATH.get(path);
  if (!rule) return;
  const user = await getFitflowUser(req);
  if (!user?.organization_id) throw new Error('Não autorizado.');
  const denied = 'Você não tem permissão para esta ação.';
  if (rule === 'manager') return assertRestrictedWriteAccess(user, denied);
  if (rule === 'staff') {
    if (!isFitflowStaff(user)) throw new Error(denied);
    return;
  }
  assertStaffModule(user, rule, denied);
}

/** Envolve um mapa de handlers; o que não está na tabela passa direto. */
export function guardFitflow(handlers) {
  return Object.fromEntries(Object.entries(handlers).map(([path, handler]) => [
    path,
    RULE_BY_PATH.has(path)
      ? async (req, args) => {
        await assertFitflowPermission(req, path);
        return handler(req, args);
      }
      : handler,
  ]));
}
