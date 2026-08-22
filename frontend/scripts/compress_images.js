const fs = require('fs');
const path = require('path');
const { execSync } = require('child_process');

const ASSETS_DIR = path.join(__dirname, '..', 'assets');

// Verifica se o ImageMagick está instalado
try {
  execSync('which convert');
} catch (e) {
  console.error('Erro: ImageMagick (comando "convert") não está instalado no sistema.');
  process.exit(1);
}

function walkDir(dir, callback) {
  fs.readdirSync(dir).forEach(f => {
    const dirPath = path.join(dir, f);
    const isDirectory = fs.statSync(dirPath).isDirectory();
    if (isDirectory) {
      walkDir(dirPath, callback);
    } else {
      callback(dirPath);
    }
  });
}

console.log('--- Iniciando Compressão Otimizada de Imagens ---');
let totalOriginalSize = 0;
let totalCompressedSize = 0;
let filesProcessed = 0;

walkDir(ASSETS_DIR, (filePath) => {
  const ext = path.extname(filePath).toLowerCase();
  if (ext !== '.png' && ext !== '.jpg' && ext !== '.jpeg') {
    return;
  }

  const stats = fs.statSync(filePath);
  const originalSizeKb = stats.size / 1024;
  totalOriginalSize += stats.size;

  // Só processa arquivos maiores que 50KB para evitar gastar processamento com ícones minúsculos
  if (originalSizeKb < 50) {
    totalCompressedSize += stats.size;
    return;
  }

  const relativePath = path.relative(ASSETS_DIR, filePath);
  console.log(`Processando: ${relativePath} (${originalSizeKb.toFixed(1)} KB)`);

  const tempFilePath = filePath + '.tmp';
  
  try {
    // Regra de compressão
    if (ext === '.jpg' || ext === '.jpeg') {
      // JPG: Apenas redimensiona para máximo 1280px de lado e comprime com qualidade 75%
      execSync(`convert "${filePath}" -resize 1280x1280\\> -strip -quality 75 "${tempFilePath}"`);
    } else if (ext === '.png') {
      // PNG:
      // Se for uma capa, foto ou fundo (geralmente não necessita de transparência),
      // nós convertemos para JPEG internamente mas mantendo a extensão .png usando o prefixo "jpg:"
      // Pastas suspeitas de conter imagens sem transparência: capas, cortes, imagens, images
      const parentDir = path.basename(path.dirname(filePath));
      const inNoAlphaFolder = ['capas', 'cortes', 'imagens', 'images', 'grillflow', 'barberflow', 'tattooflow', 'guardian', 'guardiantracker'].includes(parentDir);
      
      if (inNoAlphaFolder) {
        execSync(`convert "${filePath}" -resize 1280x1280\\> -strip -background white -flatten -quality 75 jpg:"${tempFilePath}"`);
      } else {
        // Para logos, ícones e pastas que podem requerer transparência, comprimimos como PNG indexado de 256 cores
        execSync(`convert "${filePath}" -resize 1280x1280\\> -strip -colors 256 "${tempFilePath}"`);
      }
    }

    // Se o arquivo temporário foi gerado com sucesso e é menor que o original, substitui
    if (fs.existsSync(tempFilePath)) {
      const tempStats = fs.statSync(tempFilePath);
      if (tempStats.size < stats.size) {
        fs.renameSync(tempFilePath, filePath);
        totalCompressedSize += tempStats.size;
        const newSizeKb = tempStats.size / 1024;
        const reduction = ((originalSizeKb - newSizeKb) / originalSizeKb * 100).toFixed(1);
        console.log(`  -> Otimizado! Novo tamanho: ${newSizeKb.toFixed(1)} KB (-${reduction}%)`);
      } else {
        // Se ficou maior (raro), deleta o temporário e mantém o original
        fs.unlinkSync(tempFilePath);
        totalCompressedSize += stats.size;
        console.log(`  -> Mantido original (versão comprimida ficou maior)`);
      }
      filesProcessed++;
    }
  } catch (err) {
    console.error(`Erro ao processar ${relativePath}:`, err.message);
    if (fs.existsSync(tempFilePath)) {
      fs.unlinkSync(tempFilePath);
    }
    totalCompressedSize += stats.size;
  }
});

const originalMb = totalOriginalSize / (1024 * 1024);
const compressedMb = totalCompressedSize / (1024 * 1024);
const totalReduction = ((totalOriginalSize - totalCompressedSize) / totalOriginalSize * 100).toFixed(1);

console.log('\n--- Resumo de Otimização ---');
console.log(`Arquivos processados: ${filesProcessed}`);
console.log(`Tamanho original total: ${originalMb.toFixed(1)} MB`);
console.log(`Tamanho comprimido total: ${compressedMb.toFixed(1)} MB`);
console.log(`Redução total de espaço: -${totalReduction}%`);
