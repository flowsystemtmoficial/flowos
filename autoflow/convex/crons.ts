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

crons.cron(
  "installment due reminders daily",
  "0 8 * * *",
  internal.installmentReminders.sendDueInstallmentReminders,
  {},
);

export default crons;
