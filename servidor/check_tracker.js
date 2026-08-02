import { ConvexClient } from "convex/browser";
const convexClient = new ConvexClient("https://dazzling-vulture-308.convex.cloud");

async function run() {
  const trackers = await convexClient.query("gt_trackers:list");
  const tracker = trackers.find(t => t.imei === "866100062400224");
  console.log(tracker);
  process.exit(0);
}
run();
