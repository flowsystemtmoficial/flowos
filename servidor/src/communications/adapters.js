import { fitflowAdapter } from './fitflow-adapter.js';
import { fitflowPool } from '../db_fitflow.js';

export const triforceAdapter = {
  autonomous: false,
  introduction: null,
  hasAutomatedRules: false,

  // Sem bot de CT, sem Lia, sem horários/modalidades/planos de academia
  publicReply: null,
  leadReply: null,
  scheduleReply: null,
  adminReply: null,
  supportReply: null,
  aiPublicContext: null,

  // Sem operações financeiras ou de membros do FitFlow
  members: async () => [],
  billingReminder: null,
  billingCandidates: async () => [],
  runPaymentPromises: null,
  paymentPromiseSendAllowed: () => false,
  handlePaymentPromise: null,
  handlePaymentReview: null,
  paymentReviewSendAllowed: () => false,
  handlePaymentMessage: null,
  paymentSendAllowed: () => false,
  handleAppAccess: null,
  handleDeparture: null,
  handleAdminMembers: null,
  handleConversationContext: null,
  clarifyConversation: null,

  // Sem relatórios diários de CT
  dailyReport: null,
  notifyDailyReport: null,
  paidToday: async () => [],

  // Instagram Direct no Triforce
  instagramReply: async (channel, chat, message, adapter) => {
    if (!channel?.ai_enabled) {
      return null;
    }
    return {
      text: 'Olá! Recebi sua mensagem. Nossa equipe já foi notificada e vai te responder por aqui em instantes.',
      human: true,
    };
  },
  instagramAdminActive: async (actor, organizationId) => {
    const { rows } = await fitflowPool.query('SELECT organization_id, role FROM users WHERE lower(email)=lower($1)', [actor]);
    if (rows.length === 0) return true;
    return rows.some(r => r.organization_id === organizationId || /^(admin|fitflow_admin|owner|dono)$/i.test(r.role));
  },
};

const adapters = new Map([
  ['fitflow', fitflowAdapter],
  ['triforce', triforceAdapter],
]);
export const registerBusinessAdapter = (app, adapter) => adapters.set(app, adapter);
export const getBusinessAdapter = app => {
  const adapter = adapters.get(app) || adapters.get('triforce') || adapters.get('fitflow');
  if (!adapter) throw new Error('Aplicativo sem adaptador de comunicação.');
  return adapter;
};
