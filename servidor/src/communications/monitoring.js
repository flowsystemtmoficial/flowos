import os from 'node:os';
import { statfs } from 'node:fs/promises';
import { communicationsPool as db } from './database.js';
let lastSample = 0;

export const recordWorkerHealth = async () => {
  const disk = await statfs(process.cwd());
  const backlog = (await db.query("SELECT count(*)::int AS count,min(created_at) AS oldest FROM comm_messages WHERE processed_at IS NULL AND status IN ('received','queued')")).rows[0];
  const metrics = { freeMemory:os.freemem(),totalMemory:os.totalmem(),load:os.loadavg(),rss:process.memoryUsage().rss,
    diskFree:Number(disk.bavail)*Number(disk.bsize),backlog };
  if (Date.now()-lastSample >= 60000) {
    const start=performance.now();
    try {
      const response=await fetch(`http://127.0.0.1:${Number(process.env.HTTP_PORT)||4000}/health`,{signal:AbortSignal.timeout(4000)});
      metrics.api={latencyMs:Math.round(performance.now()-start),status:response.status};
    } catch {metrics.api={latencyMs:Math.round(performance.now()-start),status:'unavailable'};}
    await db.query('INSERT INTO comm_metrics(metrics) VALUES($1)',[metrics]);
    await db.query("DELETE FROM comm_metrics WHERE created_at<now()-interval '7 days'");
    lastSample=Date.now();
  }
  await db.query(`INSERT INTO comm_worker_health(id,heartbeat_at,metrics) VALUES(1,now(),$1)
    ON CONFLICT(id) DO UPDATE SET heartbeat_at=now(),metrics=EXCLUDED.metrics`,[metrics]);
};
