import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { products, root } from './affected.mjs';

export function brandHtml(html, title) {
  return html.replace(/<title>[^<]*<\/title>/i, `<title>${title}</title>`)
    .replace(/<meta\b[^>]*>/gi, tag => /\bname\s*=\s*["'](?:apple-mobile-web-app-title|application-name)["']/i.test(tag)
      ? tag.replace(/\bcontent\s*=\s*(["'])[^"']*\1/i, `content="${title}"`) : tag);
}

export function applyBranding(flavor, frontend = path.join(root, 'frontend')) {
  const product = products[flavor];
  if (!product) throw new Error(`Unknown product: ${flavor}`);
  const web = path.join(frontend, 'web');
  const index = path.join(web, 'index.html');
  fs.writeFileSync(index, brandHtml(fs.readFileSync(index, 'utf8'), product.title));
  const manifestPath = path.join(web, 'manifest.json');
  const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
  fs.writeFileSync(manifestPath, JSON.stringify({ ...manifest, name: product.title, short_name: product.title }, null, 2) + '\n');
  // Ícones/logo do PWA não são mais copiados aqui: vêm da Marca via /api/pwa-manifest/:ecosystem.
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) applyBranding(process.argv[2]);
