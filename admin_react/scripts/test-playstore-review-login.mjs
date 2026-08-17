#!/usr/bin/env node
/**
 * Valida login da conta Play Store Review (mesmo fluxo do app nativo).
 */
import { ConvexHttpClient } from "convex/browser";
import { api } from "../convex/_generated/api.js";
import { loadLocalEnv } from "./lib/load-local-env.mjs";

loadLocalEnv();

const convexUrl = process.env.VITE_CONVEX_URL || process.env.CONVEX_URL;
const email = process.env.PLAYSTORE_REVIEW_EMAIL?.trim();
const password = process.env.PLAYSTORE_REVIEW_PASSWORD?.trim();
const expectedSubdomain = process.env.PLAYSTORE_REVIEW_CT_SUBDOMAIN?.trim() || "ctjhowntopteam";

if (!convexUrl) {
  console.error("VITE_CONVEX_URL ou CONVEX_URL não definido.");
  process.exit(1);
}
if (!email || !password) {
  console.error("PLAYSTORE_REVIEW_EMAIL e PLAYSTORE_REVIEW_PASSWORD são obrigatórios.");
  process.exit(1);
}

const client = new ConvexHttpClient(convexUrl);

console.log(`Convex: ${convexUrl}`);
console.log(`Login: ${email}`);

let session;
try {
  session = await client.mutation(api.auth.login, { email, password });
} catch (error) {
  console.error("✗ Login falhou:", error instanceof Error ? error.message : error);
  process.exit(1);
}

if (!session?.token) {
  console.error("✗ Login não retornou token.");
  process.exit(1);
}

if (session.mustChangePassword) {
  console.error("✗ Conta exige troca de senha no primeiro acesso.");
  process.exit(1);
}

const ct = session.ct;
if (!ct?.subdomain) {
  console.error("✗ Conta sem academia (ct ausente na sessão).");
  process.exit(1);
}

if (ct.subdomain !== expectedSubdomain) {
  console.error(`✗ CT incorreto: esperado ${expectedSubdomain}, obtido ${ct.subdomain}`);
  process.exit(1);
}

const myCt = await client.query(api.cts.getMyCT, { token: session.token });
if (!myCt?.subdomain) {
  console.error("✗ getMyCT não retornou academia (user.ctId ausente?).");
  process.exit(1);
}

console.log(`✓ Login OK — academia: ${myCt.name} (${myCt.subdomain})`);
console.log(`  Token válido; role admin pronta para revisão Play Store.`);
