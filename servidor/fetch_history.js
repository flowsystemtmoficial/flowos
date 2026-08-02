import { ConvexClient } from "convex/browser";

const convexUrl = "https://dazzling-vulture-308.convex.cloud";
const convexClient = new ConvexClient(convexUrl);

async function run() {
  try {
    // We need to fetch the tracker first to get its ID
    const trackers = await convexClient.query("gt_trackers:getAll");
    const tracker = trackers.find(t => t.imei === "866100062400224");
    if (!tracker) {
      console.log("Tracker not found!");
      process.exit(1);
    }
    
    // Now get the history
    const history = await convexClient.query("gt_history:getVehicleHistory", { trackerId: tracker._id });
    console.log(JSON.stringify(history, null, 2));
    process.exit(0);
  } catch(e) {
    console.error(e);
    process.exit(1);
  }
}
run();
