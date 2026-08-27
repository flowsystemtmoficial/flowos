import { NextResponse } from 'next/server';
import { cookies } from 'next/headers';

export async function POST(req: Request) {
  try {
    const { email, password } = await req.json();

    if (!email || !password) {
      return NextResponse.json(
        { success: false, error: 'E-mail e senha são obrigatórios.' },
        { status: 400 }
      );
    }

    const backendUrl = process.env.FITFLOW_API_URL || 'https://api.fgaos.com.br';
    console.log(`[API Next.js Auth] Efetuando login de atleta no backend: ${backendUrl}`);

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
        path: 'auth:login',
        args: {
          email,
          password,
          subdomain
        },
      }),
    });

    const data = await response.json();

    if (!response.ok || data.status === 'error') {
      console.error(`[API Next.js Auth] Erro no login:`, data.errorMessage || data.error);
      return NextResponse.json(
        { success: false, error: data.errorMessage || data.error || 'E-mail ou senha incorretos.' },
        { status: response.status || 500 }
      );
    }

    const { token, user } = data.value;

    if (!token) {
      return NextResponse.json(
        { success: false, error: 'Token de autenticação não retornado pelo servidor.' },
        { status: 500 }
      );
    }

    // Define o cookie HTTP-only fitflow_token para a sessão
    const cookieStore = await cookies();
    cookieStore.set('fitflow_token', token, {
      httpOnly: true,
      secure: process.env.NODE_ENV === 'production',
      sameSite: 'lax',
      path: '/',
      maxAge: 60 * 60 * 24 // 24 horas
    });

    console.log(`[API Next.js Auth] ✅ Atleta ${user.name} logado com sucesso!`);

    return NextResponse.json({
      success: true,
      user
    });

  } catch (err: any) {
    console.error('[API Next.js Auth] Erro no login:', err);
    return NextResponse.json(
      { success: false, error: err.message || 'Erro interno do servidor' },
      { status: 500 }
    );
  }
}
