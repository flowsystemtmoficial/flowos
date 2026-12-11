import { v } from "convex/values";
import { action } from "./_generated/server";

const API_BASE_URL = "https://fipe.parallelum.com.br/api/v2";

// Mapeia os tipos de veículo do nosso frontend para os da API
const vehicleTypeMap: Record<string, string> = {
  carro: "cars",
  moto: "motorcycles",
  caminhao: "trucks",
};

export const fetchBrands = action({
  args: {
    vehicleType: v.union(v.literal("carro"), v.literal("moto"), v.literal("caminhao")),
  },
  returns: v.array(v.object({
    code: v.string(),
    name: v.string(),
  })),
  handler: async (ctx, args) => {
    const apiType = vehicleTypeMap[args.vehicleType];
    const response = await fetch(`${API_BASE_URL}/${apiType}/brands`);
    
    if (!response.ok) {
      throw new Error(`Erro ao buscar marcas: ${response.statusText}`);
    }
    
    return await response.json();
  },
});

export const fetchModels = action({
  args: {
    vehicleType: v.union(v.literal("carro"), v.literal("moto"), v.literal("caminhao")),
    brandCode: v.string(),
  },
  returns: v.array(v.object({
    code: v.string(),
    name: v.string(),
  })),
  handler: async (ctx, args) => {
    const apiType = vehicleTypeMap[args.vehicleType];
    const response = await fetch(`${API_BASE_URL}/${apiType}/brands/${args.brandCode}/models`);
    
    if (!response.ok) {
      throw new Error(`Erro ao buscar modelos: ${response.statusText}`);
    }
    
    return await response.json();
  },
});

export const fetchYears = action({
  args: {
    vehicleType: v.union(v.literal("carro"), v.literal("moto"), v.literal("caminhao")),
    brandCode: v.string(),
    modelCode: v.string(),
  },
  returns: v.array(v.object({
    code: v.string(),
    name: v.string(),
  })),
  handler: async (ctx, args) => {
    const apiType = vehicleTypeMap[args.vehicleType];
    const response = await fetch(`${API_BASE_URL}/${apiType}/brands/${args.brandCode}/models/${args.modelCode}/years`);
    
    if (!response.ok) {
      throw new Error(`Erro ao buscar anos: ${response.statusText}`);
    }
    
    return await response.json();
  },
});

export const fetchDetail = action({
  args: {
    vehicleType: v.union(v.literal("carro"), v.literal("moto"), v.literal("caminhao")),
    brandCode: v.string(),
    modelCode: v.string(),
    yearCode: v.string(),
  },
  returns: v.object({
    brand: v.string(),
    model: v.string(),
    modelYear: v.number(),
    fuel: v.string(),
    codeFipe: v.string(),
    price: v.string(),
    referenceMonth: v.string(),
    vehicleType: v.number(),
    fuelAcronym: v.string(),
  }),
  handler: async (ctx, args) => {
    const apiType = vehicleTypeMap[args.vehicleType];
    const response = await fetch(
      `${API_BASE_URL}/${apiType}/brands/${args.brandCode}/models/${args.modelCode}/years/${args.yearCode}`
    );
    
    if (!response.ok) {
      throw new Error(`Erro ao buscar detalhes: ${response.statusText}`);
    }
    
    return await response.json();
  },
});
