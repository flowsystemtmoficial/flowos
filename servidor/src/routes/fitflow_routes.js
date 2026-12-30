// Handlers do FitFlow (queries/mutations/actions estilo Convex).
// Este arquivo só compõe os módulos de routes/fitflow/ — a lógica vive em cada domínio.
import { appErrorQueries, appErrorMutations } from './fitflow_error_logs.js';
import { appClientQueries, appClientMutations } from './fitflow_app_clients.js';
import './fitflow/schema_bootstrap.js';
import { studentEventQueries, studentEventMutations, studentEventActions } from './fitflow/helpers.js';
import { eventsQueries, eventsMutations } from './fitflow/events.js';
import { membersQueries, membersMutations } from './fitflow/members.js';
import { paymentsQueries, paymentsMutations } from './fitflow/payments.js';
import { storeQueries, storeMutations } from './fitflow/store.js';
import { authQueries, authMutations } from './fitflow/auth.js';
import { organizationsQueries, organizationsMutations } from './fitflow/organizations.js';
import { catalogQueries, catalogMutations } from './fitflow/catalog.js';
import { notificationsQueries, notificationsMutations } from './fitflow/notifications.js';
import { createFitflowActions } from './fitflow/actions.js';
import { panelQueries, panelMutations } from './fitflow/panel.js';
import { guardFitflow } from './fitflow/permissions.js';

export const fitflowQueries = guardFitflow({
  ...eventsQueries,
  ...membersQueries,
  ...paymentsQueries,
  ...storeQueries,
  ...authQueries,
  ...organizationsQueries,
  ...catalogQueries,
  ...notificationsQueries,
  ...panelQueries,

  // Sobrescrevem chaves homônimas dos domínios (ordem original: por último)
  ...studentEventQueries,
  ...appErrorQueries,
  ...appClientQueries,
});

export const fitflowMutations = guardFitflow({
  ...eventsMutations,
  ...membersMutations,
  ...paymentsMutations,
  ...storeMutations,
  ...authMutations,
  ...organizationsMutations,
  ...catalogMutations,
  ...notificationsMutations,
  ...panelMutations,

  ...studentEventMutations,
  ...appErrorMutations,
  ...appClientMutations,
});

export const fitflowActions = guardFitflow({
  ...studentEventActions,
  ...createFitflowActions({ fitflowQueries, fitflowMutations }),
});

// Eventos e Graduações — 2026-08-27T16:33:24Z
