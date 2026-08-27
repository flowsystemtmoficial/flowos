import { NextResponse } from 'next/server';

export async function POST(req: Request) {
  try {
    const { name, email, phone, password } = await req.json();

    if (!name || !email || !password) {
      return NextResponse.json(
        { success: false, error: 'Nome, E-mail e Senha são obrigatórios.' },
        { status: 400 }
      );
    }

    const backendUrl = process.env.FITFLOW_API_URL || 'https://api.fgaos.com.br';
    console.log(`[API Next.js Auth] Cadastrando atleta no backend: ${backendUrl}`);

    const isProduction = backendUrl.includes('fgaos.com.br');
    const subdomain = process.env.NEXT_PUBLIC_ORGANIZATION_SLUG || 
                      process.env.ORGANIZATION_SLUG || 
                      (isProduction ? 'ctjhowntopteam' : 'irongym');

    console.log(`[API Next.js Auth] Usando subdomínio/slug da organização: ${subdomain}`);

    const response = await fetch(`${backendUrl}/api/mutation`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        path: 'auth:register',
        args: {
          name,
          email,
          phone: phone || '',
          password,
          subdomain,
          modalities: '[]',
          isInstructor: false
        },
      }),
    });

    const data = await response.json();

    if (!response.ok || data.status === 'error') {
      console.error(`[API Next.js Auth] Erro no registro:`, data.errorMessage || data.error);
      return NextResponse.json(
        { success: false, error: data.errorMessage || data.error || 'Erro ao realizar cadastro.' },
        { status: response.status || 500 }
      );
    }

    return NextResponse.json({
      success: true,
      message: 'Cadastro realizado com sucesso!',
      value: data.value
    });

  } catch (err: any) {
    console.error('[API Next.js Auth] Erro ao cadastrar:', err);
    return NextResponse.json(
      { success: false, error: err.message || 'Erro interno do servidor' },
      { status: 500 }
    );
  }
}
