import { NextResponse } from 'next/server';
import { cookies } from 'next/headers';
import { getOpemOrganizationSlug } from '@/lib/opem-config';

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
    const subdomain = getOpemOrganizationSlug();

    console.log(`[API Next.js Auth] Cadastrando atleta OPEM na org: ${subdomain}`);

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

    const { token, user } = data.value || {};

    if (token) {
      const cookieStore = await cookies();
      cookieStore.set('fitflow_token', token, {
        httpOnly: true,
        secure: process.env.NODE_ENV === 'production',
        sameSite: 'lax',
        path: '/',
        maxAge: 60 * 60 * 24,
      });
    }

    return NextResponse.json({
      success: true,
      message: 'Cadastro realizado com sucesso!',
      user: user || null,
    });

  } catch (err: any) {
    console.error('[API Next.js Auth] Erro ao cadastrar:', err);
    return NextResponse.json(
      { success: false, error: err.message || 'Erro interno do servidor' },
      { status: 500 }
    );
  }
}
