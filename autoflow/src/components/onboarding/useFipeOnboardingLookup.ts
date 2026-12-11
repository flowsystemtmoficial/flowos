import { useCallback, useRef, useState } from "react";
import { useAction } from "convex/react";
import { api } from "@convex/_generated/api";
import type { FipeLookupResult } from "@/components/vehicles/FipeLookupFields";
import {
  mapFipeApiVehicleType,
  matchFipeOptions,
  matchFipeYear,
  normalizeFipeSearch,
  parseFipePrice,
  type FipeBrand,
  type FipeMatchResult,
  type FipeNamedOption,
} from "@/lib/fipeLookup";

export type FipeDisambiguationStep = "brand" | "model" | "year";

export function useFipeOnboardingLookup(vehicleType: "moto" | "carro" | undefined) {
  const fetchBrands = useAction(api.fipe.fetchBrands);
  const fetchModels = useAction(api.fipe.fetchModels);
  const fetchYears = useAction(api.fipe.fetchYears);
  const fetchDetail = useAction(api.fipe.fetchDetail);

  const [loading, setLoading] = useState(false);
  const brandsRef = useRef<FipeBrand[]>([]);
  const modelsRef = useRef<FipeNamedOption[]>([]);
  const yearsRef = useRef<FipeNamedOption[]>([]);
  const brandsLoadedForRef = useRef<"moto" | "carro" | null>(null);
  const modelsLoadedForRef = useRef<string | null>(null);
  const yearsLoadedForRef = useRef<string | null>(null);

  const loadBrands = useCallback(
    async (type: "moto" | "carro") => {
      if (brandsLoadedForRef.current === type && brandsRef.current.length > 0) {
        return brandsRef.current;
      }
      setLoading(true);
      try {
        const list = await fetchBrands({ vehicleType: type });
        const sorted: FipeBrand[] = list
          .map((b) => ({ ...b, vehicleType: type }))
          .sort((a, b) => a.name.localeCompare(b.name, "pt-BR"));
        brandsRef.current = sorted;
        brandsLoadedForRef.current = type;
        return sorted;
      } finally {
        setLoading(false);
      }
    },
    [fetchBrands],
  );

  const loadModels = useCallback(
    async (type: "moto" | "carro", brandCode: string) => {
      const key = `${type}:${brandCode}`;
      if (modelsLoadedForRef.current === key && modelsRef.current.length > 0) {
        return modelsRef.current;
      }
      setLoading(true);
      try {
        const list = await fetchModels({ vehicleType: type, brandCode });
        modelsRef.current = list;
        modelsLoadedForRef.current = key;
        yearsRef.current = [];
        yearsLoadedForRef.current = null;
        return list;
      } finally {
        setLoading(false);
      }
    },
    [fetchModels],
  );

  const loadYears = useCallback(
    async (type: "moto" | "carro", brandCode: string, modelCode: string) => {
      const key = `${type}:${brandCode}:${modelCode}`;
      if (yearsLoadedForRef.current === key && yearsRef.current.length > 0) {
        return yearsRef.current;
      }
      setLoading(true);
      try {
        const list = await fetchYears({ vehicleType: type, brandCode, modelCode });
        yearsRef.current = list;
        yearsLoadedForRef.current = key;
        return list;
      } finally {
        setLoading(false);
      }
    },
    [fetchYears],
  );

  const resolveBrand = useCallback(
    async (text: string): Promise<FipeMatchResult<FipeBrand>> => {
      if (!vehicleType) return { type: "none" };
      const brands = await loadBrands(vehicleType);
      return matchFipeOptions(text, brands);
    },
    [loadBrands, vehicleType],
  );

  const findBrandByDisplayName = useCallback(
    async (text: string): Promise<FipeBrand | null> => {
      if (!vehicleType) return null;
      const brands = await loadBrands(vehicleType);
      const trimmed = text.trim();
      const caseExact = brands.find((b) => b.name === trimmed);
      if (caseExact) return caseExact;
      const normalized = normalizeFipeSearch(trimmed);
      const matches = brands.filter((b) => normalizeFipeSearch(b.name) === normalized);
      return matches.length === 1 ? matches[0]! : null;
    },
    [loadBrands, vehicleType],
  );

  const resolveModel = useCallback(
    async (
      text: string,
      brandCode: string,
    ): Promise<FipeMatchResult<FipeNamedOption>> => {
      if (!vehicleType || !brandCode) return { type: "none" };
      const models = await loadModels(vehicleType, brandCode);
      return matchFipeOptions(text, models);
    },
    [loadModels, vehicleType],
  );

  const resolveYear = useCallback(
    async (
      text: string,
      brandCode: string,
      modelCode: string,
    ): Promise<FipeMatchResult<FipeNamedOption>> => {
      if (!vehicleType || !brandCode || !modelCode) return { type: "none" };
      const years = await loadYears(vehicleType, brandCode, modelCode);
      return matchFipeYear(text, years);
    },
    [loadYears, vehicleType],
  );

  const fetchDetailAndBuildResult = useCallback(
    async (args: {
      vehicleType: "moto" | "carro";
      brandCode: string;
      modelCode: string;
      yearCode: string;
      brandName: string;
      modelName: string;
      yearLabel: string;
    }): Promise<FipeLookupResult> => {
      setLoading(true);
      try {
        const detail = await fetchDetail({
          vehicleType: args.vehicleType,
          brandCode: args.brandCode,
          modelCode: args.modelCode,
          yearCode: args.yearCode,
        });

        const fipeValue = parseFipePrice(detail.price);
        const confirmedType = mapFipeApiVehicleType(detail.vehicleType) ?? args.vehicleType;

        return {
          name: `${args.brandName} ${args.modelName}`.trim(),
          fipeValue,
          fipeBrandCode: args.brandCode,
          fipeModelCode: args.modelCode,
          fipeYearCode: args.yearCode,
          brandName: args.brandName,
          modelName: args.modelName,
          yearLabel: args.yearLabel,
          vehicleType: confirmedType,
        };
      } finally {
        setLoading(false);
      }
    },
    [fetchDetail],
  );

  const resetCache = useCallback(() => {
    brandsRef.current = [];
    modelsRef.current = [];
    yearsRef.current = [];
    brandsLoadedForRef.current = null;
    modelsLoadedForRef.current = null;
    yearsLoadedForRef.current = null;
  }, []);

  return {
    loading,
    loadBrands,
    loadModels,
    loadYears,
    resolveBrand,
    findBrandByDisplayName,
    resolveModel,
    resolveYear,
    fetchDetailAndBuildResult,
    resetCache,
  };
}
