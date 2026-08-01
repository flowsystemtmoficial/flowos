import { action } from "./_generated/server";
import { v } from "convex/values";

function getFapiUrl(publishableKey: string) {
  const isTest = publishableKey.startsWith("pk_test_");
  const b64 = publishableKey.replace("pk_test_", "").replace("pk_live_", "");
  const decoded = atob(b64);
  const domain = decoded.endsWith("$") ? decoded.slice(0, -1) : decoded;
  return `https://${domain}/v1`;
}

export const signIn = action({
  args: {
    username: v.string(),
    password: v.string(),
    publishableKey: v.string(),
  },
  handler: async (ctx, args) => {
    const fapiUrl = getFapiUrl(args.publishableKey);
    const url = `${fapiUrl}/client/sign_ins?_clerk_js_version=4.70.0`;

    const body = new URLSearchParams();
    body.append("identifier", args.username);
    body.append("password", args.password);

    try {
      const response = await fetch(url, {
        method: "POST",
        headers: {
          "Content-Type": "application/x-www-form-urlencoded",
          Authorization: `Bearer ${args.publishableKey}`,
        },
        body: body.toString(),
      });

      const data = await response.json();
      return {
        statusCode: response.status,
        body: JSON.stringify(data),
      };
    } catch (e: any) {
      return {
        statusCode: 500,
        body: JSON.stringify({ error: e.message }),
      };
    }
  },
});

export const signUp = action({
  args: {
    username: v.string(),
    email: v.optional(v.string()),
    password: v.string(),
    publishableKey: v.string(),
  },
  handler: async (ctx, args) => {
    const fapiUrl = getFapiUrl(args.publishableKey);
    const url = `${fapiUrl}/client/sign_ups?_clerk_js_version=4.70.0`;

    const body = new URLSearchParams();
    body.append("username", args.username);
    if (args.email) {
      body.append("email_address", args.email);
    }
    body.append("password", args.password);

    try {
      const response = await fetch(url, {
        method: "POST",
        headers: {
          "Content-Type": "application/x-www-form-urlencoded",
          Authorization: `Bearer ${args.publishableKey}`,
        },
        body: body.toString(),
      });

      const data = await response.json();
      return {
        statusCode: response.status,
        body: JSON.stringify(data),
      };
    } catch (e: any) {
      return {
        statusCode: 500,
        body: JSON.stringify({ error: e.message }),
      };
    }
  },
});
