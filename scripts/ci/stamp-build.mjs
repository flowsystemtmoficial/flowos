// Carimba um build web com o seu identificador, usado por frontend/web/update.js
// para avisar quem está com o app aberto que saiu uma versão nova.
// Uso: node scripts/ci/stamp-build.mjs <pasta build/web> <id>
import fs from 'node:fs';
import path from 'node:path';

const [web, id] = process.argv.slice(2);
if (!web || !id) {
  console.error('Uso: node scripts/ci/stamp-build.mjs <pasta build/web> <id>');
  process.exit(1);
}

const indexPath = path.join(web, 'index.html');
fs.writeFileSync(indexPath, fs.readFileSync(indexPath, 'utf8').replaceAll('__BUILD_ID__', id));
fs.writeFileSync(path.join(web, 'build-id.json'), JSON.stringify({ id }) + '\n');
