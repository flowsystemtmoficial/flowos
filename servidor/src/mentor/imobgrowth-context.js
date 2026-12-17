import { IMOBGROWTH_KEY } from '../business/system-workspace.js';
import { buildInfraSnapshot } from './infra-context.js';

// Camada "Infraestrutura de IA · ImobGrowth" do dossiê do Jarvis. A lógica vive em infra-context.js
// (genérica por workspace); aqui fica só o atalho do ImobGrowth, que também traz a operação real (ig_*).
export const buildImobGrowthSnapshot = (pools, owner) => buildInfraSnapshot(pools, owner, IMOBGROWTH_KEY);
