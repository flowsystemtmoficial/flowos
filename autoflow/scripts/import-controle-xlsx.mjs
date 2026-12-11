#!/usr/bin/env node
/**
 * Importa CONTROLE.xlsx para o Convex via vehicles.importBatch.
 *
 * Uso:
 *   node scripts/import-controle-xlsx.mjs [--file path/to/CONTROLE.xlsx] [--token SESSION_TOKEN]
 *
 * Variáveis de ambiente:
 *   CONVEX_URL — URL do deployment Convex
 *   IMPORT_TOKEN — token de sessão do admin (alternativa a --token)
 */

import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import XLSX from "xlsx";
import { ConvexHttpClient } from "convex/browser";
import { parseControleSheet } from "./lib/controleXlsxParser.mjs";

function parseArgs(argv) {
  const args = { file: resolve("CONTROLE.xlsx"), token: process.env.IMPORT_TOKEN };
  for (let i = 2; i < argv.length; i++) {
    if (argv[i] === "--file" && argv[i + 1]) {
      args.file = resolve(argv[++i]);
    } else if (argv[i] === "--token" && argv[i + 1]) {
      args.token = argv[++i];
    }
  }
  return args;
}

async function main() {
  const { file, token } = parseArgs(process.argv);
  const convexUrl = process.env.CONVEX_URL ?? process.env.VITE_CONVEX_URL;

  if (!convexUrl) {
    console.error("Defina CONVEX_URL ou VITE_CONVEX_URL.");
    process.exit(1);
  }
  if (!token) {
    console.error("Informe --token ou IMPORT_TOKEN (sessão de admin).");
    process.exit(1);
  }

  const buffer = readFileSync(file);
  const workbook = XLSX.read(buffer, { type: "buffer" });

  const motos = workbook.SheetNames.includes("MOTOS")
    ? parseControleSheet(
        XLSX.utils.sheet_to_json(workbook.Sheets.MOTOS, { header: 1, defval: "" }),
        "moto",
        "fornecedor",
      )
    : [];

  const carros = workbook.SheetNames.includes("CARROS")
    ? parseControleSheet(
        XLSX.utils.sheet_to_json(workbook.Sheets.CARROS, { header: 1, defval: "" }),
        "carro",
        "leilao",
      )
    : [];

  const vehicles = [...motos, ...carros];

  if (vehicles.length === 0) {
    console.log("Nenhum veículo com dados encontrado na planilha.");
    process.exit(0);
  }

  const client = new ConvexHttpClient(convexUrl);
  const result = await client.mutation("vehicles:importBatch", {
    token,
    vehicles,
  });

  console.log(`Importados ${result.imported} veículo(s) de ${file}`);
  console.log(result.vehicleIds.join("\n"));
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
