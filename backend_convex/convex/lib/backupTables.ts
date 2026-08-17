import type { TableNames } from "../_generated/dataModel";

/** Tabelas de negócio exportáveis (todas as tabelas do schema). */
export const BACKUP_TABLES = [
  "users",
  "sessions",
  "cts",
  "platformSettings",
  "plans",
  "sponsorPlans",
  "sponsors",
  "categories",
  "members",
  "payments",
  "storeProducts",
  "storeOrders",
  "storeOrderItems",
  "domainPayments",
  "discountCoupons",
  "studentTestimonials",
  "discountCouponUses",
  "charges",
  "invitations",
  "auditLogs",
  "emailLogs",
  "rateLimits",
  "enrollments",
  "crmLeads",
  "validationConversations",
  "validationFeatureRequests",
  "validationLearnings",
  "validationScripts",
  "validationDecisions",
  "validationPilots",
  "validationOnboardingBlockers",
  "attendance",
  "events",
  "eventRegistrations",
  "eventGraduations",
  "crmCities",
  "studentInvites",
  "notifications",
  "ctOnboarding",
  "onboardingEvents",
  "platformTasks",
  "platformRecurringTasks",
  "platformTaskRevisions",
  "editorialPosts",
  "editorialInstagramProfiles",
  "crmNotes",
  "crmStatusHistory",
  "adminSessions",
] as const satisfies readonly TableNames[];

export type BackupTableName = (typeof BACKUP_TABLES)[number];

const backupTableSet = new Set<string>(BACKUP_TABLES);

export function isBackupTableName(name: string): name is BackupTableName {
  return backupTableSet.has(name);
}
