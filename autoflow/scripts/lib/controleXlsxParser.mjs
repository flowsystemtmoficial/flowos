/**
 * Parser da planilha CONTROLE.xlsx (abas MOTOS e CARROS).
 * Cada bloco repete o cabeçalho "NOME DO VEÍCULO" ou inicia com linha de custos.
 */

function parseNumber(value) {
  if (value === "" || value === null || value === undefined) return 0;
  const n = Number(value);
  return Number.isFinite(n) ? n : 0;
}

function parseExcelDate(value) {
  if (!value) return undefined;
  if (typeof value === "number") {
    const utcDays = Math.floor(value - 25569);
    return new Date(utcDays * 86400 * 1000 + 12 * 3600 * 1000).getTime();
  }
  const str = String(value).trim();
  if (!str) return undefined;
  const ms = new Date(str.includes("T") ? str : `${str}T12:00:00`).getTime();
  return Number.isNaN(ms) ? undefined : ms;
}

function extractCostsFromRows(rows) {
  const costs = [];
  for (const row of rows) {
    const pairs = [
      { category: "custos", desc: row[0], amount: row[1] },
      { category: "pecas", desc: row[2], amount: row[3] },
      { category: "outros", desc: row[4], amount: row[5] },
    ];
    for (const p of pairs) {
      const amount = parseNumber(p.amount);
      const description = String(p.desc ?? "").trim();
      if (amount > 0 || description) {
        costs.push({
          category: p.category,
          description: description || "Item",
          amount,
        });
      }
    }
  }
  return costs;
}

function parseVehicleBlock(data, startIndex, vehicleType, defaultSourceType) {
  const header = data[startIndex];
  if (!header) return null;

  const isCarrosHeader = String(header[7] ?? "").includes("PLACA");
  const nameRow = isCarrosHeader ? data[startIndex + 1] : header;
  const name = String(nameRow?.[0] ?? "").trim();
  const plateOrChassis = String(header[7] ?? nameRow?.[7] ?? "").trim();
  const sourceName = String(header[8] ?? nameRow?.[8] ?? "").trim();

  const purchaseRow = data[startIndex + 1];
  const saleRow = data[startIndex + 2];
  const purchaseDate = parseExcelDate(purchaseRow?.[9]);
  const saleDate = parseExcelDate(saleRow?.[9]);

  const costRows = [];
  for (let i = startIndex + 4; i < startIndex + 9 && i < data.length; i++) {
    const row = data[i];
    if (!row) continue;
    if (String(row[0]).toUpperCase() === "TOTAL") break;
    costRows.push(row);
  }

  const lastCostRow = data[startIndex + 8] ?? data[startIndex + 4];
  const fipeValue = parseNumber(lastCostRow?.[7]) || undefined;
  const salePrice = parseNumber(lastCostRow?.[8]) || undefined;
  const costs = extractCostsFromRows(costRows);

  const hasContent =
    name ||
    (plateOrChassis && plateOrChassis !== "-") ||
    costs.some((c) => c.amount > 0) ||
    salePrice;

  if (!hasContent) return null;

  const status = salePrice > 0 || saleDate ? "vendido" : "em_estoque";

  return {
    vehicle: {
      name: name || plateOrChassis || `Veículo ${vehicleType}`,
      vehicleType,
      plateOrChassis: plateOrChassis && plateOrChassis !== "-" ? plateOrChassis : "—",
      sourceType: defaultSourceType,
      sourceName: sourceName && sourceName !== "-" ? sourceName : "Não informado",
      purchaseDate,
      saleDate,
      fipeValue: fipeValue || undefined,
      salePrice: salePrice || undefined,
      status,
      costs,
    },
    nextIndex: startIndex + 13,
  };
}

export function parseControleSheet(rows, vehicleType, defaultSourceType) {
  const vehicles = [];
  let i = 0;
  while (i < rows.length) {
    const cell = String(rows[i]?.[0] ?? "");
    const isBlockStart =
      cell.includes("NOME DO VEÍCULO") ||
      (vehicleType === "carro" && String(rows[i]?.[7] ?? "").includes("PLACA"));

    if (isBlockStart) {
      const parsed = parseVehicleBlock(rows, i, vehicleType, defaultSourceType);
      if (parsed) {
        vehicles.push(parsed.vehicle);
        i = parsed.nextIndex;
        continue;
      }
    }
    i++;
  }
  return vehicles;
}
