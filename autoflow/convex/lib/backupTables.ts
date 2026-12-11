import type { TableNames } from "../_generated/dataModel";

/** Tabelas de negócio exportáveis (todas as tabelas do schema). */
export const BACKUP_TABLES = [
  "users",
  "sessions",
  "cts",
  "platformSettings",
  "vehicles",
  "vehicleCostItems",
  "vehicleModelPhotos",
  "vehicleSales",
  "vehicleInstallments",
  "clients",
  "invitations",
  "auditLogs",
  "emailLogs",
  "rateLimits",
  "crmLeads",
  "validationConversations",
  "validationFeatureRequests",
  "validationLearnings",
  "validationDecisions",
  "validationPilots",
  "validationOnboardingBlockers",
  "crmCities",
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
  "pilotIssues",
  "pilotUsageEvents",
  "pilotWeeklyCheckins",
  "adminSessions",
] as const satisfies readonly TableNames[];

export type BackupTableName = (typeof BACKUP_TABLES)[number];

const backupTableSet = new Set<string>(BACKUP_TABLES);

export function isBackupTableName(name: string): name is BackupTableName {
  return backupTableSet.has(name);
}
