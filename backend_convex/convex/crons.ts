import { cronJobs } from "convex/server";
import { internal } from "./_generated/api";

const crons = cronJobs();

// ~05:00 horário de Brasília (UTC−3) ≈ 08:00 UTC
crons.cron(
  "platform recurring tasks daily",
  "0 8 * * *",
  internal.platformRecurringTasks.spawnDailyRecurringTasks,
  {},
);

// Lembretes D-1 e dia do evento (~09:00 BRT ≈ 12:00 UTC).
crons.cron("event reminders daily", "0 12 * * *", internal.events.sendEventReminders, {});

// ~06:00 BRT — cobranças mensais de apoiadores + reconciliação de inadimplência
crons.cron("sponsor payments daily", "0 9 * * *", internal.sponsorPayments.dailyReconcile, {});

// ~08:00 BRT — lembretes de inadimplência (push + in-app para admins)
crons.cron(
  "billing reminders daily",
  "0 11 * * *",
  internal.notifications.sendBillingReminders,
  {},
);

// ~07:00 BRT — reconcilia snapshots financeiros mensais
crons.cron(
  "finance snapshots daily",
  "0 10 * * *",
  internal.financeSnapshotJobs.reconcileAllSnapshots,
  {},
);

// ~01:00 BRT (04:00 UTC) — limpeza diária de logs e sessões expiradas do Convex
crons.cron(
  "daily database cleanup",
  "0 4 * * *",
  internal.cleanup.runDailyCleanup,
  {},
);

// ~02:00 BRT (05:00 UTC) todos os domingos — arquivamento de leads e alunos inativos
crons.cron(
  "weekly archive cleanup",
  "0 5 * * 0",
  internal.cleanup.runArchiveCleanup,
  {},
);

export default crons;
