/* eslint-disable */
/**
 * Generated `api` utility.
 *
 * THIS CODE IS AUTOMATICALLY GENERATED.
 *
 * To regenerate, run `npx convex dev`.
 * @module
 */

import type * as attendance from "../attendance.js";
import type * as attendance_admin from "../attendance_admin.js";
import type * as auth from "../auth.js";
import type * as authGoogle from "../authGoogle.js";
import type * as authGoogleMutations from "../authGoogleMutations.js";
import type * as backup from "../backup.js";
import type * as categories from "../categories.js";
import type * as ceoDashboard from "../ceoDashboard.js";
import type * as charges from "../charges.js";
import type * as cleanup from "../cleanup.js";
import type * as constants from "../constants.js";
import type * as crm from "../crm.js";
import type * as crmExecution from "../crmExecution.js";
import type * as crons from "../crons.js";
import type * as cryptoUtils from "../cryptoUtils.js";
import type * as ctAdmins from "../ctAdmins.js";
import type * as ctBank from "../ctBank.js";
import type * as cts from "../cts.js";
import type * as cts_branding from "../cts/branding.js";
import type * as cts_customDomain from "../cts/customDomain.js";
import type * as cts_integrations from "../cts/integrations.js";
import type * as cts_management from "../cts/management.js";
import type * as cts_settings from "../cts/settings.js";
import type * as cts_new from "../cts_new.js";
import type * as debug from "../debug.js";
import type * as discountCoupons from "../discountCoupons.js";
import type * as domainPayments from "../domainPayments.js";
import type * as domains from "../domains.js";
import type * as editorialCalendar from "../editorialCalendar.js";
import type * as emails from "../emails.js";
import type * as eventPayments from "../eventPayments.js";
import type * as events from "../events.js";
import type * as events_graduations from "../events/graduations.js";
import type * as events_internal from "../events/internal.js";
import type * as events_management from "../events/management.js";
import type * as events_others from "../events/others.js";
import type * as events_queries from "../events/queries.js";
import type * as events_registration from "../events/registration.js";
import type * as events_validators from "../events/validators.js";
import type * as events_new from "../events_new.js";
import type * as fightFlowPlans from "../fightFlowPlans.js";
import type * as files from "../files.js";
import type * as financeSnapshotJobs from "../financeSnapshotJobs.js";
import type * as http from "../http.js";
import type * as hubAdmin from "../hubAdmin.js";
import type * as hubProvisioning from "../hubProvisioning.js";
import type * as hubSync from "../hubSync.js";
import type * as hubSyncActions from "../hubSyncActions.js";
import type * as instructorLanding from "../instructorLanding.js";
import type * as invitations from "../invitations.js";
import type * as lib_authHelpers from "../lib/authHelpers.js";
import type * as lib_backupTables from "../lib/backupTables.js";
import type * as lib_billableFinance from "../lib/billableFinance.js";
import type * as lib_billableMembers from "../lib/billableMembers.js";
import type * as lib_billingReminders from "../lib/billingReminders.js";
import type * as lib_calendarDate from "../lib/calendarDate.js";
import type * as lib_cashPaymentApproval from "../lib/cashPaymentApproval.js";
import type * as lib_categoryDisplayName from "../lib/categoryDisplayName.js";
import type * as lib_crmLeadDb from "../lib/crmLeadDb.js";
import type * as lib_crmLeadLogic from "../lib/crmLeadLogic.js";
import type * as lib_ctHostname from "../lib/ctHostname.js";
import type * as lib_ctResponses from "../lib/ctResponses.js";
import type * as lib_customFunctions from "../lib/customFunctions.js";
import type * as lib_dailyPack from "../lib/dailyPack.js";
import type * as lib_defaultCatchAllCategory from "../lib/defaultCatchAllCategory.js";
import type * as lib_enrollmentCounts from "../lib/enrollmentCounts.js";
import type * as lib_ensureMonthlyPayments from "../lib/ensureMonthlyPayments.js";
import type * as lib_fcmCredentials from "../lib/fcmCredentials.js";
import type * as lib_financeSnapshots from "../lib/financeSnapshots.js";
import type * as lib_financialReport from "../lib/financialReport.js";
import type * as lib_invitationHelpers from "../lib/invitationHelpers.js";
import type * as lib_landingPage from "../lib/landingPage.js";
import type * as lib_landingStats from "../lib/landingStats.js";
import type * as lib_lateMonthlyPayments from "../lib/lateMonthlyPayments.js";
import type * as lib_memberHelpers from "../lib/memberHelpers.js";
import type * as lib_memberTypes from "../lib/memberTypes.js";
import type * as lib_notificationCounts from "../lib/notificationCounts.js";
import type * as lib_packSessionDates from "../lib/packSessionDates.js";
import type * as lib_paymentDisplayStatus from "../lib/paymentDisplayStatus.js";
import type * as lib_paymentInbox from "../lib/paymentInbox.js";
import type * as lib_paymentReceivables from "../lib/paymentReceivables.js";
import type * as lib_pilotList from "../lib/pilotList.js";
import type * as lib_pixEmv from "../lib/pixEmv.js";
import type * as lib_planEnrollmentLimits from "../lib/planEnrollmentLimits.js";
import type * as lib_posterComposite from "../lib/posterComposite.js";
import type * as lib_posterLayout from "../lib/posterLayout.js";
import type * as lib_publicLandingBundle from "../lib/publicLandingBundle.js";
import type * as lib_rateLimit from "../lib/rateLimit.js";
import type * as lib_reconcileStudentStatus from "../lib/reconcileStudentStatus.js";
import type * as lib_referenceMonth from "../lib/referenceMonth.js";
import type * as lib_scheduleFinanceSnapshot from "../lib/scheduleFinanceSnapshot.js";
import type * as lib_sponsorVisibility from "../lib/sponsorVisibility.js";
import type * as lib_staticPix from "../lib/staticPix.js";
import type * as lib_storageAccess from "../lib/storageAccess.js";
import type * as lib_storageUrl from "../lib/storageUrl.js";
import type * as lib_studentAvatar from "../lib/studentAvatar.js";
import type * as lib_userAvatar from "../lib/userAvatar.js";
import type * as lib_utils_constants from "../lib/utils/constants.js";
import type * as lib_utils_cryptoUtils from "../lib/utils/cryptoUtils.js";
import type * as lib_utils_utils from "../lib/utils/utils.js";
import type * as lib_youtube from "../lib/youtube.js";
import type * as members from "../members.js";
import type * as mercadopago from "../mercadopago.js";
import type * as mercadopagoWebhook from "../mercadopagoWebhook.js";
import type * as notifications from "../notifications.js";
import type * as onboarding from "../onboarding.js";
import type * as payments from "../payments.js";
import type * as pilotIssues from "../pilotIssues.js";
import type * as pilotPanel from "../pilotPanel.js";
import type * as pilotUsageEvents from "../pilotUsageEvents.js";
import type * as pilotWeeklyCheckins from "../pilotWeeklyCheckins.js";
import type * as plans from "../plans.js";
import type * as platformRecurringTasks from "../platformRecurringTasks.js";
import type * as platformSettings from "../platformSettings.js";
import type * as platformSubscription from "../platformSubscription.js";
import type * as platformTasks from "../platformTasks.js";
import type * as playStoreReview from "../playStoreReview.js";
import type * as publicLanding from "../publicLanding.js";
import type * as pushNotifications from "../pushNotifications.js";
import type * as pushNotificationsActions from "../pushNotificationsActions.js";
import type * as scratch_status from "../scratch_status.js";
import type * as shell from "../shell.js";
import type * as split_cts from "../split_cts.js";
import type * as split_events from "../split_events.js";
import type * as split_students from "../split_students.js";
import type * as sponsorPayments from "../sponsorPayments.js";
import type * as sponsorPlans from "../sponsorPlans.js";
import type * as sponsorPublic from "../sponsorPublic.js";
import type * as sponsors from "../sponsors.js";
import type * as store from "../store.js";
import type * as studentInvites from "../studentInvites.js";
import type * as studentLanding from "../studentLanding.js";
import type * as studentListEnrichment from "../studentListEnrichment.js";
import type * as studentPublicPayments from "../studentPublicPayments.js";
import type * as studentPublicRegistration from "../studentPublicRegistration.js";
import type * as students from "../students.js";
import type * as students_others from "../students/others.js";
import type * as students_partnerships from "../students/partnerships.js";
import type * as students_payments from "../students/payments.js";
import type * as students_queries from "../students/queries.js";
import type * as students_registration from "../students/registration.js";
import type * as students_stats from "../students/stats.js";
import type * as students_new from "../students_new.js";
import type * as testimonials from "../testimonials.js";
import type * as tutorials from "../tutorials.js";
import type * as utils from "../utils.js";
import type * as validation from "../validation.js";
import type * as vzapsActions from "../vzapsActions.js";

