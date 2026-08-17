import { ConvexHttpClient } from "convex/browser";
import dotenv from "dotenv";

dotenv.config({ path: ".env.local" });

async function main() {
  const url = process.env.CONVEX_URL;
  if (!url) throw new Error("CONVEX_URL not found");

  const client = new ConvexHttpClient(url);
  // ConvexHttpClient requires a query function reference. 
  // It's easier to use the REST API or we can just use any exported function.
  // Actually, wait, `client.query(api.scratch_query.checkLogs)` needs the api object which is generated.
  
  // Let's use `import { api } from "./convex/_generated/api.js";`
  try {
    const { api } = await import("./convex/_generated/api.js");
    const logs = await client.query(api.scratch_query.checkLogs);
    console.log("Logs:", JSON.stringify(logs, null, 2));
  } catch (e) {
    console.error(e);
  }
}

main();
