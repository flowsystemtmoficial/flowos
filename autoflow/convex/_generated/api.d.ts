/* eslint-disable */
/**
 * Generated `api` utility.
 *
 * THIS CODE IS AUTOMATICALLY GENERATED.
 *
 * To regenerate, run `npx convex dev`.
 * @module
 */

import type * as auth from "../auth.js";
import type * as backup from "../backup.js";
import type * as clients from "../clients.js";
import type * as crm from "../crm.js";
import type * as crmExecution from "../crmExecution.js";
import type * as crons from "../crons.js";
import type * as cryptoUtils from "../cryptoUtils.js";
import type * as ctAdmins from "../ctAdmins.js";
import type * as cts from "../cts.js";
import type * as editorialCalendar from "../editorialCalendar.js";
import type * as emails from "../emails.js";
import type * as files from "../files.js";
import type * as finance from "../finance.js";
import type * as fipe from "../fipe.js";
import type * as http from "../http.js";
import type * as infinityPay from "../infinityPay.js";
import type * as infinityPayInternal from "../infinityPayInternal.js";
import type * as installmentCheckoutInternal from "../installmentCheckoutInternal.js";
import type * as installmentReminders from "../installmentReminders.js";
import type * as invitations from "../invitations.js";
import type * as lib_agencyDashboardStats from "../lib/agencyDashboardStats.js";
import type * as lib_backupTables from "../lib/backupTables.js";
import type * as lib_calendarDate from "../lib/calendarDate.js";
import type * as lib_cashFlow from "../lib/cashFlow.js";
import type * as lib_crmLeadDb from "../lib/crmLeadDb.js";
import type * as lib_crmLeadLogic from "../lib/crmLeadLogic.js";
import type * as lib_ctResponses from "../lib/ctResponses.js";
import type * as lib_customFunctions from "../lib/customFunctions.js";
import type * as lib_infinityPayApi from "../lib/infinityPayApi.js";
import type * as lib_infinityPayConfig from "../lib/infinityPayConfig.js";
import type * as lib_infinityPayWebhook from "../lib/infinityPayWebhook.js";
import type * as lib_installmentAging from "../lib/installmentAging.js";
import type * as lib_installmentCollectionMessage from "../lib/installmentCollectionMessage.js";
import type * as lib_landingStats from "../lib/landingStats.js";
import type * as lib_pilotList from "../lib/pilotList.js";
import type * as lib_platform from "../lib/platform.js";
import type * as lib_realEstateValidators from "../lib/realEstateValidators.js";
import type * as lib_storageAccess from "../lib/storageAccess.js";
import type * as lib_vehicleFinance from "../lib/vehicleFinance.js";
import type * as lib_vehicleInstallmentProjection from "../lib/vehicleInstallmentProjection.js";
import type * as lib_vehicleModelPhotos from "../lib/vehicleModelPhotos.js";
import type * as lib_vehicleMonthlyProfit from "../lib/vehicleMonthlyProfit.js";
import type * as lib_vehicleSaleLogic from "../lib/vehicleSaleLogic.js";
import type * as lib_vehicleSaleValidators from "../lib/vehicleSaleValidators.js";
import type * as lib_vehicleValidators from "../lib/vehicleValidators.js";
import type * as lib_whatsappLink from "../lib/whatsappLink.js";
import type * as notifications from "../notifications.js";
import type * as onboarding from "../onboarding.js";
import type * as pilotIssues from "../pilotIssues.js";
import type * as pilotPanel from "../pilotPanel.js";
import type * as pilotWeeklyCheckins from "../pilotWeeklyCheckins.js";
import type * as platformRecurringTasks from "../platformRecurringTasks.js";
import type * as platformSettings from "../platformSettings.js";
import type * as platformTasks from "../platformTasks.js";
import type * as utils from "../utils.js";
import type * as validation from "../validation.js";
import type * as vehicleCosts from "../vehicleCosts.js";
import type * as vehicleInstallments from "../vehicleInstallments.js";
import type * as vehicleModelPhotos from "../vehicleModelPhotos.js";
import type * as vehicleSales from "../vehicleSales.js";
import type * as vehicles from "../vehicles.js";

