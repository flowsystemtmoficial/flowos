import { NextResponse } from 'next/server';

const MAX_UPLOAD_BYTES = 10 * 1024 * 1024;

export async function POST(req: Request) {
  try {
    const formData = await req.formData();
    const file = formData.get('file') as File | null;

    if (!file) {
      return NextResponse.json(
        { success: false, error: 'Nenhum arquivo enviado.' },
        { status: 400 }
      );
    }

    if (!file.type.startsWith('image/')) {
      return NextResponse.json(
        { success: false, error: 'Apenas imagens são aceitas.' },
        { status: 400 }
      );
    }
    if (file.size > MAX_UPLOAD_BYTES) {
      return NextResponse.json(
        { success: false, error: 'Imagem muito grande (máximo 10 MB).' },
        { status: 413 }
      );
    }

    const arrayBuffer = await file.arrayBuffer();
    const buffer = Buffer.from(arrayBuffer);

    const backendUrl = process.env.FITFLOW_API_URL || 'https://api.fgaos.com.br';

    const response = await fetch(`${backendUrl}/api/convex_upload`, {
      method: 'POST',
      headers: {
        'Content-Type': file.type || 'image/jpeg',
      },
      body: buffer,
    });

    if (!response.ok) {
      const errText = await response.text();
      console.error(`[API Next.js Upload] Erro do backend:`, errText);
      return NextResponse.json(
        { success: false, error: 'Erro ao fazer upload no servidor de arquivos.' },
        { status: response.status }
      );
    }

    const data = await response.json();
    const storageId = data.storageId;

    if (!storageId) {
      return NextResponse.json(
        { success: false, error: 'ID do arquivo não retornado pelo servidor.' },
        { status: 500 }
      );
    }

    // Retorna a URL final da imagem para o frontend salvar
    const fileUrl = `${backendUrl}/uploads/${storageId}`;

    return NextResponse.json({
      success: true,
      storageId,
      url: fileUrl,
    });

  } catch (err: unknown) {
    console.error('[API Next.js Upload] Erro no upload:', err);
    return NextResponse.json(
      { success: false, error: (err instanceof Error && err.message) || 'Erro interno do servidor' },
      { status: 500 }
    );
  }
}