import type {
  ApiFromModules,
  FilterApi,
  FunctionReference,
} from "convex/server";

declare const fullApi: ApiFromModules<{
  attendance: typeof attendance;
  attendance_admin: typeof attendance_admin;
  auth: typeof auth;
  authGoogle: typeof authGoogle;
  authGoogleMutations: typeof authGoogleMutations;
  backup: typeof backup;
  categories: typeof categories;
  ceoDashboard: typeof ceoDashboard;
  charges: typeof charges;
  cleanup: typeof cleanup;
  constants: typeof constants;
  crm: typeof crm;
  crmExecution: typeof crmExecution;
  crons: typeof crons;
  cryptoUtils: typeof cryptoUtils;
  ctAdmins: typeof ctAdmins;
  ctBank: typeof ctBank;
  cts: typeof cts;
  "cts/branding": typeof cts_branding;
  "cts/customDomain": typeof cts_customDomain;
  "cts/integrations": typeof cts_integrations;
  "cts/management": typeof cts_management;
  "cts/settings": typeof cts_settings;
  cts_new: typeof cts_new;
  debug: typeof debug;
  discountCoupons: typeof discountCoupons;
  domainPayments: typeof domainPayments;
  domains: typeof domains;
  editorialCalendar: typeof editorialCalendar;
  emails: typeof emails;
  eventPayments: typeof eventPayments;
  events: typeof events;
  "events/graduations": typeof events_graduations;
  "events/internal": typeof events_internal;
  "events/management": typeof events_management;
  "events/others": typeof events_others;
  "events/queries": typeof events_queries;
  "events/registration": typeof events_registration;
  "events/validators": typeof events_validators;
  events_new: typeof events_new;
  fightFlowPlans: typeof fightFlowPlans;
  files: typeof files;
  financeSnapshotJobs: typeof financeSnapshotJobs;
  http: typeof http;
  hubAdmin: typeof hubAdmin;
  hubProvisioning: typeof hubProvisioning;
  hubSync: typeof hubSync;
  hubSyncActions: typeof hubSyncActions;
  instructorLanding: typeof instructorLanding;
  invitations: typeof invitations;
  "lib/authHelpers": typeof lib_authHelpers;
  "lib/backupTables": typeof lib_backupTables;
  "lib/billableFinance": typeof lib_billableFinance;
  "lib/billableMembers": typeof lib_billableMembers;
  "lib/billingReminders": typeof lib_billingReminders;
  "lib/calendarDate": typeof lib_calendarDate;
  "lib/cashPaymentApproval": typeof lib_cashPaymentApproval;
  "lib/categoryDisplayName": typeof lib_categoryDisplayName;
  "lib/crmLeadDb": typeof lib_crmLeadDb;
  "lib/crmLeadLogic": typeof lib_crmLeadLogic;
  "lib/ctHostname": typeof lib_ctHostname;
  "lib/ctResponses": typeof lib_ctResponses;
  "lib/customFunctions": typeof lib_customFunctions;
  "lib/dailyPack": typeof lib_dailyPack;
  "lib/defaultCatchAllCategory": typeof lib_defaultCatchAllCategory;
  "lib/enrollmentCounts": typeof lib_enrollmentCounts;
  "lib/ensureMonthlyPayments": typeof lib_ensureMonthlyPayments;
  "lib/fcmCredentials": typeof lib_fcmCredentials;
  "lib/financeSnapshots": typeof lib_financeSnapshots;
  "lib/financialReport": typeof lib_financialReport;
  "lib/invitationHelpers": typeof lib_invitationHelpers;
  "lib/landingPage": typeof lib_landingPage;
  "lib/landingStats": typeof lib_landingStats;
  "lib/lateMonthlyPayments": typeof lib_lateMonthlyPayments;
  "lib/memberHelpers": typeof lib_memberHelpers;
  "lib/memberTypes": typeof lib_memberTypes;
  "lib/notificationCounts": typeof lib_notificationCounts;
  "lib/packSessionDates": typeof lib_packSessionDates;
  "lib/paymentDisplayStatus": typeof lib_paymentDisplayStatus;
  "lib/paymentInbox": typeof lib_paymentInbox;
  "lib/paymentReceivables": typeof lib_paymentReceivables;
  "lib/pilotList": typeof lib_pilotList;
  "lib/pixEmv": typeof lib_pixEmv;
  "lib/planEnrollmentLimits": typeof lib_planEnrollmentLimits;
  "lib/posterComposite": typeof lib_posterComposite;
  "lib/posterLayout": typeof lib_posterLayout;
  "lib/publicLandingBundle": typeof lib_publicLandingBundle;
  "lib/rateLimit": typeof lib_rateLimit;
  "lib/reconcileStudentStatus": typeof lib_reconcileStudentStatus;
  "lib/referenceMonth": typeof lib_referenceMonth;
  "lib/scheduleFinanceSnapshot": typeof lib_scheduleFinanceSnapshot;
  "lib/sponsorVisibility": typeof lib_sponsorVisibility;
  "lib/staticPix": typeof lib_staticPix;
  "lib/storageAccess": typeof lib_storageAccess;
  "lib/storageUrl": typeof lib_storageUrl;
  "lib/studentAvatar": typeof lib_studentAvatar;
  "lib/userAvatar": typeof lib_userAvatar;
  "lib/utils/constants": typeof lib_utils_constants;
  "lib/utils/cryptoUtils": typeof lib_utils_cryptoUtils;
  "lib/utils/utils": typeof lib_utils_utils;
  "lib/youtube": typeof lib_youtube;
  members: typeof members;
  mercadopago: typeof mercadopago;
  mercadopagoWebhook: typeof mercadopagoWebhook;
  notifications: typeof notifications;
  onboarding: typeof onboarding;
  payments: typeof payments;
  pilotIssues: typeof pilotIssues;
  pilotPanel: typeof pilotPanel;
  pilotUsageEvents: typeof pilotUsageEvents;
  pilotWeeklyCheckins: typeof pilotWeeklyCheckins;
  plans: typeof plans;
  platformRecurringTasks: typeof platformRecurringTasks;
  platformSettings: typeof platformSettings;
  platformSubscription: typeof platformSubscription;
  platformTasks: typeof platformTasks;
  playStoreReview: typeof playStoreReview;
  publicLanding: typeof publicLanding;
  pushNotifications: typeof pushNotifications;
  pushNotificationsActions: typeof pushNotificationsActions;
  scratch_status: typeof scratch_status;
  shell: typeof shell;
  split_cts: typeof split_cts;
  split_events: typeof split_events;
  split_students: typeof split_students;
  sponsorPayments: typeof sponsorPayments;
  sponsorPlans: typeof sponsorPlans;
  sponsorPublic: typeof sponsorPublic;
  sponsors: typeof sponsors;
  store: typeof store;
  studentInvites: typeof studentInvites;
  studentLanding: typeof studentLanding;
  studentListEnrichment: typeof studentListEnrichment;
  studentPublicPayments: typeof studentPublicPayments;
  studentPublicRegistration: typeof studentPublicRegistration;
  students: typeof students;
  "students/others": typeof students_others;
  "students/partnerships": typeof students_partnerships;
  "students/payments": typeof students_payments;
  "students/queries": typeof students_queries;
  "students/registration": typeof students_registration;
  "students/stats": typeof students_stats;
  students_new: typeof students_new;
  testimonials: typeof testimonials;
  tutorials: typeof tutorials;
  utils: typeof utils;
  validation: typeof validation;
  vzapsActions: typeof vzapsActions;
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
