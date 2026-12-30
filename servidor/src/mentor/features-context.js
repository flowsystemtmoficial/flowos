import { GROWTH_RESTAURANTE_KEY, SYSTEM_WORKSPACES } from '../business/system-workspace.js';

// Funcionalidades dos produtos do ChefGrowth, enviadas pelo painel junto da pergunta (o catálogo vive em
// `pagina/lib/gestao/*-features.ts`). É dado do cliente: só formato esperado e tamanho limitado.
const SURFACES = ['PDV', 'App', 'Painel', 'Site'];

export const featureRecords = (infraKey, features) => {
    if (infraKey !== GROWTH_RESTAURANTE_KEY || !Array.isArray(features)) return [];
    const name = SYSTEM_WORKSPACES[infraKey].infraSeed.name;
    return SURFACES.flatMap(surface => {
        const sheet = features.find(f => f?.surface === surface);
        if (!sheet || typeof sheet.body !== 'string') return [];
        return [{
            source: `triforce:infra_ia_growth_restaurante_funcionalidades_${surface.toLowerCase()}`,
            label: `${name} · Funcionalidades do ${surface}`,
            route: `/alinhamento/operacao/infra-ia/${infraKey}`,
            data: {
                aviso: 'Tudo listado já existe no produto. "Não testado" quer dizer que ainda não foi provado que funciona, e não que falta construir.',
                situacao: String(sheet.summary || '').slice(0, 400),
                funcionalidades: sheet.body.slice(0, 20000).split('\n').filter(Boolean),
            },
        }];
    });
};
