import express from 'express';
import multer from 'multer';
import path from 'path';
import fs from 'fs';
import { requireAuth } from './auth.js';

const router = express.Router();

const MARKETING_UPLOAD_DIR = 'public/uploads/marketing';

// Garante que o diretório existe
if (!fs.existsSync(MARKETING_UPLOAD_DIR)) {
  fs.mkdirSync(MARKETING_UPLOAD_DIR, { recursive: true });
}

// Configuração do Multer para imagens de marketing
const storage = multer.diskStorage({
  destination: (req, file, cb) => {
    cb(null, MARKETING_UPLOAD_DIR);
  },
  filename: (req, file, cb) => {
    const uniqueSuffix = Date.now() + '-' + Math.round(Math.random() * 1e9);
    cb(null, 'marketing-' + uniqueSuffix + path.extname(file.originalname));
  }
});

const upload = multer({
  storage: storage,
  limits: { fileSize: 20 * 1024 * 1024 }, // Limite de 20MB
  fileFilter: (req, file, cb) => {
    // Aceitar apenas imagens
    if (file.mimetype.startsWith('image/')) {
      cb(null, true);
    } else {
      cb(new Error('Apenas imagens são permitidas.'));
    }
  }
});

// GET /marketing/images - Lista as imagens
router.get('/images', requireAuth, (req, res) => {
  try {
    const files = fs.readdirSync(MARKETING_UPLOAD_DIR);
    
    const protocol = req.secure || req.headers['x-forwarded-proto'] === 'https' ? 'https' : 'http';
    const host = req.get('host');
    
    // Filtra para garantir que são arquivos
    const images = files.map(file => {
      const stats = fs.statSync(path.join(MARKETING_UPLOAD_DIR, file));
      return {
        filename: file,
        url: `${protocol}://${host}/uploads/marketing/${file}`,
        createdAt: stats.birthtime,
        size: stats.size,
      };
    }).sort((a, b) => b.createdAt - a.createdAt); // Ordena por mais recente
    
    res.json({ status: 'ok', images });
  } catch (err) {
    console.error('[Marketing] Erro ao listar imagens:', err.message);
    res.status(500).json({ error: 'Erro ao listar imagens.' });
  }
});

// POST /marketing/upload - Faz upload de imagem
router.post('/upload', requireAuth, upload.single('image'), (req, res) => {
  if (!req.file) {
    return res.status(400).json({ error: 'Nenhuma imagem enviada.' });
  }

  try {
    const protocol = req.secure || req.headers['x-forwarded-proto'] === 'https' ? 'https' : 'http';
    const host = req.get('host');
    const fileUrl = `${protocol}://${host}/uploads/marketing/${req.file.filename}`;
    
    console.log(`[Marketing] ✅ Imagem salva: ${req.file.filename}`);
    res.json({ 
      status: 'ok', 
      image: {
        filename: req.file.filename,
        url: fileUrl,
      } 
    });
  } catch (err) {
    console.error('[Marketing] Erro no upload:', err.message);
    res.status(500).json({ error: 'Erro ao processar imagem.' });
  }
});

// DELETE /marketing/images/:filename - Deleta uma imagem
router.delete('/images/:filename', requireAuth, (req, res) => {
  const { filename } = req.params;
  
  // Evitar directory traversal
  const safeFilename = path.basename(filename);
  const filePath = path.join(MARKETING_UPLOAD_DIR, safeFilename);
  
  if (!fs.existsSync(filePath)) {
    return res.status(404).json({ error: 'Imagem não encontrada.' });
  }
  
  try {
    fs.unlinkSync(filePath);
    console.log(`[Marketing] 🗑️ Imagem deletada: ${safeFilename}`);
    res.json({ status: 'ok', message: 'Imagem deletada com sucesso.' });
  } catch (err) {
    console.error('[Marketing] Erro ao deletar imagem:', err.message);
    res.status(500).json({ error: 'Erro ao deletar imagem.' });
  }
});

export default router;
