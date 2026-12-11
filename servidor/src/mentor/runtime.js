import { alinhamentoPool } from '../db_alinhamento.js';
import { financeiroPool } from '../db_financeiro.js';
import { cerebroPool } from '../db_cerebro.js';
import { pool } from '../db.js';
import { fitflowPool } from '../db_fitflow.js';
import { barberPool } from '../db_barber.js';
import { autoPool } from '../db_auto.js';
import { grillPool } from '../db_grill.js';
import { createMentorStorage } from './storage.js';
import { createMentorBudget } from './budget.js';
import { buildMentorContext } from './context.js';
import { createMentorProvider } from './provider.js';
import { createMentorService } from './service.js';
import { createDailyRollover } from './daily-rollover.js';
const mentorProvider = createMentorProvider();
export const mentorDailyRollover = createDailyRollover({
    db: alinhamentoPool,
    summarizeDay: args => mentorProvider.summarizeDay(args),
});
export const mentorStorage = createMentorStorage(alinhamentoPool, {
    onBeforeMessages: owner => mentorDailyRollover.run(owner),
});
export const mentorBudget = createMentorBudget(alinhamentoPool);
const purgeOldResearch = async () => {
    try { await mentorStorage.ready(); await alinhamentoPool.query("DELETE FROM tri_mentor_messages WHERE research IS NOT NULL AND created_at<now()-interval '2 years'"); }
    catch { console.error('[Mentor] Não foi possível executar a retenção do histórico de pesquisa.'); }
};
purgeOldResearch();
setInterval(purgeOldResearch, 24 * 60 * 60 * 1000).unref();
export const mentorService = createMentorService({
    db: alinhamentoPool, storage: mentorStorage, budget: mentorBudget,
    context: (...args) => buildMentorContext({ alinhamento: alinhamentoPool, financeiro: financeiroPool, cerebro: cerebroPool, guardian: pool, fitflow: fitflowPool, barber: barberPool, autoflow: autoPool, grillflow: grillPool }, ...args),
    provider: mentorProvider,
    dailyRollover: mentorDailyRollover,
});
