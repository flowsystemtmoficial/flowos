import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { dependencies, root } from './affected.mjs';

export const UNIFIED_SUBDOMAINS = [
  { host: 'triforce.fgaos.com.br', dir: 'triforce', label: 'Triforce' },
  { host: 'sentinela.fgaos.com.br', dir: 'tracker', label: 'Sentinela GPS' },
  { host: 'fitflow.fgaos.com.br', dir: 'fitflow', label: 'FitFlow' },
  { host: '^.+\\.fitflow\\.fgaos\\.com\\.br$', dir: 'fitflow', label: 'FitFlow White Label', isRegex: true },
  { host: 'agenda.fgaos.com.br', dir: 'barberflow', label: 'Agenda OS' },
  { host: 'grillflow.fgaos.com.br', dir: 'grillflow', label: 'GrillFlow' },
  { host: 'autoflow.fgaos.com.br', dir: 'autoflow', label: 'AutoFlow' },
  { host: 'admin.fgaos.com.br', dir: 'admin', label: 'FGA OS Admin' },
  { host: 'corretorlink.fgaos.com.br', dir: 'corretorlink', label: 'CorretorLink' },
  {
    host: 'imobgrowth.fgaos.com.br',
    label: 'ImobGrowth',
    // Tudo em Next.js (`pagina/`), sem pasta de Flutter web: o Flutter do ImobGrowth é só APK.
    // `pages`: subpáginas da landing, servidas de `${path}${page}` na `pagina/`.
    landing: {
      target: 'https://sites-three-beta.vercel.app',
      path: '/imobgrowth',
      // App do corretor (/painel), painel interno (/gestao) e catálogo público (/imoveis, usado na
      // prévia do site), com o mesmo caminho nos dois lados.
      nextPaths: ['/painel', '/painel/:path*', '/gestao', '/gestao/:path*', '/imoveis', '/imoveis/:path*'],
      // O app Flutter web morava em /app. O navegador mantém o `#/...` no redirecionamento.
      redirects: [['/app', '/painel'], ['/app/:path*', '/painel']],
      pages: [
        '/produtos', '/produtos/sites', '/produtos/app', '/planos',
        '/solucoes/corretor-autonomo', '/solucoes/imobiliaria', '/comparativo/portais',
        '/sobre', '/contato', '/comparativo', '/recursos/:slug', '/blog', '/blog/:slug', '/download',
      ],
    },
  },
  {
    host: 'chefgrowth.fgaos.com.br',
    dir: 'grillflow',
    label: 'ChefGrowth',
    // Site da infraestrutura (Next.js da `pagina/`, editado no Triforce) na raiz; o painel do dono
    // (Next.js) em /app e o app do garçom (Flutter, hash routing) em /garcom. Precisa vir antes da
    // regex de restaurantes white-label.
    landing: {
      target: 'https://sites-three-beta.vercel.app',
      path: '/growth-restaurante',
      appPath: '/garcom',
      // Painel interno (o mesmo do ImobGrowth). A query diz à `pagina/` qual produto carregar.
      nextPaths: ['/gestao', '/gestao/:path*', '/app', '/app/:path*'],
      nextQuery: '__produto=chefgrowth',
      // Primeiro endereço do painel do dono.
      redirects: [['/restaurante', '/app'], ['/restaurante/:path*', '/app/:path*']],
      pages: ['/sistemas/churrascaria', '/solucoes/app-do-garcom', '/solucoes/app-de-gestao', '/planos', '/recursos', '/suporte'],
    },
  },
  {
    host: 'fightgrowth.fgaos.com.br',
    dir: 'fitflow',
    label: 'FightGrowth',
    // Site comercial (Next.js da `pagina/`) na raiz; o app FitFlow (hash routing) fica em /app.
    // Precisa vir antes da regex de restaurantes white-label.
    landing: {
      target: 'https://sites-three-beta.vercel.app',
      path: '/fightgrowth',
      appPath: '/app',
      // Painel interno e painel da academia. A query diz à `pagina/` qual produto carregar.
      nextPaths: ['/gestao', '/gestao/:path*', '/painel-academia', '/painel-academia/:path*'],
      nextQuery: '__produto=fightgrowth',
      pages: ['/planos', '/recursos', '/suporte'],
    },
  },
  // Restaurante white-label: <slug>.fgaos.com.br. Fica por último: os hosts explícitos acima vencem
  // pela ordem (sem lookahead, a regex da Vercel não o suporta). O app resolve o slug em runtime
  // e cai na marca genérica se o rótulo for reservado ou desconhecido.
  { host: '^[a-z0-9-]+\\.fgaos\\.com\\.br$', dir: 'grillflow', label: 'GrillFlow White Label', isRegex: true },
];

