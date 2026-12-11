export type FipeBrand = {
  code: string;
  name: string;
  vehicleType: "moto" | "carro";
};

export type FipeLookupResult = {
  name: string;
  fipeValue: number;
  fipeBrandCode: string;
  fipeModelCode: string;
  fipeYearCode: string;
  brandName: string;
  modelName: string;
  yearLabel: string;
  vehicleType: "moto" | "carro";
};

export function parseFipePrice(price: string): number {
  const numeric = price.replace(/[R$\s.]/g, "").replace(",", ".");
  return parseFloat(numeric);
}

export function mapFipeApiVehicleType(type: number): "moto" | "carro" | null {
  if (type === 1) return "carro";
  if (type === 2) return "moto";
  return null;
}

export function getBrandDisplayName(brand: FipeBrand, brands: FipeBrand[]): string {
  const hasDuplicate = brands.some(
    (b) => b.name === brand.name && b.vehicleType !== brand.vehicleType,
  );
  if (hasDuplicate) {
    return `${brand.name} (${brand.vehicleType === "moto" ? "Moto" : "Carro"})`;
  }
  return brand.name;
}

export function findSelectedBrand(
  brands: FipeBrand[],
  code: string,
  vehicleType: "moto" | "carro" | null,
): FipeBrand | undefined {
  if (!code || !vehicleType) return undefined;
  return brands.find(
    (b) => String(b.code) === String(code) && b.vehicleType === vehicleType,
  );
}

export type FipeNamedOption = {
  code: string;
  name: string;
};

export type FipeMatchResult<T extends FipeNamedOption> =
  | { type: "single"; option: T }
  | { type: "multiple"; options: T[] }
  | { type: "none" };

export function normalizeFipeSearch(text: string): string {
  return text
    .normalize("NFD")
    .replace(/\p{M}/gu, "")
    .toLowerCase()
    .trim();
}

function getNormalizedNameSiblings<T extends FipeNamedOption>(
  options: T[],
  option: T,
): T[] {
  const normalized = normalizeFipeSearch(option.name);
  return options.filter((o) => normalizeFipeSearch(o.name) === normalized);
}

function hasNormalizedNameVariants<T extends FipeNamedOption>(
  options: T[],
  option: T,
): boolean {
  return getNormalizedNameSiblings(options, option).length > 1;
}

function rankFipeMatches<T extends FipeNamedOption>(
  query: string,
  options: T[],
): T[] {
  const q = normalizeFipeSearch(query);
  if (!q) return [];

  const exact: T[] = [];
  const startsWith: T[] = [];
  const includes: T[] = [];

  for (const option of options) {
    const name = normalizeFipeSearch(option.name);
    if (name === q) {
      exact.push(option);
    } else if (name.startsWith(q)) {
      startsWith.push(option);
    } else if (name.includes(q)) {
      includes.push(option);
    }
  }

  const sortByName = (a: T, b: T) =>
    a.name.localeCompare(b.name, "pt-BR", { sensitivity: "base" });

  if (exact.length > 0) return exact.sort(sortByName);
  if (startsWith.length > 0) return startsWith.sort(sortByName);
  return includes.sort(sortByName);
}

function toMultipleOrSingle<T extends FipeNamedOption>(
  matches: T[],
  allOptions: T[],
  limit: number,
): FipeMatchResult<T> {
  if (matches.length === 0) return { type: "none" };
  if (matches.length === 1) {
    const only = matches[0]!;
    if (hasNormalizedNameVariants(allOptions, only)) {
      return {
        type: "multiple",
        options: getNormalizedNameSiblings(allOptions, only).slice(0, limit),
      };
    }
    return { type: "single", option: only };
  }

  const limited = matches.slice(0, limit);
  if (limited.length === 1) {
    const only = limited[0]!;
    if (hasNormalizedNameVariants(allOptions, only)) {
      return {
        type: "multiple",
        options: getNormalizedNameSiblings(allOptions, only).slice(0, limit),
      };
    }
    return { type: "single", option: only };
  }
  return { type: "multiple", options: limited };
}

export function matchFipeOptions<T extends FipeNamedOption>(
  query: string,
  options: T[],
  opts?: { limit?: number },
): FipeMatchResult<T> {
  const trimmed = query.trim();
  const limit = opts?.limit ?? 8;
  if (!trimmed || options.length === 0) return { type: "none" };

  const caseExact = options.filter((o) => o.name === trimmed);
  if (caseExact.length === 1) {
    return toMultipleOrSingle(caseExact, options, limit);
  }
  if (caseExact.length > 1) {
    return { type: "multiple", options: caseExact.slice(0, limit) };
  }

  const normalizedQuery = normalizeFipeSearch(trimmed);
  const normalizedExact = options.filter(
    (o) => normalizeFipeSearch(o.name) === normalizedQuery,
  );
  if (normalizedExact.length > 0) {
    return toMultipleOrSingle(normalizedExact, options, limit);
  }

  return toMultipleOrSingle(rankFipeMatches(query, options), options, limit);
}

export function matchFipeYear(
  query: string,
  years: FipeNamedOption[],
  opts?: { limit?: number },
): FipeMatchResult<FipeNamedOption> {
  const q = normalizeFipeSearch(query);
  if (!q) return { type: "none" };

  const yearPrefix = q.match(/^\d{4}/)?.[0];
  const filtered = yearPrefix
    ? years.filter((y) => normalizeFipeSearch(y.name).startsWith(yearPrefix))
    : rankFipeMatches(query, years);

  if (filtered.length === 0) return { type: "none" };
  if (filtered.length === 1) return { type: "single", option: filtered[0]! };

  const limit = opts?.limit ?? 8;
  const limited = filtered.slice(0, limit);
  if (limited.length === 1) return { type: "single", option: limited[0]! };
  return { type: "multiple", options: limited };
}
