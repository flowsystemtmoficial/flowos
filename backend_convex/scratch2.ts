import { ConvexHttpClient } from "convex/browser";
import dotenv from "dotenv";
dotenv.config({ path: ".env.local" });

const url = process.env.CONVEX_URL;
if (!url) throw new Error("CONVEX_URL not found");

const client = new ConvexHttpClient(url);

// Wait, ConvexHttpClient can only call PUBLIC functions (queries/mutations).
// We'd have to call a deployed mutation to delete the logs.
// But the whole problem is I haven't deployed the mutation!