export const UNIFIED_PROXIES = [
  { host: 'sites.fgaos.com.br', target: 'https://sites-three-beta.vercel.app', label: 'Sites & Páginas' },
];

const RETIRED_SW = 'retired/flutter_service_worker.js';

/** Apaga o cache do app antigo e se desregistra; as abas abertas recarregam já na versão Next.js. */
const RETIRED_SW_JS = `self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => event.waitUntil((async () => {
  for (const key of await caches.keys()) if (key.startsWith('flutter')) await caches.delete(key);
  await self.registration.unregister();
  for (const client of await self.clients.matchAll({ type: 'window' })) client.navigate(client.url);
})()));
`;

export function buildUnifiedVercelConfig() {
  const rewrites = [];
  const redirects = [];

  // Proxies externos por host vêm ANTES de /api/:path* para preservar as API routes do Next.js.
  for (const proxy of UNIFIED_PROXIES) {
    const has = [{ type: 'host', value: proxy.host }];
    rewrites.push(
      { source: '/', has, destination: `${proxy.target}/` },
      { source: '/(.*)', has, destination: `${proxy.target}/$1` },
    );
  }

  rewrites.push(
    { source: '/api/:path*', destination: 'https://api.fgaos.com.br/api/:path*' },
    { source: '/auth/:path*', destination: 'https://api.fgaos.com.br/auth/:path*' },
    { source: '/uploads/:path*', destination: 'https://api.fgaos.com.br/uploads/:path*' },
  );

  for (const item of UNIFIED_SUBDOMAINS) {
    const has = [{ type: 'host', value: item.host }];
    if (item.landing) {
      const { target, path: landingPath, appPath, pages = [], nextPaths = [], nextQuery, redirects: moved = [] } = item.landing;
      redirects.push(...moved.map(([source, destination]) => ({ source, has, destination, permanent: false })));
      rewrites.push(
        { source: '/', has, destination: `${target}${landingPath}` },
        ...pages.map(page => ({ source: page, has, destination: `${target}${landingPath}${page}` })),
        ...nextPaths.map(source => ({ source, has, destination: `${target}${source}${nextQuery ? `?${nextQuery}` : ''}` })),
        { source: '/_next/:path*', has, destination: `${target}/_next/:path*` },
      );
      if (appPath) {
        rewrites.push(
          { source: appPath, has, destination: `/${item.dir}/index.html` },
          { source: `${appPath}/`, has, destination: `/${item.dir}/index.html` },
        );
      }
    }
    if (!item.dir) {
      // O host se fecha aqui: sem as duas últimas regras ele cairia no curinga do GrillFlow white-label.
      // Arquivos públicos vêm da `pagina/`; caminho desconhecido abre a landing.
      const { target, path: landingPath } = item.landing;
      rewrites.push(
        // Troca o service worker do Flutter que ficou instalado por um que se remove.
        { source: '/flutter_service_worker.js', has, destination: `/${RETIRED_SW}` },
        { source: '/(.*\\..*)', has, destination: `${target}/$1` },
        { source: '/(.*)', has, destination: `${target}${landingPath}` },
      );
      continue;
    }
    rewrites.push(
      { source: '/', has, destination: `/${item.dir}/index.html` },
      { source: '/(.*\\..*)', has, destination: `/${item.dir}/$1` },
      { source: '/(.*)', has, destination: `/${item.dir}/index.html` },
    );
  }

  rewrites.push({ source: '/', destination: '/hub/index.html' });

  return {
    redirects,
    rewrites,
    headers: [
      {
        source: '/(.*)/(index\\.html|flutter_service_worker\\.js|firebase-messaging-sw\\.js|push-sw\\.js|push\\.js|update\\.js|build-id\\.json)',
        headers: [{ key: 'Cache-Control', value: 'public, max-age=0, must-revalidate' }],
      },
      {
        source: '/(.*)/manifest\\.json',
        headers: [
          { key: 'Content-Type', value: 'application/manifest+json; charset=utf-8' },
          { key: 'Cache-Control', value: 'public, max-age=0, must-revalidate' },
        ],
      },
    ],
  };
}

