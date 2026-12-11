import { communicationsPool, migrateCommunications } from '../../src/communications/database.js';
try { await migrateCommunications(); console.log('Migração de comunicação concluída.'); }
finally { await communicationsPool.end(); }
