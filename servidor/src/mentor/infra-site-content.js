// Texto dos sites públicos das infraestruturas de IA, para o dossiê do Jarvis.
// Lê o site renderizado (o que o visitante vê: conteúdo publicado + padrões + planos do catálogo),
// converte para texto e guarda em cache. Qualquer falha devolve null/último valor bom: nunca derruba o dossiê.
import { IMOBGROWTH_KEY, GROWTH_RESTAURANTE_KEY, FIGHTGROWTH_KEY } from '../business/system-workspace.js';

export const SITE_PAGES = {
    [GROWTH_RESTAURANTE_KEY]: {
        // Origem Next.js (`pagina/`) com o prefixo da infra: não depende dos rewrites por host da Vercel.
        // `url` é o endereço público mostrado ao Jarvis.
        url: 'https://chefgrowth.fgaos.com.br',
        base: 'https://sites-three-beta.vercel.app/growth-restaurante',
        paginas: ['/', '/sistemas/churrascaria', '/solucoes/app-do-garcom', '/solucoes/app-de-gestao', '/planos', '/recursos', '/suporte'],
    },
    [FIGHTGROWTH_KEY]: {
        url: 'https://fightgrowth.fgaos.com.br',
        base: 'https://sites-three-beta.vercel.app/fightgrowth',
        paginas: ['/', '/recursos', '/planos', '/suporte'],
    },
    [IMOBGROWTH_KEY]: {
        url: 'https://imobgrowth.fgaos.com.br',
        base: 'https://sites-three-beta.vercel.app/imobgrowth',
        paginas: ['/', '/produtos', '/produtos/app', '/produtos/sites', '/planos'],
    },
};

export const SITE_LIMITS = { perPage: 6000, total: 25000, timeoutMs: 4000, ttlMs: 10 * 60 * 1000 };

const ENTITIES = { '&amp;': '&', '&lt;': '<', '&gt;': '>', '&quot;': '"', '&#39;': "'", '&apos;': "'", '&nbsp;': ' ' };
const decode = s => s
    .replace(/&(amp|lt|gt|quot|apos|nbsp|#39);/g, m => ENTITIES[m] ?? m)
    .replace(/&#(\d+);/g, (_, n) => { try { return String.fromCodePoint(Number(n)); } catch { return ''; } });

/** HTML → texto simples, mantendo títulos (#), itens de lista (-) e quebras de bloco. */
export const htmlToText = html => {
    let h = String(html || '');
    const title = decode((h.match(/<title[^>]*>([\s\S]*?)<\/title>/i)?.[1] || '').replace(/\s+/g, ' ').trim());
    h = h.replace(/<!--[\s\S]*?-->/g, ' ')
        .replace(/<(script|style|svg|noscript|template|iframe|head)\b[\s\S]*?<\/\1>/gi, ' ')
        .replace(/<h([1-6])\b[^>]*>/gi, (_, n) => `\n\n${'#'.repeat(Math.min(Number(n), 3))} `)
        .replace(/<li\b[^>]*>/gi, '\n- ')
        .replace(/<\/(p|div|section|article|header|footer|ul|ol|tr|h[1-6]|details|summary|button)>/gi, '\n')
        .replace(/<br\s*\/?>/gi, '\n')
        .replace(/<[^>]+>/g, ' ');
    const text = decode(h)
        .split('\n').map(l => l.replace(/[ \t]+/g, ' ').trim()).filter(Boolean)
        .join('\n').replace(/\n{3,}/g, '\n\n');
    return { title, text };
};

const cache = new Map();

const fetchPage = async (fetchFn, url, timeoutMs) => {
    const ctrl = new AbortController();
    const timer = setTimeout(() => ctrl.abort(), timeoutMs);
    try {
        const res = await fetchFn(url, { signal: ctrl.signal, redirect: 'manual', headers: { accept: 'text/html', 'user-agent': 'FlowOS-Jarvis/1.0' } });
        if (!res.ok) return null;
        return await res.text();
    } catch { return null; } finally { clearTimeout(timer); }
};

/** Corta linhas já vistas em páginas anteriores (menu e rodapé repetidos). */
const dropSeen = (text, seen) => text.split('\n').filter(line => {
    if (line.length > 140 || line.startsWith('#')) return true;
    if (seen.has(line)) return false;
    seen.add(line);
    return true;
}).join('\n');

/**
 * Textos das páginas públicas da infra. `deps.fetch`/`deps.now` existem para teste.
 * @returns {Promise<null | {url:string, atualizadoEm:string, paginas:{rota:string,titulo:string,texto:string}[]}>}
 */
export const fetchInfraSite = async (key, deps = {}) => {
    const cfg = SITE_PAGES[key];
    if (!cfg || (!deps.fetch && process.env.MENTOR_SITE_FETCH === 'off')) return null;
    const fetchFn = deps.fetch || globalThis.fetch;
    const now = (deps.now || Date.now)();
    const hit = cache.get(key);
    if (hit && now - hit.at < SITE_LIMITS.ttlMs) return hit.value;
    try {
        const htmls = await Promise.all(cfg.paginas.map(p => fetchPage(fetchFn, `${cfg.base}${p === '/' ? '' : p}`, SITE_LIMITS.timeoutMs)));
        const seen = new Set();
        let total = 0;
        const paginas = [];
        cfg.paginas.forEach((rota, i) => {
            if (!htmls[i]) return;
            const { title, text } = htmlToText(htmls[i]);
            let texto = dropSeen(text, seen).slice(0, SITE_LIMITS.perPage);
            texto = texto.slice(0, Math.max(0, SITE_LIMITS.total - total));
            if (!texto) return;
            total += texto.length;
            paginas.push({ rota, titulo: title, texto });
        });
        if (!paginas.length) return hit?.value ?? null;
        const value = { url: cfg.url, atualizadoEm: new Date(now).toISOString(), paginas };
        cache.set(key, { at: now, value });
        return value;
    } catch {
        return hit?.value ?? null;
    }
};

export const clearInfraSiteCache = () => cache.clear();