export function buildUnifiedHubHtml() {
  const cards = [
    ...UNIFIED_SUBDOMAINS.filter(item => !item.isRegex),
    ...UNIFIED_PROXIES,
  ]
    .map(
      item =>
        `<a class="card" href="https://${item.host}"><strong>${item.label}</strong><span>${item.host}</span></a>`,
    )
    .join('\n      ');

  return `<!DOCTYPE html>
<html lang="pt-BR">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>FGA OS · Ecossistema</title>
  <style>
    body { margin: 0; font-family: system-ui, -apple-system, sans-serif; background: #0B0C10; color: #F8FAFC; min-height: 100vh; display: grid; place-items: center; padding: 24px; }
    .wrap { max-width: 820px; width: 100%; }
    h1 { margin: 0 0 8px; font-size: 26px; }
    p { margin: 0 0 24px; color: #94A3B8; font-size: 14px; }
    .grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(220px, 1fr)); gap: 12px; }
    .card { display: flex; flex-direction: column; gap: 4px; padding: 16px; border-radius: 12px; background: #111622; border: 1px solid #1E293B; color: inherit; text-decoration: none; transition: border-color .15s; }
    .card:hover { border-color: #00E5FF; }
    .card span { color: #00E5FF; font-size: 12px; }
  </style>
</head>
<body>
  <main class="wrap">
    <h1>FGA OS · Plataformas</h1>
    <p>Selecione um ecossistema para acessar pelo subdomínio dedicado.</p>
    <div class="grid">
      ${cards}
    </div>
  </main>
</body>
</html>
`;
}

export function writeUnifiedDistFiles(distDir, projectId, orgId = 'team_SZO3A6xJmtO9q2QCTS1KNODa') {
  fs.mkdirSync(distDir, { recursive: true });
  fs.writeFileSync(
    path.join(distDir, 'vercel.json'),
    JSON.stringify(buildUnifiedVercelConfig(), null, 2) + '\n',
  );
  // Não colocar index.html na raiz `/` porque a Vercel serve arquivos da raiz antes dos rewrites por host.
  const rootIndex = path.join(distDir, 'index.html');
  if (fs.existsSync(rootIndex)) fs.unlinkSync(rootIndex);
  fs.mkdirSync(path.join(distDir, 'hub'), { recursive: true });
  fs.writeFileSync(path.join(distDir, 'hub', 'index.html'), buildUnifiedHubHtml());
  fs.mkdirSync(path.join(distDir, path.dirname(RETIRED_SW)), { recursive: true });
  fs.writeFileSync(path.join(distDir, RETIRED_SW), RETIRED_SW_JS);
  if (projectId) {
    fs.mkdirSync(path.join(distDir, '.vercel'), { recursive: true });
    fs.writeFileSync(
      path.join(distDir, '.vercel', 'project.json'),
      JSON.stringify({ projectId, orgId }),
    );
  }
}

export function computeFlavorBuildKey(flavor, entrypoint, logo = '') {
  const hash = crypto.createHash('sha256');
  hash.update(`${flavor}|${entrypoint}|${logo}\n`);
  const { files } = dependencies(entrypoint);
  const extraFiles = [
    'frontend/pubspec.lock',
    'frontend/.flutter-version',
    'frontend/web/index.html',
    'frontend/web/manifest.json',
    'frontend/web/push.js',
    'frontend/web/push-sw.js',
    'frontend/web/update.js',
    ...(logo ? [`frontend/${logo}`] : []),
  ];
  const allFiles = [...new Set([...files, ...extraFiles])].sort();
  for (const rel of allFiles) {
    const abs = path.join(root, rel);
    if (!fs.existsSync(abs) || fs.statSync(abs).isDirectory()) continue;
    hash.update(rel);
    hash.update('\0');
    hash.update(fs.readFileSync(abs));
    hash.update('\0');
  }
  return `unified-web-${flavor}-${hash.digest('hex').slice(0, 16)}`;
}

if (process.argv[1] && process.argv[2] === '--build-key') {
  console.log(computeFlavorBuildKey(process.argv[3], process.argv[4], process.argv[5] || ''));
} else if (process.argv[1] && process.argv[2]) {
  writeUnifiedDistFiles(
    path.resolve(process.argv[2]),
    process.env.UNIFIED_VERCEL_PROJECT_ID || '',
  );
}