import type {
  ApiFromModules,
  FilterApi,
  FunctionReference,
} from "convex/server";

declare const fullApi: ApiFromModules<{
  auth: typeof auth;
  backup: typeof backup;
  clients: typeof clients;
  crm: typeof crm;
  crmExecution: typeof crmExecution;
  crons: typeof crons;
  cryptoUtils: typeof cryptoUtils;
  ctAdmins: typeof ctAdmins;
  cts: typeof cts;
  editorialCalendar: typeof editorialCalendar;
  emails: typeof emails;
  files: typeof files;
  finance: typeof finance;
  fipe: typeof fipe;
  http: typeof http;
  infinityPay: typeof infinityPay;
  infinityPayInternal: typeof infinityPayInternal;
  installmentCheckoutInternal: typeof installmentCheckoutInternal;
  installmentReminders: typeof installmentReminders;
  invitations: typeof invitations;
  "lib/agencyDashboardStats": typeof lib_agencyDashboardStats;
  "lib/backupTables": typeof lib_backupTables;
  "lib/calendarDate": typeof lib_calendarDate;
  "lib/cashFlow": typeof lib_cashFlow;
  "lib/crmLeadDb": typeof lib_crmLeadDb;
  "lib/crmLeadLogic": typeof lib_crmLeadLogic;
  "lib/ctResponses": typeof lib_ctResponses;
  "lib/customFunctions": typeof lib_customFunctions;
  "lib/infinityPayApi": typeof lib_infinityPayApi;
  "lib/infinityPayConfig": typeof lib_infinityPayConfig;
  "lib/infinityPayWebhook": typeof lib_infinityPayWebhook;
  "lib/installmentAging": typeof lib_installmentAging;
  "lib/installmentCollectionMessage": typeof lib_installmentCollectionMessage;
  "lib/landingStats": typeof lib_landingStats;
  "lib/pilotList": typeof lib_pilotList;
  "lib/platform": typeof lib_platform;
  "lib/realEstateValidators": typeof lib_realEstateValidators;
  "lib/storageAccess": typeof lib_storageAccess;
  "lib/vehicleFinance": typeof lib_vehicleFinance;
  "lib/vehicleInstallmentProjection": typeof lib_vehicleInstallmentProjection;
  "lib/vehicleModelPhotos": typeof lib_vehicleModelPhotos;
  "lib/vehicleMonthlyProfit": typeof lib_vehicleMonthlyProfit;
  "lib/vehicleSaleLogic": typeof lib_vehicleSaleLogic;
  "lib/vehicleSaleValidators": typeof lib_vehicleSaleValidators;
  "lib/vehicleValidators": typeof lib_vehicleValidators;
  "lib/whatsappLink": typeof lib_whatsappLink;
  notifications: typeof notifications;
  onboarding: typeof onboarding;
  pilotIssues: typeof pilotIssues;
  pilotPanel: typeof pilotPanel;
  pilotWeeklyCheckins: typeof pilotWeeklyCheckins;
  platformRecurringTasks: typeof platformRecurringTasks;
  platformSettings: typeof platformSettings;
  platformTasks: typeof platformTasks;
  utils: typeof utils;
  validation: typeof validation;
  vehicleCosts: typeof vehicleCosts;
  vehicleInstallments: typeof vehicleInstallments;
  vehicleModelPhotos: typeof vehicleModelPhotos;
  vehicleSales: typeof vehicleSales;
  vehicles: typeof vehicles;
}>;

/**
 * A utility for referencing Convex functions in your app's public API.
 *
 * Usage:
 * ```js
 * const myFunctionReference = api.myModule.myFunction;
 * ```
 */
export declare const api: FilterApi<
  typeof fullApi,
  FunctionReference<any, "public">
>;

/**
 * A utility for referencing Convex functions in your app's internal API.
 *
 * Usage:
 * ```js
 * const myFunctionReference = internal.myModule.myFunction;
 * ```
 */
export declare const internal: FilterApi<
  typeof fullApi,
  FunctionReference<any, "internal">
>;

export declare const components: {};
