// FIPE (fetch direto à API pública, sem SDK — mesmo padrão do mercadopago.js).
const FIPE_API_BASE = 'https://fipe.parallelum.com.br/api/v2';
const FIPE_TYPE_PATH = { car: 'cars', motorcycle: 'motorcycles', truck: 'trucks' };

async function fipeFetch(path) {
  const headers = process.env.FIPE_API_TOKEN ? { 'X-Subscription-Token': process.env.FIPE_API_TOKEN } : {};
  const response = await fetch(`${FIPE_API_BASE}${path}`, { headers });
  if (!response.ok) throw new Error(`Erro na API FIPE: ${response.status}`);
  return response.json();
}

const base = (args) => `/${FIPE_TYPE_PATH[args.vehicleType] || 'cars'}/brands`;
const code = (value) => encodeURIComponent(String(value));

export const fipeActions = {
  'fipe:fetchBrands': async (req, args) => fipeFetch(base(args)),
  'fipe:fetchModels': async (req, args) => fipeFetch(`${base(args)}/${code(args.brandCode)}/models`),
  'fipe:fetchYears': async (req, args) => fipeFetch(`${base(args)}/${code(args.brandCode)}/models/${code(args.modelCode)}/years`),
  'fipe:fetchDetail': async (req, args) =>
    fipeFetch(`${base(args)}/${code(args.brandCode)}/models/${code(args.modelCode)}/years/${code(args.yearCode)}`),
};
