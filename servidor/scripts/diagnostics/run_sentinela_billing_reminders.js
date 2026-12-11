/**
 * Diagnóstico / disparo manual dos lembretes de mensalidade Sentinela GPS.
 * Uso:
 *   node scripts/diagnostics/run_sentinela_billing_reminders.js
 *   node scripts/diagnostics/run_sentinela_billing_reminders.js --dry-run
 */
import dotenv from 'dotenv';
import path from 'path';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
dotenv.config({ path: path.join(__dirname, '../../.env') });

const { runSentinelaBillingReminders } = await import('../../src/sentinela_billing_notifications.js');

const dryRun = process.argv.includes('--dry-run');

const result = await runSentinelaBillingReminders({ dryRun });
console.log(JSON.stringify(result, null, 2));
process.exit(0);
