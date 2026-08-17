import { action } from "./_generated/server";
import { v } from "convex/values";

export const checkInstanceStatus = action({
  args: {},
  handler: async (ctx) => {
    const instanceId = process.env.VZAPS_INSTANCE_ID;
    const instanceToken = process.env.VZAPS_INSTANCE_TOKEN;
    const clientToken = process.env.VZAPS_CLIENT_TOKEN;
    const clientSecret = process.env.VZAPS_CLIENT_SECRET;

    if (!instanceId || !instanceToken || !clientToken || !clientSecret) {
      return { success: false, error: "Missing env credentials" };
    }

    // Step 1: Auth
    const authRes = await fetch("https://api.vzaps.com/token", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        client_token: clientToken,
        client_secret: clientSecret,
      }),
    });

    const authData = await authRes.json() as any;
    const token = authData.token || authData.accessToken || authData.access_token;
    if (!token) {
      return { success: false, error: "No token" };
    }

    // Get instance details
    const statusRes = await fetch(`https://api.vzaps.com/instances/${instanceId}`, {
      method: "GET",
      headers: {
        "Authorization": `Bearer ${token}`,
        "X-Instance-Token": instanceToken,
      },
    });

    const statusData = await statusRes.json() as any;
    return {
      status: statusRes.status,
      body: statusData,
    };
  },
});
